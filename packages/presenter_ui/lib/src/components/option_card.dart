import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'app_icon.dart';
import 'pressable.dart';

/// Scheda con un disegno e un nome, per scegliere uno sfondo o una vista.
class OptionCard extends StatelessWidget {
  const OptionCard({
    super.key,
    required this.title,
    this.subtitle,
    required this.preview,
    required this.selected,
    this.compact = false,
    required this.onTap,
  });

  final String title;
  final String? subtitle;
  final Widget preview;
  final bool selected;

  /// Il disegno arriva quasi al bordo, come per gli sfondi.
  final bool compact;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    // Nei riquadri a filo la scheda scelta è piena, come le righe degli elenchi.
    final filled = selected && shape.isFlat;
    return Pressable(
      onTap: onTap,
      radius: shape.card,
      selected: selected,
      builder: (context, state) => Surface(
        color: filled
            ? colors.accent
            : state.hovered
            ? colors.cardHover
            : colors.card,
        radius: shape.card,
        ring: selected
            ? shape(colors.accent, colors.ink, colors.accent)
            : shape.isFlat
            ? colors.line
            : null,
        ringWidth: shape(2.5, 2, selected ? 2 : 1),
        padding: compact
            ? shape(
                const EdgeInsets.fromLTRB(8, 8, 8, 12),
                const EdgeInsets.fromLTRB(5, 5, 5, 8),
                const EdgeInsets.fromLTRB(4, 4, 4, 6),
              )
            : EdgeInsets.all(shape(16, 10)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: preview),
            SizedBox(height: shape(compact ? 10 : 12, 6)),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 0),
              child: Text(
                title,
                style: (compact ? TextStyles.medium : TextStyles.strong)
                    .copyWith(color: filled ? colors.onAccent : colors.ink),
              ),
            ),
            if (subtitle != null)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 0),
                child: Text(
                  subtitle!,
                  style: TextStyles.small.copyWith(
                    color: filled
                        ? colors.onAccent.withValues(alpha: 0.8)
                        : colors.muted,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Voce di un menu laterale: una pagina delle impostazioni, una categoria.
class NavItem extends StatelessWidget {
  const NavItem({
    super.key,
    this.icon,
    this.leading,
    required this.label,
    this.trailing,
    required this.selected,
    this.receiving = false,
    required this.onTap,
    this.onSecondaryTap,
  });

  /// Nella Completa non c'è.
  final String? icon;

  /// Un segno che si vede sempre, al posto dell'icona.
  final Widget? leading;
  final String label;

  /// Testo secondario a destra, come un numero.
  final String? trailing;
  final bool selected;

  /// Ci si sta trascinando sopra qualcosa.
  final bool receiving;
  final VoidCallback? onTap;
  final VoidCallback? onSecondaryTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    final ink = selected ? colors.onAccent : colors.ink;
    return Pressable(
      onTap: onTap,
      onSecondaryTap: onSecondaryTap,
      radius: shape.row,
      selected: selected,
      builder: (context, state) => Surface(
        ring: receiving ? colors.live : null,
        color: selected
            ? colors.accent
            : state.hovered || receiving
            ? colors.cardHover
            : colors.cardHover.withValues(alpha: 0),
        radius: shape.row,
        padding: EdgeInsets.symmetric(horizontal: shape(16, 12)),
        constraints: BoxConstraints(
          minHeight: shape(52, 34, 30),
          maxHeight: shape(52, 34, 30),
        ),
        child: Row(
          spacing: 12,
          children: [
            if (leading case final leading?)
              leading
            else if (icon case final icon? when !shape.isDense)
              AppIcon(icon, strokeWidth: 1.8, color: ink),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: shape(
                  TextStyles.medium,
                  TextStyles.body,
                ).copyWith(color: ink),
              ),
            ),
            if (trailing != null)
              Text(
                trailing!,
                style: TextStyles.small.copyWith(
                  color: selected ? ink : colors.muted,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
