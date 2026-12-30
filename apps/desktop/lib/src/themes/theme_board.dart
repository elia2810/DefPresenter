import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/look.dart';
import '../state/theme_editor.dart';

/// Con quale testo si prova il tema.
enum ThemeSample {
  short('Strofa corta', SlideContent.sample),
  long('Strofa lunga', SlideContent.longSample),
  verse('Versetto', SlideContent.verseSample),
  longVerse('Versetto lungo', SlideContent.longVerseSample);

  const ThemeSample(this.label, this.content);

  final String label;
  final SlideContent content;
}

final themeSampleProvider = NotifierProvider<ThemeSamples, ThemeSample>(
  ThemeSamples.new,
);

class ThemeSamples extends Notifier<ThemeSample> {
  @override
  ThemeSample build() => ThemeSample.short;

  void choose(ThemeSample sample) => state = sample;
}

/// Da che lato si tira un elemento per cambiarne la misura.
enum _Grip {
  topLeft(-1, -1, SystemMouseCursors.resizeUpLeftDownRight),
  top(0, -1, SystemMouseCursors.resizeUpDown),
  topRight(1, -1, SystemMouseCursors.resizeUpRightDownLeft),
  right(1, 0, SystemMouseCursors.resizeLeftRight),
  bottomRight(1, 1, SystemMouseCursors.resizeUpLeftDownRight),
  bottom(0, 1, SystemMouseCursors.resizeUpDown),
  bottomLeft(-1, 1, SystemMouseCursors.resizeUpRightDownLeft),
  left(-1, 0, SystemMouseCursors.resizeLeftRight);

  const _Grip(this.x, this.y, this.cursor);

  final int x;
  final int y;
  final MouseCursor cursor;
}

/// La slide su cui si spostano e si ingrandiscono gli elementi.
class ThemeBoard extends ConsumerStatefulWidget {
  const ThemeBoard({super.key, required this.draft});

  final ThemeDraft draft;

  @override
  ConsumerState<ThemeBoard> createState() => _ThemeBoardState();
}

class _ThemeBoardState extends ConsumerState<ThemeBoard> {
  /// L'elemento com'era quando lo si è preso, e quanto ci si è spostati.
  SlideElement? _start;
  Offset _moved = Offset.zero;

  /// Le righe a cui si è agganciato, in percento.
  double? _guideX;
  double? _guideY;

  ThemeEditor get _editor => ref.read(themeEditorProvider.notifier);

  void _take(SlideElement element) {
    _editor.select(element.id);
    _start = element.locked ? null : element;
    _moved = Offset.zero;
  }

  /// [delta] è in percento dello schermo.
  void _drag(Offset delta, _Grip? grip) {
    final start = _start;
    final theme = ref.read(themeEditorProvider)?.theme;
    if (start == null || theme == null) return;
    _moved += delta;
    final next = grip == null ? _shift(start) : _resize(start, grip);
    _editor.drag(theme.withElement(next));
  }

  void _release() {
    _start = null;
    _editor.drop();
    setState(() => _guideX = _guideY = null);
  }

  /// Vicino al centro e ai margini si aggancia da solo.
  SlideElement _shift(SlideElement e) {
    (double, double?) snap(
      double position,
      double size,
      double margin,
      double reach,
    ) {
      for (final (line, own) in [
        (50.0, size / 2),
        (margin, 0.0),
        (100 - margin, size),
      ]) {
        if ((position + own - line).abs() < reach) return (line - own, line);
      }
      return (position, null);
    }

    final (x, guideX) = snap(e.x + _moved.dx, e.w, 6, 1);
    final (y, guideY) = snap(e.y + _moved.dy, e.h, 8, 1.3);
    setState(() {
      _guideX = guideX;
      _guideY = guideY;
    });
    return e.copyWith(x: x, y: y);
  }

  SlideElement _resize(SlideElement e, _Grip grip) {
    var (x, y, w, h) = (e.x, e.y, e.w, e.h);
    if (grip.x > 0) w = math.max(SlideElement.leastWidth, w + _moved.dx);
    if (grip.y > 0) h = math.max(SlideElement.leastHeight, h + _moved.dy);
    if (grip.x < 0) {
      final step = math.min(_moved.dx, w - SlideElement.leastWidth);
      (x, w) = (x + step, w - step);
    }
    if (grip.y < 0) {
      final step = math.min(_moved.dy, h - SlideElement.leastHeight);
      (y, h) = (y + step, h - step);
    }
    return e.copyWith(x: x, y: y, w: w, h: h);
  }

  @override
  Widget build(BuildContext context) {
    final sample = switch (widget.draft.song) {
      final song? => songContent(
        song.slides,
        widget.draft.slide,
        title: song.title,
        author: song.author,
      ),
      null => ref.watch(themeSampleProvider).content,
    };
    return Center(
      child: AspectRatio(
        aspectRatio: SlideLayout.canvas.aspectRatio,
        child: LayoutBuilder(
          builder: (context, constraints) =>
              _slide(context, constraints.biggest, sample),
        ),
      ),
    );
  }

  Widget _slide(BuildContext context, Size size, SlideContent sample) {
    final theme = widget.draft.theme;
    final selected = widget.draft.element;
    final line = context.colors.live;
    Rect place(SlideElement e) => Rect.fromLTWH(
      size.width * e.x / 100,
      size.height * e.y / 100,
      size.width * e.w / 100,
      size.height * e.h / 100,
    );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: Border.all(color: context.colors.line),
            ),
            child: ClipRect(
              child: ClearGround(
                child: SlideView(sample, theme: theme, transparent: true),
              ),
            ),
          ),
        ),
        for (final element in theme.elements)
          if (!element.hidden)
            Positioned.fromRect(
              key: ValueKey(element.id),
              rect: place(element),
              child: _frame(context, element, size, selected?.id == element.id),
            ),
        if (_guideX case final x?)
          Positioned(
            left: size.width * x / 100,
            top: -14,
            bottom: -14,
            width: 1.5,
            child: IgnorePointer(child: ColoredBox(color: line)),
          ),
        if (_guideY case final y?)
          Positioned(
            top: size.height * y / 100,
            left: -14,
            right: -14,
            height: 1.5,
            child: IgnorePointer(child: ColoredBox(color: line)),
          ),
        // Sopra a tutto, altrimenti un elemento vicino li coprirebbe.
        if (selected != null && !selected.hidden && !selected.locked)
          for (final grip in _Grip.values)
            _handle(context, selected, grip, place(selected), size),
      ],
    );
  }

  /// Trascina [child] e conta gli spostamenti in percento.
  Widget _draggable(
    SlideElement element,
    Size size, {
    _Grip? grip,
    required Widget child,
  }) => GestureDetector(
    behavior: HitTestBehavior.opaque,
    dragStartBehavior: DragStartBehavior.down,
    onTapDown: (_) => _take(element),
    onPanDown: (_) => _take(element),
    onPanUpdate: (details) => _drag(
      Offset(
        details.delta.dx / size.width * 100,
        details.delta.dy / size.height * 100,
      ),
      grip,
    ),
    onPanEnd: (_) => _release(),
    onPanCancel: _release,
    child: child,
  );

  Widget _frame(
    BuildContext context,
    SlideElement element,
    Size size,
    bool selected,
  ) => _HoverFrame(
    label: element.kind.caption,
    selected: selected,
    locked: element.locked,
    empty:
        element.kind.isFile && element.file == null ||
        element.kind == ElementKind.qr && element.code.isEmpty,
    wrap: (child) => _draggable(element, size, child: child),
  );

  Widget _handle(
    BuildContext context,
    SlideElement element,
    _Grip grip,
    Rect rect,
    Size size,
  ) {
    // Più grande di come si vede: così si prende facilmente.
    final reach = context.shape(26.0, 20.0);
    return Positioned(
      left: rect.center.dx + rect.width / 2 * grip.x - reach / 2,
      top: rect.center.dy + rect.height / 2 * grip.y - reach / 2,
      width: reach,
      height: reach,
      child: MouseRegion(
        cursor: grip.cursor,
        child: _draggable(
          element,
          size,
          grip: grip,
          child: Center(
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: const Color(0xFFFFFFFF),
                borderRadius: BorderRadius.circular(context.shape(7, 0)),
                border: Border.all(width: 2, color: _frameColor),
              ),
              child: SizedBox.square(dimension: context.shape(13, 9)),
            ),
          ),
        ),
      ),
    );
  }
}

/// Si deve vedere su ogni sfondo: è lo stesso con tutti i temi dell'app.
const _frameColor = Color(0xFF6E7BFF);

/// Il riquadro di un elemento, che si nota passandoci sopra.
class _HoverFrame extends StatefulWidget {
  const _HoverFrame({
    required this.label,
    required this.selected,
    required this.locked,
    required this.empty,
    required this.wrap,
  });

  final String label;
  final bool selected;
  final bool locked;

  /// Non c'è ancora niente da disegnare: lo si dice qui.
  final bool empty;
  final Widget Function(Widget child) wrap;

  @override
  State<_HoverFrame> createState() => _HoverFrameState();
}

class _HoverFrameState extends State<_HoverFrame> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final color = widget.selected
        ? _frameColor
        : _frameColor.withValues(alpha: _hovered || widget.empty ? 0.8 : 0);
    return Semantics(
      label: widget.label,
      selected: widget.selected,
      button: true,
      child: MouseRegion(
        cursor: widget.locked
            ? SystemMouseCursors.basic
            : SystemMouseCursors.move,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: widget.wrap(
          DecoratedBox(
            decoration: BoxDecoration(
              color: widget.empty ? const Color(0x40808080) : null,
              border: Border.all(
                color: color,
                width: widget.selected ? 2 : 1.5,
              ),
            ),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
