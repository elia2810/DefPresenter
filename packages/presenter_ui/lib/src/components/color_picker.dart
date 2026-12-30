import 'package:flutter/widgets.dart';

import '../slide/backdrop.dart' show colorHex, readColor;
import '../theme/theme.dart';
import 'app_field.dart';
import 'panel.dart';
import 'popover.dart';
import 'pressable.dart';

/// Un colore qualsiasi: si sceglie sul quadro e sulla striscia, oppure
/// scrivendolo come "#ffc9ad".
class ColorPicker extends StatefulWidget {
  const ColorPicker({
    super.key,
    required this.value,
    required this.onDrag,
    required this.onChanged,
  });

  final Color value;

  /// Mentre si trascina, per far vedere subito com'è.
  final ValueChanged<Color> onDrag;

  /// Quando si lascia.
  final ValueChanged<Color> onChanged;

  @override
  State<ColorPicker> createState() => _ColorPickerState();
}

class _ColorPickerState extends State<ColorPicker> {
  /// Si tiene la tinta: con un grigio altrimenti andrebbe persa.
  late var _color = HSVColor.fromColor(widget.value);
  late final _text = TextEditingController(text: colorHex(widget.value));
  final _focus = FocusNode(debugLabel: 'Colore');

  static const _height = 130.0;
  static const _strip = 18.0;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _typed();
    });
  }

  @override
  void didUpdateWidget(ColorPicker old) {
    super.didUpdateWidget(old);
    if (widget.value.toARGB32() != _color.toColor().toARGB32()) {
      _color = HSVColor.fromColor(widget.value);
    }
    if (!_focus.hasFocus) _text.text = colorHex(widget.value);
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _typed() {
    if (!mounted) return;
    final typed = _text.text.trim();
    final color = readColor(typed.startsWith('#') ? typed : '#$typed');
    if (color == null) {
      _text.text = colorHex(widget.value);
    } else if (color != widget.value) {
      widget.onChanged(color);
    }
  }

  void _move(HSVColor color) {
    setState(() => _color = color);
    widget.onDrag(color.toColor());
  }

  Widget _area({
    required String label,
    required void Function(Offset at) onMove,
    required void Function(double step) onStep,
    required Widget child,
  }) => Semantics(
    label: label,
    slider: true,
    value: colorHex(_color.toColor()),
    increasedValue: '',
    decreasedValue: '',
    onIncrease: () => onStep(0.05),
    onDecrease: () => onStep(-0.05),
    child: LayoutBuilder(
      builder: (context, constraints) {
        void at(Offset local) => onMove(
          Offset(
            (local.dx / constraints.maxWidth).clamp(0, 1),
            (local.dy / constraints.maxHeight).clamp(0, 1),
          ),
        );
        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onPanDown: (details) => at(details.localPosition),
          onPanUpdate: (details) => at(details.localPosition),
          onPanEnd: (_) => widget.onChanged(_color.toColor()),
          onPanCancel: () => widget.onChanged(_color.toColor()),
          child: child,
        );
      },
    ),
  );

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    mainAxisSize: MainAxisSize.min,
    spacing: 12,
    children: [
      SizedBox(
        height: _height,
        child: _area(
          label: 'Quanto è acceso e quanto è chiaro',
          onMove: (at) =>
              _move(_color.withSaturation(at.dx).withValue(1 - at.dy)),
          onStep: (step) {
            _move(_color.withValue((_color.value + step).clamp(0, 1)));
            widget.onChanged(_color.toColor());
          },
          child: CustomPaint(painter: _Board(_color)),
        ),
      ),
      SizedBox(
        height: _strip,
        child: _area(
          label: 'Tinta',
          onMove: (at) => _move(_color.withHue(at.dx * 359.9)),
          onStep: (step) {
            _move(_color.withHue((_color.hue + step * 360) % 360));
            widget.onChanged(_color.toColor());
          },
          child: CustomPaint(painter: _Hues(_color.hue)),
        ),
      ),
      AppField(
        label: 'Codice del colore',
        showLabel: false,
        hint: '#ffc9ad',
        controller: _text,
        focusNode: _focus,
        onSubmitted: (_) {
          _typed();
          _focus.requestFocus();
        },
      ),
    ],
  );
}

class _Board extends CustomPainter {
  const _Board(this.color);

  final HSVColor color;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    final shape = RRect.fromRectAndRadius(area, const Radius.circular(8));
    final pure = HSVColor.fromAHSV(1, color.hue, 1, 1).toColor();
    canvas
      ..save()
      ..clipRRect(shape)
      ..drawRect(
        area,
        Paint()
          ..shader = LinearGradient(colors: [const Color(0xFFFFFFFF), pure])
              .createShader(area),
      )
      ..drawRect(
        area,
        Paint()
          ..shader = const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0x00000000), Color(0xFF000000)],
          ).createShader(area),
      )
      ..restore();
    _ring(
      canvas,
      Offset(size.width * color.saturation, size.height * (1 - color.value)),
      color.toColor(),
    );
  }

  @override
  bool shouldRepaint(_Board old) => old.color != color;
}

class _Hues extends CustomPainter {
  const _Hues(this.hue);

  final double hue;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(area, Radius.circular(size.height / 2)),
      Paint()
        ..shader = LinearGradient(
          colors: [
            for (var h = 0; h <= 360; h += 60)
              HSVColor.fromAHSV(1, h % 360, 1, 1).toColor(),
          ],
        ).createShader(area),
    );
    _ring(
      canvas,
      Offset(size.width * hue / 360, size.height / 2),
      HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
    );
  }

  @override
  bool shouldRepaint(_Hues old) => old.hue != hue;
}

/// Si vede su ogni colore: chiaro dentro e scuro fuori.
void _ring(Canvas canvas, Offset at, Color color) {
  canvas
    ..drawCircle(at, 9, Paint()..color = const Color(0xFF0B0B10))
    ..drawCircle(at, 8, Paint()..color = const Color(0xFFFFFFFF))
    ..drawCircle(at, 6, Paint()..color = color);
}

/// Il campione che apre [ColorPicker], in fondo ai colori già pronti.
class AnyColorButton extends StatelessWidget {
  const AnyColorButton({
    super.key,
    required this.value,
    required this.selected,
    required this.onDrag,
    required this.onChanged,
  });

  final Color value;

  /// Il colore non è tra quelli già pronti.
  final bool selected;
  final ValueChanged<Color> onDrag;
  final ValueChanged<Color> onChanged;

  @override
  Widget build(BuildContext context) => Popover(
    width: 240,
    alignEnd: true,
    anchor: (context, open) => Pressable(
      onTap: open,
      radius: context.shape(24, 14, 3),
      semanticLabel: 'Un altro colore',
      selected: selected,
      builder: (context, state) => Surface(
        color: const Color(0x00000000),
        radius: context.shape(24, 14, 3),
        ring: selected ? context.colors.ink : null,
        ringWidth: context.shape(3, 2),
        constraints: BoxConstraints.tight(Size.square(context.shape(48, 28))),
        alignment: Alignment.center,
        child: CustomPaint(
          painter: _Wheel(context.shape(15, 9, 1)),
          child: SizedBox.square(dimension: context.shape(30, 18)),
        ),
      ),
    ),
    content: (context, close) => Padding(
      padding: EdgeInsets.all(context.shape(16, 10)),
      child: Panel(
        radius: 0,
        child: ColorPicker(value: value, onDrag: onDrag, onChanged: onChanged),
      ),
    ),
  );
}

class _Wheel extends CustomPainter {
  const _Wheel(this.radius);

  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    final area = Offset.zero & size;
    canvas.drawRRect(
      RRect.fromRectAndRadius(area, Radius.circular(radius)),
      Paint()
        ..shader = SweepGradient(
          colors: [
            for (var h = 0; h <= 360; h += 60)
              HSVColor.fromAHSV(1, h % 360, 0.55, 1).toColor(),
          ],
        ).createShader(area),
    );
  }

  @override
  bool shouldRepaint(_Wheel old) => old.radius != radius;
}
