import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../projector/slide_picture.dart';
import 'look.dart';
import 'output.dart';
import 'projection.dart';
import 'remote.dart';
import 'settings.dart';
import 'toast.dart';

/// Chi sta guardando le pagine web.
final webProvider = StreamProvider<WebPages>(
  (ref) => ref.watch(engineProvider).webStates(),
);

/// L'indirizzo di una pagina web su questo PC. `null` se non c'è una porta.
final webAddressProvider = Provider.autoDispose.family<String?, String>((
  ref,
  key,
) {
  final port = ref.watch(webProvider.select((w) => w.value?.port));
  return port == null ? null : 'http://127.0.0.1:$port/live/$key';
});

/// Lo stesso, da un altro PC. C'è solo se i telefoni si possono collegare: è la
/// stessa porta.
final webLanAddressProvider = Provider.autoDispose.family<String?, String>((
  ref,
  key,
) {
  final remote = ref.watch(remoteProvider).value;
  final port = remote?.port;
  final address = remote?.networks
      .where((n) => n.id == remote.networkId)
      .firstOrNull
      ?.address;
  return port == null || address == null
      ? null
      : 'http://$address:$port/live/$key';
});

/// Ciò che si vede su una pagina, pronto da disegnare.
@immutable
class _Frame {
  const _Frame(this.output, this.slide, this.files, this.every);

  final Output output;
  final SlideView slide;
  final Iterable<String> files;

  /// Ogni quanto cambia da solo, per un orologio.
  final Duration? every;
}

/// Disegna le pagine web accese, a ogni cambio.
final webOutputsProvider = Provider<void>(_WebOutputs.new);

class _WebOutputs {
  _WebOutputs(this._ref) {
    _ref
      ..listen(settingsProvider, (_, _) => _update())
      ..listen(projectionProvider, (_, _) => _update())
      ..onDispose(() {
        for (final page in _pages.values) {
          page.close();
        }
      });
    scheduleMicrotask(() {
      if (_ref.mounted) _update();
    });
  }

  final Ref _ref;
  final _pages = <String, _Page>{};

  void _update() {
    final settings = _ref.read(settingsProvider);
    final outputs = {
      for (final output in settings.outputs)
        if (output.kind == OutputKind.web && output.on && output.key.isNotEmpty)
          output.key: output,
    };
    if (!setEquals(outputs.keys.toSet(), _pages.keys.toSet())) {
      unawaited(
        _ref
            .read(toastProvider.notifier)
            .guard(
              'La pagina web non parte',
              () =>
                  _ref.read(engineProvider).setWebPages(outputs.keys.toList()),
            ),
      );
    }
    _pages.removeWhere((key, page) {
      if (outputs.containsKey(key)) return false;
      page.close();
      return true;
    });
    for (final MapEntry(:key, value: output) in outputs.entries) {
      (_pages[key] ??= _Page(_ref, key)).show(_frame(settings, output));
    }
  }

  _Frame _frame(AppSettings settings, Output output) {
    final state = _ref.read(projectionProvider).value;
    final live = state?.live;
    final theme = themeOn(settings, output, live);
    final idle = output.idleOf(settings.idle);
    final shown = live != null && !(state?.black ?? false);
    final kinds = {
      if (shown)
        for (final e in theme.elements)
          if (!e.hidden) e.kind,
    };
    return _Frame(
      output,
      SlideView(
        live.content,
        black: state?.black ?? false,
        theme: theme,
        idle: idle,
        transparent: true,
      ),
      [
        ...theme.files,
        ?idle.image,
      ].where((name) => !name.endsWith('.mp4') && !name.endsWith('.mov')),
      kinds.contains(ElementKind.count)
          ? const Duration(seconds: 1)
          : kinds.contains(ElementKind.clock) ||
                kinds.contains(ElementKind.date)
          ? const Duration(minutes: 1)
          : null,
    );
  }
}

/// Una pagina: disegna un'immagine alla volta, e se intanto cambia qualcosa conta
/// solo l'ultima.
class _Page {
  _Page(this._ref, this._key);

  final Ref _ref;
  final String _key;
  _Frame? _shown;
  _Frame? _next;
  bool _drawing = false;
  bool _closed = false;
  Timer? _timer;

  void show(_Frame frame) {
    final shown = _shown;
    // Le impostazioni cambiano anche per cose che qui non si vedono.
    if (shown != null &&
        shown.slide.content == frame.slide.content &&
        shown.slide.black == frame.slide.black &&
        shown.slide.theme == frame.slide.theme &&
        shown.slide.idle?.backdrop == frame.slide.idle?.backdrop) {
      return;
    }
    _shown = frame;
    unawaited(_draw(frame));
  }

  void close() {
    _closed = true;
    _timer?.cancel();
  }

  Future<void> _draw(_Frame frame) async {
    _next = frame;
    if (_drawing) return;
    _drawing = true;
    try {
      while (_next != null && !_closed) {
        final frame = _next!;
        _next = null;
        final png = await _ref.read(slidePictureProvider)(
          frame.slide,
          folder: _ref.read(libraryFolderProvider),
          files: frame.files,
        );
        if (png != null && !_closed && _ref.mounted) {
          await _ref.read(engineProvider).showOnWeb(_key, png);
        }
        _tick(frame);
      }
    } on Object catch (error, stack) {
      // La proiezione vera non ne risente.
      debugPrintStack(label: 'Pagina web: $error', stackTrace: stack);
    } finally {
      _drawing = false;
    }
  }

  /// Un orologio si ridisegna quando scatta davvero.
  void _tick(_Frame frame) {
    _timer?.cancel();
    final every = frame.every?.inMilliseconds;
    if (every == null || _closed) return;
    final passed = SlideClock.now().millisecondsSinceEpoch % every;
    _timer = Timer(Duration(milliseconds: every - passed), () {
      if (_shown case final shown? when !_closed) unawaited(_draw(shown));
    });
  }
}

/// Come si disegna una slide. Nei test se ne usa uno finto.
final slidePictureProvider =
    Provider<
      Future<Uint8List?> Function(
        SlideView slide, {
        required String folder,
        Iterable<String> files,
      })
    >((ref) => pictureOf);
