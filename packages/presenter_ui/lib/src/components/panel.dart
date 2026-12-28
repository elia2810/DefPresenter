import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// Il pannello arrotondato con ombra, pieno o trasparente secondo il tema. Da
/// scrivania è un riquadro piatto.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    this.padding = EdgeInsets.zero,
    this.radius,
    this.floating = false,
    required this.child,
  });

  final EdgeInsets padding;
  final double? radius;

  /// Sta sopra al resto, come una finestra: ha sempre l'ombra.
  final bool floating;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    final radius = this.radius ?? (floating ? shape.dialog : shape.panel);
    final transparent = PresenterTheme.of(context).transparentPanels;
    final content = ColoredBox(
      color: transparent ? colors.panel.withValues(alpha: 0.74) : colors.panel,
      child: Padding(
        padding: padding,
        // Serve ai campi di testo di Material.
        child: Material(
          type: MaterialType.transparency,
          textStyle: Theme.of(context).textTheme.bodyMedium,
          child: child,
        ),
      ),
    );
    if (shape.isDesk && !floating) return content;
    return CustomPaint(
      painter: PanelShadow(colors.shadow, radius),
      foregroundPainter: shape.isDesk ? PanelBorder(colors.line, radius) : null,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: transparent
            ? BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 22, sigmaY: 22),
                child: content,
              )
            : content,
      ),
    );
  }
}

/// Il bordo di ciò che da scrivania sta sopra al resto.
class PanelBorder extends CustomPainter {
  const PanelBorder(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      (Offset.zero & size).deflate(0.5),
      Radius.circular(radius),
    ),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke,
  );

  @override
  bool shouldRepaint(PanelBorder old) =>
      old.color != color || old.radius != radius;
}

/// L'ombra `0 24px 60px` del mockup. Resta solo fuori dal pannello, così non
/// scurisce quelli trasparenti.
class PanelShadow extends CustomPainter {
  const PanelShadow(this.color, this.radius);

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final box = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(radius),
    );
    canvas
      ..save()
      ..clipPath(
        Path()
          ..fillType = PathFillType.evenOdd
          ..addRect(box.outerRect.inflate(200))
          ..addRRect(box),
      )
      ..drawRRect(
        box.shift(const Offset(0, 24)),
        Paint()
          ..color = color
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 30),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(PanelShadow old) =>
      old.color != color || old.radius != radius;
}
