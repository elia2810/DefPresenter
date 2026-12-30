import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/colors.dart';
import '../theme/metrics.dart';
import '../theme/theme.dart';
import 'pressable.dart';

/// Casella della tavola dei libri sul telefono. Riempie lo spazio che riceve.
class BookCell extends StatelessWidget {
  const BookCell({
    super.key,
    required this.abbreviation,
    required this.name,
    this.group,
    this.selected = false,
    this.dimmed = false,
    this.showName = false,
    required this.onTap,
  });

  final String abbreviation;
  final String name;

  /// Senza gruppo la casella è neutra.
  final BookGroup? group;
  final bool selected;

  /// Vero quando la ricerca esclude questo libro.
  final bool dimmed;

  /// Il nome scritto piccolo sotto alla sigla.
  final bool showName;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ink = TextStyles.strong.copyWith(
      color: selected ? colors.page : colors.ink,
      height: 1,
    );
    return Pressable(
      onTap: onTap,
      radius: Metrics.cellRadius,
      semanticLabel: name,
      selected: selected,
      builder: (context, state) => AnimatedOpacity(
        duration: context.motion.fixed(Motion.color),
        opacity: dimmed ? 0.18 : 1,
        child: AnimatedScale(
          duration: context.motion.fixed(Motion.color),
          curve: Motion.pop,
          scale: state.pressed ? 0.94 : 1,
          child: Surface(
            color: selected
                ? colors.ink
                : colors.book(group, hovered: state.hovered),
            radius: Metrics.cellRadius,
            constraints: const BoxConstraints.expand(),
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                spacing: 5,
                children: [
                  Text(
                    abbreviation,
                    maxLines: 1,
                    style: ink.copyWith(fontSize: showName ? 17 : 16),
                  ),
                  if (showName)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: ink.copyWith(
                          fontSize: 11,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
