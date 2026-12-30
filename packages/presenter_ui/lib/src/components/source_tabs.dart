import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'app_icon.dart';
import 'icon_paths.dart';
import 'menu_button.dart';
import 'popover.dart';
import 'pressable.dart';

/// Le schede sopra al testo, una per versione. Con la freccetta si sceglie
/// quale versione mettere in quella scheda.
class SourceTabs<T> extends StatelessWidget {
  const SourceTabs({
    super.key,
    required this.tabs,
    required this.value,
    required this.onChanged,
    this.options = const [],
    this.onReplace,
  });

  /// Il valore e la sigla di ogni scheda.
  final List<(T, String)> tabs;
  final T value;
  final ValueChanged<T> onChanged;

  /// Tutte le versioni tra cui scegliere. Vuoto se le schede bastano già.
  final List<MenuOption<T>> options;
  final void Function(int tab, T value)? onReplace;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: context.colors.card,
      borderRadius: BorderRadius.circular(context.shape.field),
      border: context.shape.isFlat
          ? Border.all(color: context.colors.line)
          : null,
    ),
    child: Padding(
      padding: EdgeInsets.all(context.shape(4, 2, 1)),
      child: Row(
        spacing: context.shape(4, 0),
        children: [
          for (final (i, (tab, label)) in tabs.indexed)
            Expanded(child: _tab(context, i, tab, label)),
        ],
      ),
    ),
  );

  Widget _tab(BuildContext context, int index, T tab, String label) {
    final colors = context.colors;
    final selected = tab == value;
    final shape = context.shape;
    final height = shape.control - shape(0, 4, 2);
    final (fill, onFill) = shape(
      (colors.accent, colors.onAccent),
      (colors.ink, colors.panel),
    );
    final ink = selected ? onFill : colors.ink;
    final choice = options.isNotEmpty;
    return Surface(
      color: fill.withValues(alpha: selected ? 1 : 0),
      radius: shape.small,
      constraints: BoxConstraints(minHeight: height, maxHeight: height),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              onTap: () => onChanged(tab),
              radius: shape.small,
              selected: selected,
              builder: (context, state) => Container(
                height: height,
                alignment: choice ? Alignment.centerLeft : Alignment.center,
                padding: EdgeInsets.only(left: 12, right: choice ? 0 : 12),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: shape(
                    TextStyles.strong,
                    TextStyles.strong,
                    TextStyles.body,
                  ).copyWith(color: ink),
                ),
              ),
            ),
          ),
          if (choice)
            Popover(
              alignEnd: true,
              anchor: (context, open) => Pressable(
                onTap: open,
                radius: shape.small,
                semanticLabel: 'Cambia $label',
                builder: (context, state) => SizedBox(
                  width: 34,
                  height: height,
                  child: Center(
                    child: AppIcon(
                      IconPaths.chevronDown,
                      size: 16,
                      strokeWidth: 2.2,
                      color: ink,
                    ),
                  ),
                ),
              ),
              content: (context, close) => MenuList(
                children: [
                  for (final option in options)
                    MenuRow(
                      label: option.label,
                      detail: option.detail,
                      selected: option.value == tab,
                      onTap: () {
                        close();
                        onReplace?.call(index, option.value);
                      },
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
