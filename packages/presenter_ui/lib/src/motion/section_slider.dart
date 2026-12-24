import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'motion.dart';

/// Sezioni affiancate che scorrono in orizzontale, con lo sfondo che si muove
/// meno dell'interfaccia.
class SectionSlider extends StatelessWidget {
  const SectionSlider({
    super.key,
    required this.index,
    required this.sections,
    this.wallpaper,
    this.center = 0,
    this.parallax = true,
  });

  /// La sezione visibile.
  final int index;
  final List<Widget> sections;

  /// Disegnato dietro alle sezioni, più largo della finestra.
  final Widget? wallpaper;

  /// La sezione in cui lo sfondo è centrato.
  final int center;
  final bool parallax;

  /// Quanto lo sfondo è più largo della finestra e quanto si sposta a ogni
  /// sezione, in proporzione alla larghezza della finestra.
  static const _overscan = 0.30;
  static const _shift = 0.065;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      return TweenAnimationBuilder<double>(
        tween: Tween(end: index.toDouble()),
        duration: context.motion(Motion.section),
        curve: Motion.standard,
        builder: (context, position, _) => ClipRect(
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (wallpaper != null)
                Positioned(
                  left:
                      -width * _overscan / 2 +
                      (parallax ? (center - position) * _shift * width : 0),
                  width: width * (1 + _overscan),
                  top: 0,
                  bottom: 0,
                  child: wallpaper!,
                ),
              for (final (i, section) in sections.indexed)
                _Section(
                  key: ValueKey(i),
                  distance: i - position,
                  width: width,
                  active: i == index,
                  child: section,
                ),
            ],
          ),
        ),
      );
    },
  );
}

class _Section extends StatelessWidget {
  const _Section({
    super.key,
    required this.distance,
    required this.width,
    required this.active,
    required this.child,
  });

  final double distance;
  final double width;
  final bool active;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final presence = (1 - distance.abs()).clamp(0.0, 1.0);
    // Le sezioni lontane restano vive, ma non si vedono, non prendono il focus
    // e non consumano animazioni.
    return Visibility(
      visible: active || presence > 0,
      maintainState: true,
      child: ExcludeFocus(
        excluding: !active,
        child: IgnorePointer(
          ignoring: !active,
          child: ExcludeSemantics(
            excluding: !active,
            child: Transform.translate(
              offset: Offset(distance * width, 0),
              child: Transform.scale(
                scale: 0.9 + 0.1 * presence,
                child: Opacity(opacity: 0.35 + 0.65 * presence, child: child),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
