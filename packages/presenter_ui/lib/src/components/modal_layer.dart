import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../motion/entrance.dart';
import '../motion/motion.dart';
import '../theme/colors.dart';
import '../theme/theme.dart';
import 'panel.dart';

/// Un pannello al centro che copre il resto finché non si decide.
///
/// Va messo sopra a tutto, fuori da chi ascolta i tasti dell'app: finché è
/// aperto la tastiera serve solo a lui.
class ModalLayer extends StatefulWidget {
  const ModalLayer({
    super.key,
    required this.label,
    this.maxWidth = 600,
    this.onDismiss,
    required this.child,
  });

  /// Per i lettori di schermo.
  final String label;
  final double maxWidth;

  /// Con il tasto Esc. Con `null` non si può chiudere così.
  final VoidCallback? onDismiss;
  final Widget child;

  @override
  State<ModalLayer> createState() => _ModalLayerState();
}

class _ModalLayerState extends State<ModalLayer> {
  final _focus = FocusScopeNode(debugLabel: 'Finestra');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) widget.onDismiss?.call();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final margin = MediaQuery.sizeOf(context).width < 900 ? 14.0 : 28.0;
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      namesRoute: true,
      label: widget.label,
      child: Stack(
        fit: StackFit.expand,
        children: [
          TweenAnimationBuilder(
            duration: context.motion.fixed(Motion.color),
            tween: Tween(begin: 0.0, end: 1.0),
            builder: (context, value, child) =>
                Opacity(opacity: value, child: child),
            child: const BlockSemantics(
              child: AbsorbPointer(
                child: ColoredBox(color: PresenterColors.veil),
              ),
            ),
          ),
          FocusScope(
            node: _focus,
            onKeyEvent: _onKey,
            child: Center(
              child: Padding(
                padding: EdgeInsets.all(margin),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: widget.maxWidth),
                  child: GrowIn(
                    duration: Motion.dialog,
                    child: Panel(floating: true, child: widget.child),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
