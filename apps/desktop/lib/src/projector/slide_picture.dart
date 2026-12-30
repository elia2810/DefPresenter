import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Com'è fatta un'immagine.
enum PictureFormat {
  /// Compressa, per una pagina web.
  png(ui.ImageByteFormat.png),

  /// Rosso, verde, blu e trasparenza di ogni pixel, come li vuole NDI: i colori
  /// non sono moltiplicati per la trasparenza.
  pixels(ui.ImageByteFormat.rawStraightRgba);

  const PictureFormat(this._bytes);

  final ui.ImageByteFormat _bytes;
}

/// Disegna una slide fuori dallo schermo e ne fa un'immagine, per la diretta.
///
/// Usa gli stessi componenti del proiettore: le parole vanno a capo allo stesso
/// modo. Gli sfondi animati restano fermi e i video non si vedono.
Future<Uint8List?> pictureOf(
  SlideView slide, {
  required String folder,
  Iterable<String> files = const [],
  PictureFormat format = PictureFormat.png,
}) async {
  // Le immagini devono essere già pronte: qui si disegna una volta sola.
  await Future.wait([
    for (final name in files)
      _load(File('$folder${Platform.pathSeparator}$name')),
  ]);
  final boundary = RenderRepaintBoundary();
  final view = WidgetsBinding.instance.platformDispatcher.views.first;
  final root = RenderView(
    view: view,
    configuration: ViewConfiguration(
      logicalConstraints: BoxConstraints.tight(SlideLayout.canvas),
      physicalConstraints: BoxConstraints.tight(SlideLayout.canvas),
    ),
    child: boundary,
  );
  final pipeline = PipelineOwner()..rootNode = root;
  root.prepareInitialFrame();
  final focus = FocusManager();
  final owner = BuildOwner(focusManager: focus);
  final element = RenderObjectToWidgetAdapter<RenderBox>(
    container: boundary,
    child: MediaQuery(
      data: const MediaQueryData(size: SlideLayout.canvas),
      child: Directionality(
        textDirection: TextDirection.ltr,
        child: SlideMedia(folder: folder, child: slide),
      ),
    ),
  ).attachToRenderTree(owner);
  try {
    owner
      ..buildScope(element)
      ..finalizeTree();
    pipeline
      ..flushLayout()
      // Alcuni componenti si costruiscono solo sapendo quanto spazio hanno.
      ..flushCompositingBits()
      ..flushPaint();
    final image = await boundary.toImage();
    try {
      final data = await image.toByteData(format: format._bytes);
      return data?.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    } finally {
      image.dispose();
    }
  } finally {
    // Smonta tutto: immagini e orologi non devono restare in memoria.
    RenderObjectToWidgetAdapter<RenderBox>(container: boundary)
        .attachToRenderTree(owner, element);
    owner
      ..buildScope(element)
      ..finalizeTree();
    pipeline.rootNode = null;
    root.dispose();
    pipeline.dispose();
    focus.dispose();
  }
}

/// Aspetta che un'immagine sia pronta. Se non si legge si va avanti senza.
Future<void> _load(File file) {
  final done = Completer<void>();
  final stream = FileImage(file).resolve(ImageConfiguration.empty);
  late final ImageStreamListener listener;
  void finish() {
    if (done.isCompleted) return;
    done.complete();
    // Un poco dopo: intanto chi disegna la trova ancora in memoria.
    scheduleMicrotask(() => stream.removeListener(listener));
  }

  listener = ImageStreamListener(
    (image, _) {
      image.dispose();
      finish();
    },
    onError: (error, _) {
      debugPrint('Immagine non leggibile: $error');
      finish();
    },
  );
  stream.addListener(listener);
  return done.future;
}
