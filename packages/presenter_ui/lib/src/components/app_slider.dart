import 'package:material_ui/material_ui.dart';

import '../theme/theme.dart';

/// Una quantità da scegliere trascinando, a passi regolari.
class AppSlider extends StatefulWidget {
  const AppSlider({
    super.key,
    required this.value,
    required this.min,
    required this.max,
    this.step = 5,
    required this.semanticLabel,
    this.describe,
    this.onDrag,
    required this.onChanged,
  });

  final int value;
  final int min;
  final int max;
  final int step;
  final String semanticLabel;

  /// Come si legge un valore. Di solito è una percentuale.
  final String Function(int value)? describe;

  /// Mentre si trascina, per far vedere subito com'è.
  final ValueChanged<int>? onDrag;

  /// Quando si lascia: è il momento di salvare.
  final ValueChanged<int> onChanged;

  @override
  State<AppSlider> createState() => _AppSliderState();
}

class _AppSliderState extends State<AppSlider> {
  double? _dragged;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return SliderTheme(
      data: SliderThemeData(
        trackHeight: context.shape(8, 4),
        thumbShape: RoundSliderThumbShape(
          enabledThumbRadius: context.shape(10, 7),
        ),
        activeTrackColor: colors.highlight,
        inactiveTrackColor: colors.line,
        thumbColor: colors.highlight,
        overlayColor: colors.highlight.withValues(alpha: 0.16),
        activeTickMarkColor: colors.highlight.withValues(alpha: 0),
        inactiveTickMarkColor: colors.line.withValues(alpha: 0),
      ),
      child: Slider(
        value: (_dragged ?? widget.value.toDouble()).clamp(
          widget.min.toDouble(),
          widget.max.toDouble(),
        ),
        min: widget.min.toDouble(),
        max: widget.max.toDouble(),
        divisions: (widget.max - widget.min) ~/ widget.step,
        semanticFormatterCallback: (v) =>
            '${widget.semanticLabel}, '
            '${widget.describe?.call(v.round()) ?? '${v.round()}%'}',
        onChanged: (v) {
          setState(() => _dragged = v);
          widget.onDrag?.call(v.round());
        },
        onChangeEnd: (v) {
          setState(() => _dragged = null);
          widget.onChanged(v.round());
        },
      ),
    );
  }
}
