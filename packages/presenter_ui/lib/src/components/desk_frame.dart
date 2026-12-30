import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'pressable.dart';

/// Le schede in cima alla finestra, per passare da una sezione all'altra.
class DeskTabs<T> extends StatelessWidget {
  const DeskTabs({
    super.key,
    required this.tabs,
    required this.value,
    required this.onChanged,
  });

  final Map<T, String> tabs;
  final T value;
  final ValueChanged<T> onChanged;

  static const height = 34.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return ColoredBox(
      color: colors.sky,
      child: SizedBox(
        height: height,
        child: Row(
          children: [
            for (final MapEntry(key: tab, value: label) in tabs.entries)
              Pressable(
                onTap: () => onChanged(tab),
                radius: 0,
                selected: tab == value,
                builder: (context, state) => Container(
                  height: height,
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  decoration: BoxDecoration(
                    color: tab == value
                        ? colors.panel
                        : colors.panel.withValues(
                            alpha: state.hovered ? 0.6 : 0,
                          ),
                    border: Border(
                      top: BorderSide(
                        width: 2,
                        color: tab == value
                            ? colors.highlight
                            : colors.highlight.withValues(alpha: 0),
                      ),
                    ),
                  ),
                  child: Text(
                    label,
                    maxLines: 1,
                    style: (tab == value ? TextStyles.strong : TextStyles.body)
                        .copyWith(
                          color: tab == value ? colors.ink : colors.muted,
                        ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Il titolo di un riquadro, con i suoi comandi a destra.
class DeskBar extends StatelessWidget {
  const DeskBar({super.key, required this.title, this.actions = const []});

  final String title;
  final List<Widget> actions;

  static const height = 36.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        border: Border(bottom: BorderSide(color: colors.sky)),
      ),
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.only(left: 12, right: 4),
          child: Row(
            spacing: 4,
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyles.strong.copyWith(color: colors.ink),
                  ),
                ),
              ),
              ...actions,
            ],
          ),
        ),
      ),
    );
  }
}

/// La riga in fondo alla finestra: dice com'è la situazione.
class DeskStatus extends StatelessWidget {
  const DeskStatus({
    super.key,
    required this.main,
    this.action,
    this.details = const [],
    this.trailing,
  });

  final String main;

  /// L'unico comando che può servire anche da qui.
  final Widget? action;
  final List<String> details;

  /// In fondo a destra, dopo tutto il resto.
  final Widget? trailing;

  static const height = 26.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = TextStyles.small.copyWith(height: 1.2, color: colors.muted);
    return ColoredBox(
      color: colors.sky,
      child: SizedBox(
        height: height,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            spacing: 18,
            children: [
              Expanded(
                child: Text(
                  main,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(color: colors.ink),
                ),
              ),
              ?action,
              for (final detail in details)
                Flexible(
                  flex: 0,
                  child: Text(detail, maxLines: 1, style: style),
                ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// La fessura tra due riquadri: trascinandola cambia la loro larghezza.
class Splitter extends StatefulWidget {
  const Splitter({
    super.key,
    required this.semanticLabel,
    required this.onDrag,
    required this.onEnd,
  });

  /// Lo spazio tra due riquadri.
  static const thickness = 4.0;

  final String semanticLabel;

  /// Quanto ci si è spostati a destra dall'ultima volta.
  final ValueChanged<double> onDrag;
  final VoidCallback onEnd;

  @override
  State<Splitter> createState() => _SplitterState();
}

class _SplitterState extends State<Splitter> {
  bool _active = false;

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.semanticLabel,
    child: MouseRegion(
      cursor: SystemMouseCursors.resizeColumn,
      onEnter: (_) => setState(() => _active = true),
      onExit: (_) => setState(() => _active = false),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onHorizontalDragUpdate: (details) => widget.onDrag(details.delta.dx),
        onHorizontalDragEnd: (_) => widget.onEnd(),
        onHorizontalDragCancel: widget.onEnd,
        child: ColoredBox(
          color: _active ? context.colors.highlight : context.colors.sky,
        ),
      ),
    ),
  );
}
