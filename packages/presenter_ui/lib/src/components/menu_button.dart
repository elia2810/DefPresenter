import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../motion/entrance.dart';
import '../motion/motion.dart';
import '../theme/metrics.dart';
import '../theme/theme.dart';
import 'app_icon.dart';
import 'icon_paths.dart';
import 'panel.dart';
import 'pressable.dart';

@immutable
class MenuOption<T> {
  const MenuOption({required this.value, required this.label, this.detail});

  final T value;
  final String label;
  final String? detail;
}

/// Pulsante discreto che apre un menu a tendina con una scelta attiva.
///
/// Il menu si chiude scegliendo, premendo Esc o cliccando altrove.
class MenuButton<T> extends StatefulWidget {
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
  State<MenuButton<T>> createState() => _MenuButtonState<T>();
}

class _MenuButtonState<T> extends State<MenuButton<T>> {
  final _overlay = OverlayPortalController();
  final _focus = FocusScopeNode(debugLabel: 'Menu');

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _open() {
    _overlay.show();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  /// Dentro il menu frecce, spazio ed Esc servono al menu e non arrivano al
  /// resto dell'app.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final key = event.logicalKey;
    final handled = {
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.escape,
    };
    if (!handled.contains(key)) return KeyEventResult.ignored;
    if (event is KeyDownEvent) {
      if (key == LogicalKeyboardKey.arrowDown) {
        _focus.nextFocus();
      } else if (key == LogicalKeyboardKey.arrowUp) {
        _focus.previousFocus();
      } else if (key == LogicalKeyboardKey.escape) {
        _overlay.hide();
      } else if (_focus.focusedChild?.context case final context?) {
        Actions.maybeInvoke(context, const ActivateIntent());
      }
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return OverlayPortal.overlayChildLayoutBuilder(
      controller: _overlay,
      overlayChildBuilder: (context, info) {
        final anchor = MatrixUtils.transformRect(
          info.childPaintTransform,
          Offset.zero & info.childSize,
        );
        final left = anchor.left.clamp(
          8.0,
          (info.overlaySize.width - widget.width - 8).clamp(
            8.0,
            double.infinity,
          ),
        );
        final top = anchor.bottom + 6;
        return Stack(
          children: [
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                excludeFromSemantics: true,
                onTap: _overlay.hide,
              ),
            ),
            Positioned(
              left: left,
              top: top,
              width: widget.width,
              child: FocusScope(
                node: _focus,
                onKeyEvent: _onKey,
                child: GrowIn(
                  duration: const Duration(milliseconds: 400),
                  alignment: Alignment.topCenter,
                  child: _menu(context, info.overlaySize.height - top - 8),
                ),
              ),
            ),
          ],
        );
      },
      child: Pressable(
        onTap: _open,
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
            style: (widget.small ? TextStyles.small : TextStyles.body).copyWith(
              fontWeight: FontWeight.w500,
              color: widget.small ? colors.muted : colors.ink,
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 8,
              children: [
                Flexible(
                  child: Text(
                    widget.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const AppIcon(IconPaths.chevronDown, size: 16),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _menu(BuildContext context, double maxHeight) {
    final colors = context.colors;
    return CustomPaint(
      painter: PanelShadow(colors.shadow, 20),
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.cardHover,
          borderRadius: BorderRadius.circular(20),
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(maxHeight: maxHeight.clamp(120, 480)),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(8),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                for (final option in widget.options) _option(context, option),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _option(BuildContext context, MenuOption<T> option) {
    final colors = context.colors;
    final selected = option.value == widget.value;
    return Pressable(
      onTap: () {
        _overlay.hide();
        widget.onSelected(option.value);
      },
      radius: 13,
      selected: selected,
      builder: (context, state) => AnimatedContainer(
        duration: context.motion.fixed(Motion.color),
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        decoration: BoxDecoration(
          color: state.hovered ? colors.card : colors.card.withValues(alpha: 0),
          borderRadius: BorderRadius.circular(13),
        ),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    option.label,
                    style: TextStyles.medium.copyWith(
                      height: 1.3,
                      color: colors.ink,
                    ),
                  ),
                  if (option.detail != null)
                    Text(
                      option.detail!,
                      style: TextStyles.small.copyWith(
                        height: 1.3,
                        color: colors.muted,
                      ),
                    ),
                ],
              ),
            ),
            if (selected)
              AppIcon(IconPaths.check, strokeWidth: 2.2, color: colors.ink),
          ],
        ),
      ),
    );
  }
}
