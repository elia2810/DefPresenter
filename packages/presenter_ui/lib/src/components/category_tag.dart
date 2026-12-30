import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'pressable.dart';

/// Il segno colorato di una categoria di canti.
class CategoryMark extends StatelessWidget {
  const CategoryMark(this.color, {super.key});

  /// Il numero del colore. Senza, è una categoria che non c'è ancora.
  final int? color;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.category(color),
      borderRadius: BorderRadius.circular(context.shape(5, 5, 0)),
    ),
    child: SizedBox.square(dimension: context.shape(10, 9)),
  );
}

/// Una categoria da accendere e spegnere.
class CategoryChip extends StatelessWidget {
  const CategoryChip({
    super.key,
    required this.label,
    required this.color,
    required this.selected,
    this.plain = false,
    required this.onTap,
    this.onSecondaryTap,
  });

  final String label;
  final int? color;
  final bool selected;

  /// Senza segno: non è una categoria.
  final bool plain;
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    return Pressable(
      onTap: onTap,
      onSecondaryTap: onSecondaryTap,
      radius: shape.small,
      semanticLabel: label,
      toggled: selected,
      builder: (context, state) => Surface(
        color: selected
            ? colors.accent
            : state.hovered
            ? shape(colors.cardHover, colors.line)
            : shape(colors.card, colors.cardHover),
        radius: shape.small,
        ring: shape.isFlat && !selected ? colors.line : null,
        ringWidth: shape(2, 1),
        padding: EdgeInsets.symmetric(horizontal: shape(18, 12, 9)),
        constraints: BoxConstraints(
          minHeight: shape.control,
          maxHeight: shape.control,
          maxWidth: 260,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            // Sul fondo acceso il suo colore non si vedrebbe.
            if (!selected && !plain) CategoryMark(color),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: shape(
                  TextStyles.strong,
                  TextStyles.strong,
                  TextStyles.body,
                ).copyWith(color: selected ? colors.onAccent : colors.ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
