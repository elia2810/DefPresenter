import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/metrics.dart';
import '../theme/theme.dart';
import 'pressable.dart';

enum BlockStatus {
  idle(''),
  live('In proiezione'),
  black('Schermo nero');

  const BlockStatus(this.label);

  final String label;
}

/// Una strofa o un versetto da proiettare.
class TextBlock extends StatelessWidget {
  const TextBlock({
    super.key,
    required this.label,
    required this.text,
    this.status = BlockStatus.idle,
    this.wide = true,
    required this.onTap,
  });

  final String label;
  final String text;
  final BlockStatus status;

  /// Etichetta a sinistra del testo. Con `false` sta sopra, come nella griglia
  /// e sul telefono.
  final bool wide;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final live = status != BlockStatus.idle;
    final labelStyle = TextStyles.label.copyWith(
      color: live ? colors.onAccent : colors.muted,
      height: wide ? 1.72 : null,
    );
    final body = Text(
      text,
      style: TextStyles.body.copyWith(
        color: live ? colors.onAccent : colors.ink,
      ),
    );
    return Pressable(
      onTap: onTap,
      radius: Metrics.blockRadius,
      selected: live,
      builder: (context, state) {
        final motion = context.motion;
        final lift = state.hovered && !state.pressed ? (wide ? -2.0 : -3.0) : 0;
        return AnimatedContainer(
          duration: motion.fixed(Motion.hover),
          curve: Motion.pop,
          transform: Matrix4.translationValues(0, lift.toDouble(), 0),
          child: AnimatedScale(
            duration: motion.fixed(Motion.color),
            scale: state.pressed ? 0.98 : 1,
            child: Surface(
              color: live
                  ? colors.accent
                  : state.hovered
                  ? colors.cardHover
                  : colors.card,
              radius: Metrics.blockRadius,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              child: wide
                  ? Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 20,
                      children: [
                        SizedBox(
                          width: 104,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            spacing: 2,
                            children: [
                              Text(label, style: labelStyle),
                              if (live) Text(status.label, style: labelStyle),
                            ],
                          ),
                        ),
                        Expanded(child: body),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: 10,
                      children: [
                        Row(
                          spacing: 8,
                          children: [
                            Expanded(child: Text(label, style: labelStyle)),
                            if (live) Text(status.label, style: labelStyle),
                          ],
                        ),
                        body,
                      ],
                    ),
            ),
          ),
        );
      },
    );
  }
}
