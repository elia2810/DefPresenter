import 'package:flutter/widgets.dart';

import '../theme/metrics.dart';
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
    final ink = live ? colors.onAccent : colors.ink;
    return Pressable(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      radius: Metrics.rowRadius,
      selected: selected || live,
      builder: (context, state) => Surface(
        color: live
            ? colors.accent
            : selected || state.hovered
            ? colors.card
            : colors.card.withValues(alpha: 0),
        radius: Metrics.rowRadius,
        ring: selected && !live ? colors.ink : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 8,
          children: [
            ConstrainedBox(
              constraints: const BoxConstraints(minWidth: 30),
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
