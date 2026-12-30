import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// Un riquadro sulla pagina. Con [floating] ci sta sopra, come una finestra.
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

  /// Sta sopra al resto: ha l'ombra e un bordo.
  final bool floating;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    final radius = this.radius ?? (floating ? shape.dialog : shape.panel);
    final content = ColoredBox(
      color: colors.panel,
      child: Padding(
        padding: padding,
        // Serve ai campi di testo di Material.
        child: Material(
          type: MaterialType.transparency,
          textStyle: Theme.of(context).textTheme.bodyMedium,
          child: InPanel(child: child),
        ),
      ),
    );
    if (radius == 0) return content;
    final rounded = ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: content,
    );
    if (!floating) return rounded;
    return CustomPaint(
      painter: PanelShadow(colors.shadow, radius),
      foregroundPainter: PanelBorder(colors.line, radius),
      child: rounded,
    );
  }
}

/// Il bordo di ciò che sta sopra al resto.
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

/// L'ombra di ciò che sta sopra al resto, solo fuori dal riquadro.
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
