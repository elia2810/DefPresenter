import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'app_icon.dart';
import 'icon_paths.dart';

/// La casella davanti a una riga che si può scegliere. Si preme tutta la riga.
class CheckMark extends StatelessWidget {
  const CheckMark(this.checked, {super.key});

  final bool checked;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    return Semantics(
      checked: checked,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: checked ? colors.live : colors.field,
          borderRadius: BorderRadius.circular(shape(8, 5, 2)),
          border: Border.all(
            color: checked ? colors.live : colors.muted,
            width: shape(2, 1),
          ),
        ),
        child: SizedBox.square(
          dimension: shape(24, 16),
          child: checked
              ? AppIcon(
                  IconPaths.check,
                  size: shape(16, 12),
                  strokeWidth: 3,
                  color: colors.onLive,
                )
              : null,
        ),
      ),
    );
  }
}
