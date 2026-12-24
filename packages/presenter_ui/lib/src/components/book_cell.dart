import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/colors.dart';
import '../theme/metrics.dart';
import '../theme/theme.dart';
import 'pressable.dart';

/// Casella della tavola dei libri. Riempie lo spazio che riceve.
class BookCell extends StatelessWidget {
  const BookCell({
    super.key,
    this.number,
    required this.abbreviation,
    required this.name,
    this.group,
    this.selected = false,
    this.dimmed = false,
    this.onHover,
    required this.onTap,
  });

  /// Senza numero la sigla sta al centro, come sul telefono.
  final int? number;
  final String abbreviation;
  final String name;

  /// Senza gruppo la casella è neutra.
  final BookGroup? group;
  final bool selected;

  /// Vero quando la ricerca esclude questo libro.
  final bool dimmed;
  final ValueChanged<bool>? onHover;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final group = this.group;
    final ink = TextStyles.strong.copyWith(
      color: group == null ? colors.ink : colors.bookInk,
      height: 1,
    );
    return Pressable(
      onTap: onTap,
      radius: Metrics.smallRadius,
      semanticLabel: name,
      selected: selected,
      onHover: onHover,
      builder: (context, state) => AnimatedOpacity(
        duration: context.motion.fixed(Motion.color),
        opacity: dimmed ? 0.18 : 1,
        child: AnimatedScale(
          duration: context.motion.fixed(Motion.color),
          curve: Motion.pop,
          scale: state.pressed
              ? 0.92
              : state.hovered
              ? 1.1
              : 1,
          child: Surface(
            color: group == null ? colors.cardHover : colors.book(group),
            radius: Metrics.smallRadius,
            ring: selected ? colors.ink : null,
            ringWidth: 3,
            constraints: const BoxConstraints.expand(),
            padding: number == null
                ? EdgeInsets.zero
                : const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            child: number == null
                ? Center(
                    child: Text(
                      abbreviation,
                      style: ink.copyWith(fontSize: 16),
                    ),
                  )
                : Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '$number',
                        style: ink.copyWith(
                          fontSize: 12,
                          fontWeight: FontWeight.w400,
                        ),
                      ),
                      // Le sigle lunghe si restringono nelle caselle strette.
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(
                          abbreviation,
                          style: ink.copyWith(fontSize: 22),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
