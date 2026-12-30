import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'pressable.dart';

/// Scelta tra poche opzioni affiancate.
class SegmentedSelector<T> extends StatelessWidget {
  const SegmentedSelector({
    super.key,
    required this.options,
    required this.value,
    required this.onChanged,
    this.expand = false,
    this.onCard = false,
    this.compact = false,
  });

  final Map<T, String> options;
  final T value;
  final ValueChanged<T> onChanged;

  /// Divide tutta la larghezza in parti uguali.
  final bool expand;

  /// Sta sopra una scheda, invece che direttamente sul pannello.
  final bool onCard;

  /// Più stretto, per quando le opzioni sono tante.
  final bool compact;

  @override
  Widget build(BuildContext context) => expand
      ? _bar(context)
      // Con le scritte grandi, su un telefono piccolo, si stringe un poco.
      : FittedBox(fit: BoxFit.scaleDown, child: _bar(context));

  Widget _bar(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: onCard
          ? context.colors.panel
          : context.shape(context.colors.card, context.colors.cardHover),
      borderRadius: BorderRadius.circular(context.shape.field),
      border: context.shape.isFlat
          ? Border.all(color: context.colors.line)
          : null,
    ),
    child: Padding(
      padding: EdgeInsets.all(context.shape(4, 2, 1)),
      child: Row(
        mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
        spacing: context.shape(4, 0),
        children: [
          for (final MapEntry(key: option, value: label) in options.entries)
            if (expand)
              Expanded(child: _segment(context, option, label))
            else
              _segment(context, option, label),
        ],
      ),
    ),
  );

  Widget _segment(BuildContext context, T option, String label) {
    final colors = context.colors;
    final shape = context.shape;
    final selected = option == value;
    // Nella Completa il colore è solo di ciò che è in proiezione.
    final (fill, onFill) = shape(
      (colors.accent, colors.onAccent),
      (colors.ink, colors.panel),
    );
    return Pressable(
      onTap: () => onChanged(option),
      radius: shape.small,
      selected: selected,
      builder: (context, state) => Surface(
        color: fill.withValues(
          alpha: selected
              ? 1
              : state.hovered
              ? 0.12
              : 0,
        ),
        radius: shape.small,
        padding: EdgeInsets.symmetric(
          horizontal: shape(
            compact
                ? 11
                : onCard
                ? 14
                : 18,
            compact ? 10 : 14,
          ),
        ),
        constraints: BoxConstraints(
          // Con il bordo resta alto come un pulsante.
          minHeight: shape.control - shape(0, 4, 2),
          maxHeight: shape.control - shape(0, 4, 2),
        ),
        child: Center(
          widthFactor: 1,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: shape(
              TextStyles.strong,
              TextStyles.strong,
              TextStyles.body,
            ).copyWith(color: selected ? onFill : colors.ink),
          ),
        ),
      ),
    );
  }
}
