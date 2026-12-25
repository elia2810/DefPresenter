import 'package:flutter/widgets.dart';

import '../theme/metrics.dart';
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
    return Pressable(
      onTap: onTap,
      radius: Metrics.blockRadius,
      selected: selected,
      builder: (context, state) => Surface(
        color: state.hovered ? colors.cardHover : colors.card,
        radius: Metrics.blockRadius,
        ring: selected ? colors.accent : null,
        padding: compact
            ? const EdgeInsets.fromLTRB(8, 8, 8, 12)
            : const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            ExcludeSemantics(child: preview),
            SizedBox(height: compact ? 10 : 12),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 0),
              child: Text(
                title,
                style: (compact ? TextStyles.medium : TextStyles.strong)
                    .copyWith(color: colors.ink),
              ),
            ),
            if (subtitle != null)
              Padding(
                padding: EdgeInsets.symmetric(horizontal: compact ? 6 : 0),
                child: Text(
                  subtitle!,
                  style: TextStyles.small.copyWith(color: colors.muted),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Voce del menu laterale delle impostazioni.
class NavItem extends StatelessWidget {
  const NavItem({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String icon;
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ink = selected ? colors.onAccent : colors.ink;
    return Pressable(
      onTap: onTap,
      radius: Metrics.rowRadius,
      selected: selected,
      builder: (context, state) => Surface(
        color: selected
            ? colors.accent
            : state.hovered
            ? colors.card
            : colors.card.withValues(alpha: 0),
        radius: Metrics.rowRadius,
        padding: const EdgeInsets.symmetric(horizontal: 14),
        constraints: const BoxConstraints(minHeight: 48, maxHeight: 48),
        child: Row(
          spacing: 12,
          children: [
            AppIcon(icon, strokeWidth: 1.8, color: ink),
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyles.medium.copyWith(color: ink),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
