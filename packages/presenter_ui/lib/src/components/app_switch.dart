import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/theme.dart';
import 'pressable.dart';

class AppSwitch extends StatelessWidget {
  const AppSwitch({
    super.key,
    required this.value,
    required this.semanticLabel,
    required this.onChanged,
  });

  final bool value;
  final String semanticLabel;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final motion = context.motion;
    final shape = context.shape;
    return Pressable(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      radius: 16,
      semanticLabel: semanticLabel,
      toggled: value,
      builder: (context, state) => Surface(
        color: value ? colors.live : shape(colors.cardHover, colors.line),
        radius: 16,
        padding: EdgeInsets.all(shape(4, 4, 3)),
        constraints: BoxConstraints.tight(
          shape(const Size(56, 32), const Size(40, 24), const Size(34, 20)),
        ),
        child: AnimatedSlide(
          duration: motion.fixed(Motion.hover),
          curve: Motion.knob,
          offset: Offset(value ? 0.5 : 0, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: motion.fixed(Motion.color),
              width: shape(24, 16, 14),
              height: shape(24, 16, 14),
              decoration: BoxDecoration(
                color: value ? colors.onLive : colors.ink,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
