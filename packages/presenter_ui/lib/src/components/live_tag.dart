import 'package:flutter/widgets.dart';

import '../theme/theme.dart';

/// "In proiezione", o cosa c'è a schermo, su un'etichetta che si nota.
class LiveTag extends StatelessWidget {
  const LiveTag(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.live,
        borderRadius: BorderRadius.circular(shape(12, 10, 2)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: shape(12, 9, 6),
          vertical: shape(3, 1),
        ),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyles.label.copyWith(height: 1.4, color: colors.onLive),
        ),
      ),
    );
  }
}
