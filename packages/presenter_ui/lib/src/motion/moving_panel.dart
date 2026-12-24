import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'motion.dart';

/// Un pannello che si sposta e cambia misura con la curva del mockup.
/// Va messo in uno [Stack].
///
/// Quando [visible] è falso sfuma verso [hiddenOffset], restando vivo.
class MovingPanel extends StatelessWidget {
  const MovingPanel({
    super.key,
    required this.rect,
    this.visible = true,
    this.hiddenOffset = Offset.zero,
    this.hiddenScale = 0.96,
    required this.child,
  });

  final Rect rect;
  final bool visible;
  final Offset hiddenOffset;
  final double hiddenScale;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = context.motion(Motion.panel);
    return AnimatedPositioned.fromRect(
      rect: rect,
      duration: duration,
      curve: Motion.standard,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: visible ? 1 : 0),
        duration: duration,
        curve: Motion.standard,
        builder: (context, presence, child) => Visibility(
          visible: visible || presence > 0.001,
          maintainState: true,
          child: IgnorePointer(
            ignoring: !visible,
            child: ExcludeFocus(
              excluding: !visible,
              child: Transform.translate(
                offset: hiddenOffset * (1 - presence),
                child: Transform.scale(
                  scale: hiddenScale + (1 - hiddenScale) * presence,
                  child: Opacity(
                    opacity: presence.clamp(0.0, 1.0),
                    child: child,
                  ),
                ),
              ),
            ),
          ),
        ),
        child: child,
      ),
    );
  }
}
