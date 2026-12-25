import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../platform/phone.dart';
import 'link.dart';
import 'navigation.dart';

/// Gli sfondi arrivati dal PC.
@immutable
class MediaFiles {
  const MediaFiles({this.folder = '', this.ready = const {}});

  final String folder;

  /// Quelli scaricati per intero.
  final Set<String> ready;
}

/// Prende un file dal PC. I test ne usano uno finto.
typedef Fetch = Future<void> Function(Uri from, File to);

final fetchProvider = Provider<Fetch>((ref) => _fetch);

/// Scarica accanto e rinomina alla fine: un file a metà non si vede mai.
Future<void> _fetch(Uri from, File to) async {
  const patience = Duration(seconds: 10);
  final client = HttpClient()..connectionTimeout = patience;
  final part = File('${to.path}.parte');
  try {
    final request = await client.getUrl(from).timeout(patience);
    final response = await request.close().timeout(patience);
    if (response.statusCode != HttpStatus.ok) {
      throw HttpException('${response.statusCode}', uri: from);
    }
    await part.parent.create(recursive: true);
    await response.timeout(patience).pipe(part.openWrite());
    if (await part.length() != response.contentLength) {
      throw HttpException('incompleto', uri: from);
    }
    await part.rename(to.path);
  } finally {
    client.close(force: true);
  }
}

/// Tiene sul telefono gli sfondi in uso sul PC, solo mentre si rispecchia: un
/// video può pesare, e nelle altre modalità non serve.
final mediaProvider = NotifierProvider<MediaController, MediaFiles>(
  MediaController.new,
);

class MediaController extends Notifier<MediaFiles> {
  /// Cresce a ogni cambio: chi sta scaricando cose vecchie si ferma.
  int _turn = 0;

  static const _again = Duration(seconds: 5);

  @override
  MediaFiles build() {
    final mirroring = ref.watch(modeProvider) == Mode.mirror;
    final link = ref.watch(
      linkProvider.select(
        (l) => l.connected
            // Un testo solo, così si riparte soltanto se cambia davvero.
            ? '${l.pc?.host}\n${l.pc?.port}\n${l.live?.media.join('\n')}'
            : null,
      ),
    );
    final turn = ++_turn;
    ref.onDispose(() => _turn++);
    if (mirroring && link != null) {
      final [host, port, ...names] = link.split('\n');
      unawaited(
        _update(turn, host, int.parse(port), [
          for (final name in names)
            if (name.isNotEmpty) name,
        ]),
      );
    }
    return stateOrNull ?? const MediaFiles();
  }

  bool _late(int turn) => !ref.mounted || turn != _turn;

  Future<void> _update(
    int turn,
    String host,
    int port,
    List<String> names,
  ) async {
    final folder = await ref.read(phoneProvider).mediaFolder();
    if (_late(turn)) return;
    final here = _present(folder);
    state = MediaFiles(
      folder: folder.path,
      ready: {
        for (final name in names)
          if (here.contains(name)) name,
      },
    );
    for (final name in names) {
      while (!state.ready.contains(name)) {
        try {
          await ref.read(fetchProvider)(
            Uri(
              scheme: 'http',
              host: host,
              port: port,
              pathSegments: ['media', name],
            ),
            File('${folder.path}/$name'),
          );
          if (_late(turn)) return;
          state = MediaFiles(
            folder: folder.path,
            ready: {...state.ready, name},
          );
        } on Exception catch (error) {
          debugPrint('Sfondo $name non arrivato: $error');
          await Future<void>.delayed(_again);
          if (_late(turn)) return;
        }
      }
    }
    _clean(folder, names);
  }

  Set<String> _present(Directory folder) {
    try {
      return {for (final file in folder.listSync()) file.uri.pathSegments.last};
    } on FileSystemException {
      return {};
    }
  }

  void _clean(Directory folder, List<String> used) {
    for (final name in _present(folder).difference({...used})) {
      try {
        File('${folder.path}/$name').deleteSync();
      } on FileSystemException {
        // Se ne andrà la prossima volta.
      }
    }
  }
}
