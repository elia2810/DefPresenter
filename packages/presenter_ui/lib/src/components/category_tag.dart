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
      borderRadius: BorderRadius.circular(context.shape(5, 0)),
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
    required this.onTap,
  });

  final String label;
  final int? color;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    return Pressable(
      onTap: onTap,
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
        ring: shape.isDesk && !selected ? colors.line : null,
        ringWidth: shape(2, 1),
        padding: EdgeInsets.symmetric(horizontal: shape(14, 9)),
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
            if (!selected) CategoryMark(color),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: shape(
                  TextStyles.medium,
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
