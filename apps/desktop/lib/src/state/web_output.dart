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

/// Se c'è NDI, e chi guarda.
final ndiProvider = StreamProvider<NdiStatus>(
  (ref) => ref.watch(engineProvider).ndiStates(),
);

/// Come si chiama un output in rete.
String ndiName(Output output) => 'DefPresenter, ${output.name}';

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

/// Ciò che si vede su una pagina o in NDI, pronto da disegnare.
@immutable
class _Frame {
  const _Frame(this.output, this.slide, this.files, this.every);

  final Output output;
  final SlideView slide;
  final Iterable<String> files;

  /// Ogni quanto cambia da solo, per un orologio.
  final Duration? every;
}

/// Disegna le pagine web e gli output NDI accesi, a ogni cambio.
final drawnOutputsProvider = Provider<void>(_DrawnOutputs.new);

class _DrawnOutputs {
  _DrawnOutputs(this._ref) {
    _ref
      ..listen(settingsProvider, (_, _) => _update())
      ..listen(projectionProvider, (_, _) => _update())
      ..listen(
        ndiProvider.select((n) => n.value?.installed),
        (_, _) => _update(),
      )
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
  final _pages = <(OutputKind, String), _Page>{};
  Set<String> _web = const {};
  Map<String, String> _ndi = const {};

  void _update() {
    final settings = _ref.read(settingsProvider);
    final on = settings.outputs.where((o) => o.on);
    final web = {
      for (final output in on)
        if (output.kind == OutputKind.web && output.key.isNotEmpty) output.key,
    };
    if (!setEquals(web, _web)) {
      _web = web;
      unawaited(
        _ref
            .read(toastProvider.notifier)
            .guard(
              'La pagina web non parte',
              () => _ref.read(engineProvider).setWebPages(web.toList()),
            ),
      );
    }
    final ndi = {
      for (final output in on)
        if (output.kind == OutputKind.ndi) output.id: ndiName(output),
    };
    if (!mapEquals(ndi, _ndi)) {
      _ndi = ndi;
      unawaited(_ref.read(engineProvider).setNdiSources(ndi));
    }
    // Senza NDI non c'è nessuno a cui mandare le immagini.
    final installed = _ref.read(ndiProvider).value?.installed ?? false;
    final outputs = {
      for (final output in on)
        if (web.contains(output.key) && output.kind == OutputKind.web ||
            installed && output.kind == OutputKind.ndi)
          (output.kind, output.id): output,
    };
    _pages.removeWhere((key, page) {
      if (outputs.containsKey(key)) return false;
      page.close();
      return true;
    });
    for (final MapEntry(:key, value: output) in outputs.entries) {
      (_pages[key] ??= _Page(_ref)).show(_frame(settings, output));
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

/// Una pagina o un output NDI: disegna un'immagine alla volta, e se intanto cambia qualcosa conta
/// solo l'ultima.
class _Page {
  _Page(this._ref);

  final Ref _ref;
  _Frame? _shown;
  _Frame? _next;
  bool _drawing = false;
  bool _closed = false;
  Timer? _timer;

  void show(_Frame frame) {
    final shown = _shown;
    // Le impostazioni cambiano anche per cose che qui non si vedono.
    if (shown != null &&
        shown.output.key == frame.output.key &&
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
        final Output(:kind, :id, :key) = frame.output;
        final ndi = kind == OutputKind.ndi;
        final picture = await _ref.read(slidePictureProvider)(
          frame.slide,
          folder: _ref.read(libraryFolderProvider),
          files: frame.files,
          format: ndi ? PictureFormat.pixels : PictureFormat.png,
        );
        if (picture != null && !_closed && _ref.mounted) {
          final engine = _ref.read(engineProvider);
          const size = SlideLayout.canvas;
          await (ndi
              ? engine.showOnNdi(
                  id,
                  size.width.round(),
                  size.height.round(),
                  picture,
                )
              : engine.showOnWeb(key, picture));
        }
        _tick(frame);
      }
    } on Object catch (error, stack) {
      // La proiezione vera non ne risente.
      debugPrintStack(label: 'Diretta: $error', stackTrace: stack);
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
        PictureFormat format,
      })
    >((ref) => pictureOf);
