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
    return Pressable(
      onTap: onChanged == null ? null : () => onChanged!(!value),
      radius: 16,
      semanticLabel: semanticLabel,
      toggled: value,
      builder: (context, state) => Surface(
        color: value ? colors.accent : colors.line,
        radius: 16,
        padding: const EdgeInsets.all(4),
        constraints: BoxConstraints.tight(const Size(56, 32)),
        child: AnimatedSlide(
          duration: motion.fixed(Motion.hover),
          curve: Motion.knob,
          offset: Offset(value ? 0.5 : 0, 0),
          child: Align(
            alignment: Alignment.centerLeft,
            child: AnimatedContainer(
              duration: motion.fixed(Motion.color),
              width: 24,
              height: 24,
              decoration: BoxDecoration(
                color: value ? colors.onAccent : colors.ink,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
