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
        color: value ? shape(colors.accent, colors.highlight) : colors.line,
        radius: 16,
        padding: EdgeInsets.all(shape(4, 3)),
        constraints: BoxConstraints.tight(
          shape(const Size(56, 32), const Size(34, 20)),
        ),
        child: AnimatedSlide(
          duration: motion.fixed(Motion.hover),
          curve: Motion.knob,
          offset: Offset(value ? 0.5 : 0, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: motion.fixed(Motion.color),
              width: shape(24, 14),
              height: shape(24, 14),
              decoration: BoxDecoration(
                color: value
                    ? shape(colors.onAccent, colors.panel)
                    : colors.ink,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
