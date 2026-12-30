import 'package:flutter/widgets.dart';

import '../theme/metrics.dart';
import '../theme/shape.dart';
import '../theme/theme.dart';
import 'app_icon.dart';
import 'live_tag.dart';
import 'pressable.dart';

/// Il pulsante in fondo a una riga, che non la apre.
@immutable
class RowAction {
  const RowAction({
    this.icon,
    this.label,
    required this.semanticLabel,
    this.active = false,
    required this.onTap,
  }) : assert(icon != null || label != null);

  final String? icon;

  /// Un testo di poche lettere, al posto dell'icona.
  final String? label;
  final String semanticLabel;

  /// Dice che è già fatto, per esempio che il canto è in scaletta.
  final bool active;
  final VoidCallback? onTap;
}

/// Riga di un elenco: un canto, un libro, un PC trovato in rete.
class ListRow extends StatelessWidget {
  const ListRow({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.twoLines = false,
    this.wraps = true,
    this.trailing,
    this.marks = const [],
    this.selected = false,
    this.live = false,
    this.action,
    required this.onTap,
    this.onSecondaryTap,
  });

  /// Una casella o un numero, davanti al titolo.
  final Widget? leading;
  final String title;
  final String? subtitle;

  /// Il sottotitolo sta sotto al titolo anche dove le righe sono basse.
  final bool twoLines;

  /// Un titolo lungo va a capo, dove le righe sono alte. In una griglia no: le
  /// righe sono tutte uguali.
  final bool wraps;

  /// Testo secondario a destra, come "28 capitoli".
  final String? trailing;

  /// Segni ed etichette a destra, come le categorie.
  final List<Widget> marks;
  final bool selected;

  /// Mostra il punto "In proiezione".
  final bool live;
  final RowAction? action;
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;

  @override
  Widget build(BuildContext context) {
    final shape = context.shape;
    final row = shape.isDense ? _low(context) : _tall(context);
    final action = this.action;
    if (action == null) return row;
    // Accanto alla riga e non dentro, così i lettori di schermo trovano due
    // pulsanti.
    return Stack(
      fit: StackFit.passthrough,
      children: [
        row,
        Positioned(
          top: 0,
          bottom: 0,
          right: shape(12, 8, 2),
          width: _actionWidth(shape),
          child: Center(
            child: _RowButton(action, onAccent: selected && shape.isDense),
          ),
        ),
      ],
    );
  }

  static double _actionWidth(Shape shape) => shape(44, 26);

  /// Lo spazio a destra, con il posto per il pulsante.
  double _end(Shape shape) =>
      action == null ? shape(20, 12) : _actionWidth(shape) + shape(16, 6);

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
      builder: (context, state) => Container(
        // Tonde e staccate dal bordo, oppure a filo.
        margin: context.shape(
          EdgeInsets.zero,
          const EdgeInsets.fromLTRB(6, 0, 6, 1),
          EdgeInsets.zero,
        ),
        decoration: BoxDecoration(
          color: selected
              ? colors.accent
              : colors.cardHover.withValues(alpha: state.hovered ? 1 : 0),
          borderRadius: BorderRadius.circular(context.shape.row),
        ),
        child: SizedBox(
          height: twoLines
              ? context.shape(52, 50, 46)
              : context.shape(34, 34, 30),
          child: Padding(
            padding: EdgeInsets.only(left: 12, right: _end(context.shape)),
            child: Row(
              spacing: 8,
              children: [
                if (leading != null)
                  DefaultTextStyle.merge(
                    style: TextStyles.small.copyWith(color: muted),
                    child: leading!,
                  ),
                Expanded(
                  child: Text.rich(
                    TextSpan(
                      text: title,
                      children: [
                        if (subtitle != null)
                          TextSpan(
                            text: twoLines ? '\n$subtitle' : '   $subtitle',
                            style: TextStyles.small.copyWith(color: muted),
                          ),
                      ],
                    ),
                    maxLines: twoLines ? 2 : 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyles.body.copyWith(
                      color: ink,
                      height: twoLines ? 1.3 : null,
                    ),
                  ),
                ),
                if (trailing != null)
                  Text(
                    trailing!,
                    style: TextStyles.small.copyWith(color: muted),
                  ),
                // C'è posto per una cosa sola.
                if (live && context.shape.isFlat)
                  const LiveTag('In proiezione')
                else if (live)
                  const LiveDot(label: 'In proiezione')
                else if (marks.isNotEmpty)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 3,
                    children: marks,
                  ),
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
      radius: Metrics.cardRadius,
      selected: selected,
      builder: (context, state) => Surface(
        color: selected || state.hovered ? colors.cardHover : colors.card,
        radius: Metrics.cardRadius,
        constraints: const BoxConstraints(minHeight: 68),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 8, _end(context.shape), 8),
          child: Row(
            spacing: 12,
            children: [
              if (leading != null)
                DefaultTextStyle.merge(
                  style: TextStyles.strong.copyWith(
                    color: live ? colors.live : colors.muted,
                  ),
                  child: leading!,
                ),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: wraps ? null : 1,
                      overflow: wraps ? null : TextOverflow.ellipsis,
                      style: TextStyles.rowTitle.copyWith(color: colors.ink),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: wraps ? null : 1,
                        overflow: wraps ? null : TextOverflow.ellipsis,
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
              if (marks.isNotEmpty)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 5,
                  children: marks,
                ),
              if (live) const LiveDot(label: 'In proiezione'),
            ],
          ),
        ),
      ),
    );
  }
}

/// Il punto di ciò che è a schermo.
class LiveDot extends StatelessWidget {
  const LiveDot({super.key, required this.label});

  /// Per i lettori di schermo.
  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    label: label,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.live,
        shape: BoxShape.circle,
      ),
      child: SizedBox.square(dimension: context.shape(10, 8)),
    ),
  );
}

class _RowButton extends StatelessWidget {
  const _RowButton(this.action, {required this.onAccent});

  final RowAction action;

  /// La riga è scelta, e quindi piena.
  final bool onAccent;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    // Dove c'è posto il pulsante ha un fondo suo.
    final filled = !shape.isDense;
    final ink = onAccent
        ? colors.onAccent
        : action.active
        ? (filled ? colors.onLive : colors.live)
        : (filled ? colors.ink : colors.muted);
    final fill = action.active ? colors.live : colors.ink;
    return Pressable(
      onTap: action.onTap,
      radius: shape.small,
      semanticLabel: action.semanticLabel,
      builder: (context, state) => Surface(
        color: filled
            ? fill.withValues(
                alpha: action.active
                    ? 1
                    : state.hovered
                    ? 0.18
                    : 0.08,
              )
            : ink.withValues(alpha: state.hovered ? 0.16 : 0),
        radius: shape.small,
        constraints: BoxConstraints.tightFor(
          width: shape(44, 26),
          height: shape(44, 26),
        ),
        alignment: Alignment.center,
        child: switch (action.icon) {
          final icon? => AppIcon(
            icon,
            size: shape(20, 14),
            strokeWidth: 2.2,
            color: ink,
          ),
          null => Text(
            action.label!,
            style: TextStyles.strong.copyWith(color: ink),
          ),
        },
      ),
    );
  }
}
