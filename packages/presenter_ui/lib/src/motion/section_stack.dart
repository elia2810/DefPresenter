import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'motion.dart';

/// Le sezioni una sopra all'altra: se ne vede una, e quando si cambia quella nuova
/// entra da destra. Le altre restano vive, con ciò che si stava scrivendo.
class SectionStack extends StatefulWidget {
  const SectionStack({super.key, required this.index, required this.sections});

  /// La sezione visibile.
  final int index;
  final List<Widget> sections;

  @override
  State<SectionStack> createState() => _SectionStackState();
}

class _SectionStackState extends State<SectionStack>
    with SingleTickerProviderStateMixin {
  late final _entrance = AnimationController(vsync: this, value: 1);

  @override
  void didUpdateWidget(SectionStack old) {
    super.didUpdateWidget(old);
    if (old.index == widget.index) return;
    final motion = context.motion;
    if (motion.reduced) {
      _entrance.value = 1;
    } else {
      _entrance.duration = motion(Motion.rise);
      _entrance.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _entrance,
    builder: (context, child) {
      final value = Motion.enter.transform(_entrance.value);
      return Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: Transform.translate(
          offset: Offset(Motion.enterFrom * (1 - value), 0),
          child: child,
        ),
      );
    },
    child: IndexedStack(
      index: widget.index,
      sizing: StackFit.expand,
      children: widget.sections,
    ),
  );
}
