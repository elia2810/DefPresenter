import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../motion/entrance.dart';
import '../motion/motion.dart';
import '../theme/theme.dart';
import 'app_icon.dart';
import 'buttons.dart';
import 'icon_paths.dart';
import 'panel.dart';
import 'pressable.dart';

/// Un riquadro che si apre accanto a un pulsante, sopra a tutto il resto.
///
/// Si chiude da solo premendo Esc o cliccando altrove. Sta sotto al pulsante,
/// oppure sopra se sotto non c'è posto.
class Popover extends StatefulWidget {
  const Popover({
    super.key,
    this.width = 300,
    this.alignEnd = false,
    required this.anchor,
    required this.content,
  });

  final double width;

  /// Allinea i bordi destri invece dei sinistri.
  final bool alignEnd;
  final Widget Function(BuildContext context, VoidCallback open) anchor;
  final Widget Function(BuildContext context, VoidCallback close) content;

  @override
  State<Popover> createState() => _PopoverState();
}

class _PopoverState extends State<Popover> {
  final _overlay = OverlayPortalController();
  final _focus = FocusScopeNode(debugLabel: 'Riquadro');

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

  /// Dentro il riquadro frecce, spazio ed Esc servono a lui e non arrivano al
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
    // In un campo da compilare spazio e frecce sono del testo.
    if (key != LogicalKeyboardKey.escape && _isTyping) {
      return KeyEventResult.skipRemainingHandlers;
    }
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

  bool get _isTyping =>
      _focus.focusedChild?.context
          ?.findAncestorStateOfType<EditableTextState>() !=
      null;

  @override
  Widget build(BuildContext context) => OverlayPortal.overlayChildLayoutBuilder(
    controller: _overlay,
    overlayChildBuilder: (context, info) => Stack(
      children: [
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            excludeFromSemantics: true,
            onTap: _overlay.hide,
          ),
        ),
        CustomSingleChildLayout(
          delegate: _PopoverPlace(
            anchor: MatrixUtils.transformRect(
              info.childPaintTransform,
              Offset.zero & info.childSize,
            ),
            width: widget.width,
            alignEnd: widget.alignEnd,
          ),
          child: FocusScope(
            node: _focus,
            onKeyEvent: _onKey,
            child: GrowIn(
              duration: Motion.popover,
              alignment: Alignment.topCenter,
              child: _PopoverSurface(
                child: widget.content(context, _overlay.hide),
              ),
            ),
          ),
        ),
      ],
    ),
    child: widget.anchor(context, _open),
  );
}

class _PopoverPlace extends SingleChildLayoutDelegate {
  const _PopoverPlace({
    required this.anchor,
    required this.width,
    required this.alignEnd,
  });

  final Rect anchor;
  final double width;
  final bool alignEnd;

  static const _gap = 6.0;
  static const _margin = 8.0;

  double _below(Size size) => size.height - anchor.bottom - _gap - _margin;
  double _above() => anchor.top - _gap - _margin;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final room = math.max(_below(constraints.biggest), _above());
    return BoxConstraints(
      minWidth: math.min(width, constraints.maxWidth - 2 * _margin),
      maxWidth: math.min(width, constraints.maxWidth - 2 * _margin),
      maxHeight: room.clamp(120, 480),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size child) {
    final left = alignEnd ? anchor.right - child.width : anchor.left;
    final below = _below(size);
    final fitsBelow = child.height <= below || below >= _above();
    return Offset(
      left.clamp(
        _margin,
        math.max(_margin, size.width - child.width - _margin),
      ),
      fitsBelow ? anchor.bottom + _gap : anchor.top - _gap - child.height,
    );
  }

  @override
  bool shouldRelayout(_PopoverPlace old) =>
      old.anchor != anchor || old.width != width || old.alignEnd != alignEnd;
}

class _PopoverSurface extends StatelessWidget {
  const _PopoverSurface({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      InPanel(child: Builder(builder: _surface));

  Widget _surface(BuildContext context) {
    final colors = context.colors;
    final radius = context.shape.popover;
    return CustomPaint(
      painter: PanelShadow(colors.shadow, radius),
      foregroundPainter: PanelBorder(colors.line, radius),
      child: DecoratedBox(
        decoration: BoxDecoration(
          // Come un riquadro: caselle e pulsanti dentro devono vedersi.
          color: colors.panel,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyles.body.copyWith(color: colors.ink),
          child: SingleChildScrollView(child: child),
        ),
      ),
    );
  }
}

/// Le voci di un menu, una sotto l'altra.
class MenuList extends StatelessWidget {
  const MenuList({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(context.shape(8, 6, 4)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.shape(2, 0),
      children: children,
    ),
  );
}

/// Una voce di un menu.
class MenuRow extends StatelessWidget {
  const MenuRow({
    super.key,
    this.leading,
    required this.label,
    this.detail,
    this.selected,
    this.trailing,
    required this.onTap,
  });

  final Widget? leading;
  final String label;
  final String? detail;
  final bool? selected;
  final Widget? trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    final radius = shape(20.0, 12.0, shape.small);
    return Pressable(
      onTap: onTap,
      radius: radius,
      selected: selected,
      builder: (context, state) => AnimatedContainer(
        duration: context.motion.fixed(Motion.color),
        constraints: BoxConstraints(minHeight: shape(48, 34, 28)),
        padding: EdgeInsets.symmetric(
          horizontal: shape(14, 10),
          vertical: shape(6, 3),
        ),
        decoration: BoxDecoration(
          color: colors.cardHover.withValues(alpha: state.hovered ? 1 : 0),
          borderRadius: BorderRadius.circular(radius),
        ),
        child: Row(
          spacing: 12,
          children: [
            ?leading,
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: shape(
                      TextStyles.medium,
                      TextStyles.body,
                    ).copyWith(height: 1.3, color: colors.ink),
                  ),
                  if (detail != null)
                    Text(
                      detail!,
                      style: TextStyles.small.copyWith(
                        height: 1.3,
                        color: colors.muted,
                      ),
                    ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
      ),
    );
  }
}

/// La domanda prima di fare qualcosa che non si può annullare.
@immutable
class Confirmation {
  const Confirmation({
    required this.title,
    this.detail = 'Non si può annullare.',
    required this.action,
  });

  final String title;
  final String detail;

  /// Il pulsante che conferma, per esempio "Elimina".
  final String action;
}

@immutable
class MenuAction {
  const MenuAction({
    this.leading,
    required this.label,
    this.detail,
    this.checked = false,
    this.confirmation,
    required this.onSelected,
  });

  final Widget? leading;
  final String label;
  final String? detail;

  /// Ha la spunta: sceglierla di nuovo la toglie.
  final bool checked;

  /// Se c'è, si chiede conferma nello stesso riquadro.
  final Confirmation? confirmation;
  final VoidCallback onSelected;
}

/// Un pulsante che apre un elenco di azioni.
class ActionMenu extends StatelessWidget {
  const ActionMenu({
    super.key,
    required this.anchor,
    required this.actions,
    this.width = 250,
    this.alignEnd = true,
  });

  final Widget Function(BuildContext context, VoidCallback open) anchor;
  final List<MenuAction> actions;
  final double width;
  final bool alignEnd;

  @override
  Widget build(BuildContext context) => Popover(
    width: width,
    alignEnd: alignEnd,
    anchor: anchor,
    content: (context, close) => _Actions(actions: actions, close: close),
  );
}

class _Actions extends StatefulWidget {
  const _Actions({required this.actions, required this.close});

  final List<MenuAction> actions;
  final VoidCallback close;

  @override
  State<_Actions> createState() => _ActionsState();
}

class _ActionsState extends State<_Actions> {
  MenuAction? _asking;

  @override
  Widget build(BuildContext context) {
    if (_asking case final action?) {
      return _Question(
        confirmation: action.confirmation!,
        close: widget.close,
        onConfirmed: action.onSelected,
      );
    }
    return MenuList(
      children: [
        for (final action in widget.actions)
          MenuRow(
            leading: action.leading,
            label: action.label,
            detail: action.detail,
            selected: action.checked ? true : null,
            trailing: action.checked
                ? AppIcon(
                    IconPaths.check,
                    strokeWidth: 2.2,
                    color: context.colors.ink,
                  )
                : null,
            onTap: () {
              if (action.confirmation != null) {
                setState(() => _asking = action);
              } else {
                widget.close();
                action.onSelected();
              }
            },
          ),
      ],
    );
  }
}

/// Un pulsante che chiede conferma prima di agire.
class ConfirmButton extends StatelessWidget {
  const ConfirmButton({
    super.key,
    required this.anchor,
    required this.confirmation,
    required this.onConfirmed,
  });

  final Widget Function(BuildContext context, VoidCallback open) anchor;
  final Confirmation confirmation;
  final VoidCallback onConfirmed;

  @override
  Widget build(BuildContext context) => Popover(
    alignEnd: true,
    anchor: anchor,
    content: (context, close) => _Question(
      confirmation: confirmation,
      close: close,
      onConfirmed: onConfirmed,
    ),
  );
}

class _Question extends StatelessWidget {
  const _Question({
    required this.confirmation,
    required this.close,
    required this.onConfirmed,
  });

  final Confirmation confirmation;
  final VoidCallback close;
  final VoidCallback onConfirmed;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(context.shape(18, 12)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(confirmation.title, style: TextStyles.strong),
            Text(
              confirmation.detail,
              style: TextStyles.small.copyWith(color: context.colors.muted),
            ),
          ],
        ),
        Row(
          spacing: 8,
          children: [
            Expanded(
              child: AppButton(label: 'Annulla', onTap: close),
            ),
            Expanded(
              child: AppButton(
                label: confirmation.action,
                primary: true,
                onTap: () {
                  close();
                  onConfirmed();
                },
              ),
            ),
          ],
        ),
      ],
    ),
  );
}
