import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

/// Il colore al centro della finestra.
Future<Color> centerColor(WidgetTester tester) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.byKey(const ValueKey('foto')),
  );
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData();
    final i = (image.height ~/ 2 * image.width + image.width ~/ 2) * 4;
    return [for (var c = 0; c < 3; c++) data!.getUint8(i + c)];
  });
  return Color.fromARGB(255, bytes![0], bytes[1], bytes[2]);
}

void main() {
  Widget show(ImageProvider image) => themed(
    RepaintBoundary(
      key: const ValueKey('foto'),
      child: Wallpaper.image(image, key: ValueKey(image)),
    ),
  );

  testWidgets('l\'immagine dell\'utente riempie lo sfondo', (tester) async {
    const green = Color(0xFF00FF00);
    final image = await tester.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(green, BlendMode.src);
      final picture = await recorder.endRecording().toImage(40, 10);
      final data = await picture.toByteData(format: ui.ImageByteFormat.png);
      return MemoryImage(data!.buffer.asUint8List());
    });

    await tester.pumpWidget(show(image!));
    await tester.runAsync(
      () => precacheImage(image, tester.element(find.byType(Wallpaper))),
    );
    await tester.pumpAndSettle();

    expect(await centerColor(tester), green);
    expect(
      tester.getSize(find.byType(Image)),
      tester.getSize(find.byType(Wallpaper)),
    );
  });

  testWidgets('un file rovinato lascia il colore di fondo', (tester) async {
    final broken = MemoryImage(Uint8List.fromList([1, 2, 3]));
    await tester.pumpWidget(show(broken));
    await tester.runAsync(
      () => Future<void>.delayed(const Duration(milliseconds: 100)),
    );
    await tester.pumpAndSettle();

    expect(tester.takeException(), isNull);
    final sky = PresenterColors.of(
      Brightness.dark,
      Tint.petrol,
      Accent.peach,
    ).sky;
    expect((await centerColor(tester)).toARGB32(), sky.toARGB32());
  });
}
