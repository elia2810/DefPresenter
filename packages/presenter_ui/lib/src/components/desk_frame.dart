import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/shape.dart';
import '../theme/theme.dart';
import 'list_row.dart';
import 'pressable.dart';

/// Le schede in cima alla finestra, dove i riquadri sono a filo.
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
      color: colors.page,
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
                            ? colors.live
                            : colors.live.withValues(alpha: 0),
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

  static double heightOf(Shape shape) => shape(52, 46, 36);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    return DecoratedBox(
      decoration: shape.isFlat
          ? BoxDecoration(
              color: colors.card,
              border: Border(bottom: BorderSide(color: colors.page)),
            )
          : const BoxDecoration(),
      child: SizedBox(
        height: heightOf(shape),
        child: Padding(
          padding: shape(
            const EdgeInsets.only(left: 20, right: 10),
            const EdgeInsets.only(left: 16, right: 8),
            const EdgeInsets.only(left: 12, right: 4),
          ),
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
                    style: TextStyles.strong.copyWith(
                      fontSize: shape(20, 18, 16),
                      color: colors.ink,
                    ),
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
    this.live = false,
    this.action,
    this.details = const [],
    this.trailing,
  });

  final String main;

  /// Mette il punto di ciò che è in proiezione.
  final bool live;

  /// L'unico comando che può servire anche da qui.
  final Widget? action;
  final List<String> details;

  /// In fondo a destra, dopo tutto il resto.
  final Widget? trailing;

  static double heightOf(Shape shape) => shape(34, 34, 26);

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final style = TextStyles.small.copyWith(height: 1.2, color: colors.muted);
    return ColoredBox(
      color: colors.page,
      child: SizedBox(
        height: heightOf(context.shape),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: context.shape(28, 28, 12)),
          child: Row(
            spacing: 18,
            children: [
              if (live && !context.shape.isFlat)
                const ExcludeSemantics(child: LiveDot(label: '')),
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
  static double thicknessOf(Shape shape) => shape(10, 10, 4);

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
        child: Center(
          child: AnimatedContainer(
            duration: context.motion.fixed(Motion.color),
            width: context.shape(4, 4, double.infinity),
            decoration: BoxDecoration(
              color: _active
                  ? context.colors.live
                  : context.colors.live.withValues(alpha: 0),
              borderRadius: BorderRadius.circular(context.shape(2, 2, 0)),
            ),
          ),
        ),
      ),
    ),
  );
}
