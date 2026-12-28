import 'package:flutter/widgets.dart';

import '../svg_path.dart';
import '../theme/theme.dart';

/// Un'icona a tratto del mockup, presa da `IconPaths`.
/// Usa il colore di [IconTheme], o quello del testo intorno.
class AppIcon extends StatelessWidget {
  const AppIcon(
    this.path, {
    super.key,
    this.size = 20,
    this.strokeWidth = 2,
    this.color,
  });

  final String path;
  final double size;

  /// Spessore del tratto sulla griglia 24×24.
  final double strokeWidth;
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(context.shape(size, size * 0.74)),
    painter: _IconPainter(
      path,
      strokeWidth,
      color ?? DefaultTextStyle.of(context).style.color!,
    ),
  );
}

class _IconPainter extends CustomPainter {
  const _IconPainter(this.path, this.strokeWidth, this.color);

  final String path;
  final double strokeWidth;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..scale(size.width / 24)
      ..drawPath(
        svgPath(path),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.path != path || old.color != color || old.strokeWidth != strokeWidth;
}
