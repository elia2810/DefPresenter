import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/metrics.dart';
import '../theme/theme.dart';
import 'live_tag.dart';
import 'pressable.dart';

/// Riga di un elenco: un canto, un libro, un PC trovato in rete.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.selected = false,
    this.live = false,
    required this.onTap,
    this.onSecondaryTap,
  });

  final String title;
  final String? subtitle;

  /// Testo secondario a destra, come "28 capitoli".
  final String? trailing;
  final bool selected;

  /// Mostra il punto "In proiezione".
  final bool live;
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;

  @override
  Widget build(BuildContext context) =>
      context.shape.isDesk ? _low(context) : _tall(context);

  /// Una riga sola, per vederne tante insieme.
  Widget _low(BuildContext context) {
    final colors = context.colors;
    final ink = selected ? colors.onAccent : colors.ink;
    final muted = selected
        ? colors.onAccent.withValues(alpha: 0.75)
        : colors.muted;
    return Pressable(
      onTap: onTap,
      onSecondaryTap: onSecondaryTap,
      radius: context.shape.row,
      selected: selected,
      builder: (context, state) => ColoredBox(
        color: selected
            ? colors.accent
            : colors.cardHover.withValues(alpha: state.hovered ? 1 : 0),
        child: SizedBox(
          height: 30,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: title,
                      children: [
                        if (subtitle != null)
                          TextSpan(
                            text: '   $subtitle',
                            style: TextStyles.small.copyWith(color: muted),
                          ),
                      ],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyles.body.copyWith(color: ink),
                  ),
                ),
                if (trailing != null)
                  Text(
                    trailing!,
                    style: TextStyles.small.copyWith(color: muted),
                  ),
                if (live) const LiveTag('In proiezione'),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _tall(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      onTap: onTap,
      onSecondaryTap: onSecondaryTap,
      radius: Metrics.rowRadius,
      selected: selected,
      builder: (context, state) => Surface(
        color: selected || state.hovered
            ? colors.card
            : colors.card.withValues(alpha: 0),
        ring: selected ? colors.accent : null,
        radius: Metrics.rowRadius,
        constraints: const BoxConstraints(minHeight: 60),
        child: AnimatedPadding(
          duration: context.motion.fixed(Motion.color),
          curve: Curves.ease,
          padding: EdgeInsets.fromLTRB(state.hovered ? 20 : 16, 8, 16, 8),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyles.rowTitle.copyWith(color: colors.ink),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: TextStyles.small.copyWith(color: colors.muted),
                      ),
                  ],
                ),
              ),
              if (trailing != null)
                Text(
                  trailing!,
                  style: TextStyles.small.copyWith(color: colors.muted),
                ),
              if (live)
                Semantics(
                  label: 'In proiezione',
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: colors.live,
                      shape: BoxShape.circle,
                    ),
                    child: const SizedBox.square(dimension: 10),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
