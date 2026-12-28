import 'dart:async';

import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/theme.dart';

@immutable
class PressState {
  const PressState({this.hovered = false, this.pressed = false});

  final bool hovered;
  final bool pressed;
}

/// Base di tutto ciò che si preme: mouse, tocco, tastiera, focus visibile e
/// lettori di schermo.
class Pressable extends StatefulWidget {
  const Pressable({
    super.key,
    required this.onTap,
    this.onDoubleTap,
    this.onSecondaryTap,
    required this.radius,
    this.semanticLabel,
    this.selected,
    this.toggled,
    required this.builder,
  });

  /// Con `null` è disattivato.
  final VoidCallback? onTap;

  /// Arriva dopo [onTap], che risponde già al primo clic senza aspettare di
  /// sapere se ne arriva un altro.
  final VoidCallback? onDoubleTap;

  /// Il clic destro.
  final VoidCallback? onSecondaryTap;

  /// Raggio del contorno di focus.
  final double radius;
  final String? semanticLabel;
  final bool? selected;
  final bool? toggled;
  final Widget Function(BuildContext context, PressState state) builder;

  @override
  State<Pressable> createState() => _PressableState();
}

class _PressableState extends State<Pressable> {
  bool _hovered = false;
  bool _pressed = false;
  bool _focused = false;

  /// Attivo per poco dopo un clic: il prossimo vale come doppio.
  Timer? _secondTap;

  @override
  void dispose() {
    _secondTap?.cancel();
    super.dispose();
  }

  void _onTap() {
    widget.onTap?.call();
    if (widget.onDoubleTap == null) return;
    final second = _secondTap?.isActive ?? false;
    _secondTap?.cancel();
    // Dopo un doppio clic si ricomincia da capo.
    _secondTap = second ? null : Timer(Motion.doubleClick, () {});
    if (second) widget.onDoubleTap!();
  }

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    return Semantics(
      // Un nodo suo: altrimenti può fondersi con un testo che gli sta accanto.
      container: true,
      button: widget.toggled == null,
      enabled: enabled,
      selected: widget.selected,
      toggled: widget.toggled,
      label: widget.semanticLabel,
      excludeSemantics: widget.semanticLabel != null,
      onTap: widget.semanticLabel != null ? widget.onTap : null,
      child: FocusableActionDetector(
        enabled: enabled,
        mouseCursor: enabled
            ? SystemMouseCursors.click
            : SystemMouseCursors.basic,
        onShowHoverHighlight: (value) => setState(() => _hovered = value),
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        actions: {
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) => widget.onTap?.call(),
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled ? _onTap : null,
          onTapDown: enabled ? (_) => _setPressed(true) : null,
          onTapUp: enabled ? (_) => _setPressed(false) : null,
          onTapCancel: enabled ? () => _setPressed(false) : null,
          onSecondaryTap: widget.onSecondaryTap,
          child: CustomPaint(
            foregroundPainter: _focused
                ? _FocusRing(
                    context.colors.highlight,
                    widget.radius,
                    // Tra riquadri a filo un contorno esterno non si vede.
                    inside: context.shape.isDesk,
                  )
                : null,
            child: widget.builder(
              context,
              PressState(hovered: _hovered, pressed: _pressed),
            ),
          ),
        ),
      ),
    );
  }
}

/// Contorno di 2 pixel, staccato di 2 dal bordo oppure subito dentro.
class _FocusRing extends CustomPainter {
  const _FocusRing(this.color, this.radius, {required this.inside});

  final Color color;
  final double radius;
  final bool inside;

  @override
  void paint(Canvas canvas, Size size) => canvas.drawRRect(
    RRect.fromRectAndRadius(
      (Offset.zero & size).inflate(inside ? -1 : 3),
      Radius.circular(inside ? radius : radius + 3),
    ),
    Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2,
  );

  @override
  bool shouldRepaint(_FocusRing old) =>
      old.color != color || old.radius != radius || old.inside != inside;
}

/// Fondo che cambia colore con dolcezza, con un bordo interno facoltativo.
class Surface extends StatelessWidget {
  const Surface({
    super.key,
    required this.color,
    required this.radius,
    this.ring,
    this.ringWidth = 2,
    this.padding = EdgeInsets.zero,
    this.constraints,
    this.alignment,
    required this.child,
  });

  final Color color;
  final double radius;
  final Color? ring;
  final double ringWidth;
  final EdgeInsets padding;
  final BoxConstraints? constraints;
  final AlignmentGeometry? alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final borderRadius = BorderRadius.circular(radius);
    return AnimatedContainer(
      duration: context.motion.fixed(Motion.color),
      curve: Curves.ease,
      padding: padding,
      constraints: constraints,
      alignment: alignment,
      decoration: BoxDecoration(color: color, borderRadius: borderRadius),
      foregroundDecoration: BoxDecoration(
        borderRadius: borderRadius,
        border: Border.all(
          color: ring ?? color.withValues(alpha: 0),
          width: ringWidth,
        ),
      ),
      child: child,
    );
  }
}
