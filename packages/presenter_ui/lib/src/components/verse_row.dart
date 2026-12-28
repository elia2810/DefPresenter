import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'pressable.dart';

/// Un versetto nella colonna accanto alla tavola: numero e testo.
class VerseRow extends StatelessWidget {
  const VerseRow({
    super.key,
    required this.number,
    required this.text,
    this.selected = false,
    this.live = false,
    required this.onTap,
    this.onDoubleTap,
  });

  /// Anche "1-2", se la traduzione unisce due versetti.
  final String number;
  final String text;
  final bool selected;

  /// Vero se è ciò che si vede sul proiettore.
  final bool live;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    final desk = shape.isDesk;
    final ink = live && !desk ? colors.onLive : colors.ink;
    return Pressable(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      radius: shape.row,
      selected: selected || live,
      builder: (context, state) => Surface(
        color: live
            ? colors.liveCard
            : selected || state.hovered
            ? shape(colors.card, colors.cardHover)
            : colors.card.withValues(alpha: 0),
        radius: shape.row,
        ring: desk
            ? (live ? colors.live : null)
            : selected && !live
            ? colors.ink
            : null,
        padding: EdgeInsets.symmetric(
          horizontal: shape(14, 10),
          vertical: shape(11, 6),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(minWidth: shape(30, 24)),
              child: Text(
                number,
                style: TextStyles.strong.copyWith(color: ink),
              ),
            ),
            Expanded(
              child: Text(text, style: TextStyles.body.copyWith(color: ink)),
            ),
          ],
        ),
      ),
    );
  }
}
