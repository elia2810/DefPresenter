import 'dart:ui';

import 'package:material_ui/material_ui.dart';

import '../theme/metrics.dart';
import '../theme/theme.dart';

/// Il pannello arrotondato con ombra. Pieno o trasparente, secondo il tema.
class Panel extends StatelessWidget {
  const Panel({
    super.key,
    this.padding = EdgeInsets.zero,
    this.radius = Metrics.panelRadius,
    required this.child,
  });

  final EdgeInsets padding;
  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final transparent = PresenterTheme.of(context).transparentPanels;
    final content = ColoredBox(
      color: transparent ? colors.panel.withValues(alpha: 0.74) : colors.panel,
      child: Padding(
        padding: padding,
        // Serve ai campi di testo di Material.
        child: Material(
          type: MaterialType.transparency,
          textStyle: TextStyles.body.copyWith(color: colors.ink),
          child: child,
        ),
      ),
    );
    return CustomPaint(
      painter: PanelShadow(colors.shadow, radius),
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
