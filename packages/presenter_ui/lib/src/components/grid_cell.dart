import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/colors.dart';
import '../theme/theme.dart';
import 'app_icon.dart';
import 'icon_paths.dart';
import 'pressable.dart';

/// Casella della tavola della Bibbia sul PC: un libro, un capitolo o un
/// versetto. Riempie lo spazio che riceve.
class GridCell extends StatelessWidget {
  const GridCell({
    super.key,
    required this.label,
    this.name,
    required this.semanticLabel,
    this.group,
    required this.shade,
    required this.fontSize,
    this.selected = false,
    this.live = false,
    this.dimmed = false,
    required this.onTap,
    this.onDoubleTap,
  });

  final String label;

  /// Scritto in piccolo sotto alla sigla, se c'è posto.
  final String? name;
  final String semanticLabel;

  /// Senza gruppo la casella è neutra.
  final BookGroup? group;
  final CellShade shade;
  final double fontSize;
  final bool selected;

  /// Vero se è ciò che si vede sul proiettore.
  final bool live;

  /// Vero quando la ricerca esclude questo libro.
  final bool dimmed;
  final VoidCallback? onTap;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final name = this.name;
    final shape = context.shape;
    final ink = live
        ? colors.onLive
        : selected && shape.isDesk
        ? colors.onAccent
        : colors.bookInk;
    return Pressable(
      onTap: onTap,
      onDoubleTap: onDoubleTap,
      radius: context.shape.cell,
      semanticLabel: semanticLabel,
      selected: selected,
      builder: (context, state) => AnimatedOpacity(
        duration: context.motion.fixed(Motion.color),
        opacity: dimmed ? 0.18 : 1,
        child: Surface(
          color: live
              ? colors.live
              : colors.cell(
                  group,
                  selected ? CellShade.selected : shade,
                  hovered: state.hovered && !selected,
                ),
          radius: context.shape.cell,
          ring: selected && !shape.isDesk ? colors.bookInk : null,
          ringWidth: 2.5,
          constraints: const BoxConstraints.expand(),
          padding: const EdgeInsets.symmetric(horizontal: 3),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Le sigle lunghe si restringono nelle caselle strette.
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    style: TextStyles.strong.copyWith(
                      fontSize: fontSize,
                      height: 1.15,
                      color: ink,
                    ),
                  ),
                ),
              ),
              if (name != null)
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyles.body.copyWith(
                    fontSize: 11,
                    height: 1.3,
                    color: ink,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// La casella che porta ai numeri dopo o prima, quando non ci stanno tutti.
class ArrowCell extends StatelessWidget {
  const ArrowCell({
    super.key,
    required this.forward,
    required this.semanticLabel,
    required this.onTap,
  });

  final bool forward;
  final String semanticLabel;

  /// Con `null` non c'è altro da vedere da quella parte.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      onTap: onTap,
      radius: context.shape.cell,
      semanticLabel: semanticLabel,
      builder: (context, state) => AnimatedOpacity(
        duration: context.motion.fixed(Motion.color),
        opacity: onTap == null ? 0.3 : 1,
        child: Surface(
          color: state.hovered ? colors.accent : colors.cardHover,
          radius: context.shape.cell,
          constraints: const BoxConstraints.expand(),
          alignment: Alignment.center,
          child: AppIcon(
            forward ? IconPaths.next : IconPaths.previous,
            size: 18,
            strokeWidth: 2.6,
            color: state.hovered ? colors.onAccent : colors.ink,
          ),
        ),
      ),
    );
  }
}
