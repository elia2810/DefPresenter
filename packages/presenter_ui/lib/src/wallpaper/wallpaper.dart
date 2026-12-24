import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../svg_path.dart';
import '../theme/colors.dart';
import '../theme/theme.dart';
import 'wallpaper_paths.dart';

/// Gli sfondi disegnati. "La tua immagine" si aggiunge con [Wallpaper.image].
enum WallpaperKind {
  hills('Colline'),
  arches('Arcate'),
  rays('Raggi'),
  stars('Stelle'),
  plain('Tinta unita');

  const WallpaperKind(this.label);

  final String label;
}

/// Lo sfondo dell'app. Riempie lo spazio e sfuma quando cambia.
class Wallpaper extends StatelessWidget {
  const Wallpaper(this.kind, {super.key}) : image = null;

  /// L'immagine scelta dall'utente, ritagliata per riempire.
  const Wallpaper.image(ImageProvider this.image, {super.key})
    : kind = WallpaperKind.plain;

  final WallpaperKind kind;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final image = this.image;
    return ColoredBox(
      color: colors.sky,
      child: AnimatedSwitcher(
        duration: context.motion.fixed(Motion.wallpaper),
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, ?current]),
        child: image != null
            ? Image(
                key: ValueKey(image),
                image: image,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                gaplessPlayback: true,
                // Se il file non c'è più resta il colore di fondo.
                errorBuilder: (_, _, _) => const SizedBox.expand(),
              )
            : RepaintBoundary(
                key: ValueKey(kind),
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _WallpaperPainter(kind, colors),
                ),
              ),
      ),
    );
  }
}

class _WallpaperPainter extends CustomPainter {
  const _WallpaperPainter(this.kind, this.colors);

  final WallpaperKind kind;
  final PresenterColors colors;

  static const _canvas = Size(1600, 764);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Come `preserveAspectRatio="xMidYMid slice"`: riempie e resta centrato.
    final scale = math.max(
      size.width / _canvas.width,
      size.height / _canvas.height,
    );
    canvas
      ..clipRect(Offset.zero & size)
      ..translate(
        (size.width - _canvas.width * scale) / 2,
        (size.height - _canvas.height * scale) / 2,
      )
      ..scale(scale);

    switch (kind) {
      case WallpaperKind.hills:
        _shapes(canvas, WallpaperPaths.hills);
      case WallpaperKind.arches:
        _shapes(canvas, WallpaperPaths.arches);
      case WallpaperKind.rays:
        _shapes(canvas, WallpaperPaths.rays);
      case WallpaperKind.stars:
        _shapes(canvas, WallpaperPaths.stars.take(1));
        _stars(canvas, WallpaperPaths.smallStars, 13, colors.muted);
        _stars(canvas, WallpaperPaths.bigStars, 26, colors.moon);
        _shapes(canvas, WallpaperPaths.stars.skip(1));
      case WallpaperKind.plain:
        break;
    }
  }

  void _shapes(Canvas canvas, Iterable<WallpaperShape> shapes) {
    for (final (tone, data) in shapes) {
      canvas.drawPath(svgPath(data), Paint()..color = _color(tone));
    }
  }

  void _stars(
    Canvas canvas,
    List<(int, int)> centers,
    double radius,
    Color color,
  ) {
    final path = Path();
    for (final (cx, cy) in centers) {
      final x = cx.toDouble();
      final y = cy.toDouble();
      path
        ..moveTo(x, y - radius)
        ..quadraticBezierTo(x, y, x + radius, y)
        ..quadraticBezierTo(x, y, x, y + radius)
        ..quadraticBezierTo(x, y, x - radius, y)
        ..quadraticBezierTo(x, y, x, y - radius)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  Color _color(WallpaperTone tone) => switch (tone) {
    WallpaperTone.far => colors.far,
    WallpaperTone.middle => colors.middle,
    WallpaperTone.near => colors.near,
    WallpaperTone.moon => colors.moon,
  };

  @override
  bool shouldRepaint(_WallpaperPainter old) =>
      old.kind != kind || old.colors != colors;
}
