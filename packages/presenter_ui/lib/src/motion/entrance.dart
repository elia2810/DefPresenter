import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'motion.dart';

/// Fa entrare [child] da destra. Con [index] crescente, gli elementi di un
/// elenco entrano uno dopo l'altro.
///
/// Per rifare l'entrata, cambia la `key`. Con [animate] falso l'elemento è già
/// al suo posto: serve per ciò che compare scorrendo un elenco.
class RiseIn extends StatelessWidget {
  const RiseIn({
    super.key,
    this.index = 0,
    this.delay = Duration.zero,
    this.animate = true,
    required this.child,
  });

  final int index;
  final Duration delay;
  final bool animate;
  final Widget child;

  @override
  Widget build(BuildContext context) => _Entrance(
    animate: animate,
    delay: delay + Motion.riseStep * index.clamp(0, Motion.riseMaxSteps),
    duration: Motion.rise,
    curve: Motion.enter,
    builder: (value, child) => Transform.translate(
      offset: Offset(Motion.enterFrom * (1 - value), 0),
      child: child,
    ),
    child: child,
  );
}

/// Fa comparire [child] ingrandendolo appena, per pannelli e finestre.
class GrowIn extends StatelessWidget {
  const GrowIn({
    super.key,
    this.duration = Motion.open,
    this.alignment = Alignment.center,
    required this.child,
  });

  final Duration duration;
  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => _Entrance(
    delay: Duration.zero,
    duration: duration,
    curve: Motion.standard,
    builder: (value, child) => Transform.scale(
      scale: 0.94 + 0.06 * value,
      alignment: alignment,
      child: child,
    ),
    child: child,
  );
}

class _Entrance extends StatefulWidget {
  const _Entrance({
    this.animate = true,
    required this.delay,
    required this.duration,
    required this.curve,
    required this.builder,
    required this.child,
  });

  /// Conta solo quando l'elemento nasce.
  final bool animate;
  final Duration delay;
  final Duration duration;
  final Curve curve;
  final Widget Function(double value, Widget child) builder;
  final Widget child;

  @override
  State<_Entrance> createState() => _EntranceState();
}

class _EntranceState extends State<_Entrance>
    with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(vsync: this);
  late Animation<double> _progress;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final motion = context.motion;
    if (motion.reduced || (!_started && !widget.animate)) {
      _progress = const AlwaysStoppedAnimation(1);
      _started = true;
      return;
    }
    if (_started) return;
    _started = true;
    final delay = motion(widget.delay);
    final total = delay + motion(widget.duration);
    _controller.duration = total;
    _progress = CurvedAnimation(
      parent: _controller,
      curve: Interval(
        delay.inMicroseconds / total.inMicroseconds,
        1,
        curve: widget.curve,
      ),
    );
    _controller.forward();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _progress,
    child: widget.child,
    builder: (context, child) {
      final value = _progress.value;
      return Opacity(
        opacity: value.clamp(0.0, 1.0),
        child: widget.builder(value, child!),
      );
    },
  );
}
