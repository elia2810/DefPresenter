import 'package:flutter/widgets.dart';

import '../theme/metrics.dart';
import '../theme/theme.dart';
import 'app_icon.dart';
import 'icon_paths.dart';
import 'popover.dart';
import 'pressable.dart';

@immutable
class MenuOption<T> {
  const MenuOption({required this.value, required this.label, this.detail});

  final T value;
  final String label;
  final String? detail;
}

/// Pulsante discreto che apre un menu a tendina con una scelta attiva.
class MenuButton<T> extends StatelessWidget {
  const MenuButton({
    super.key,
    required this.label,
    required this.options,
    required this.value,
    required this.onSelected,
    this.small = false,
    this.width = 300,
  });

  final String label;
  final List<MenuOption<T>> options;
  final T value;
  final ValueChanged<T> onSelected;

  /// Testo piccolo e secondario, per stare sotto un titolo.
  final bool small;
  final double width;

  @override
  Widget build(BuildContext context) => Popover(
    width: width,
    anchor: _button,
    content: (context, close) => MenuList(
      children: [
        for (final option in options)
          MenuRow(
            label: option.label,
            detail: option.detail,
            selected: option.value == value,
            trailing: option.value == value
                ? AppIcon(
                    IconPaths.check,
                    strokeWidth: 2.2,
                    color: context.colors.ink,
                  )
                : null,
            onTap: () {
              close();
              onSelected(option.value);
            },
          ),
      ],
    ),
  );

  Widget _button(BuildContext context, VoidCallback open) {
    final colors = context.colors;
    return Pressable(
      onTap: open,
      radius: Metrics.smallRadius,
      builder: (context, state) => Surface(
        color: state.hovered ? colors.card : colors.card.withValues(alpha: 0),
        radius: Metrics.smallRadius,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        constraints: const BoxConstraints(
          minHeight: Metrics.touch,
          maxHeight: Metrics.touch,
        ),
        child: DefaultTextStyle.merge(
          style: (small ? TextStyles.small : TextStyles.body).copyWith(
            fontWeight: FontWeight.w500,
            color: small ? colors.muted : colors.ink,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 8,
            children: [
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const AppIcon(IconPaths.chevronDown, size: 16),
            ],
          ),
        ),
      ),
    );
  }
}
