import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../components/qr_view.dart';
import '../svg_path.dart';
import 'slide_content.dart';
import 'slide_layout.dart';
import 'slide_media.dart';
import 'slide_theme.dart';

/// Un elemento della slide dentro al suo riquadro, sulla tela 1920×1080.
class ElementView extends StatelessWidget {
  const ElementView(
    this.element, {
    super.key,
    required this.content,
    this.still = true,
  });

  final SlideElement element;
  final SlideContent content;

  /// Orologio e conto alla rovescia fermi, per le anteprime.
  final bool still;

  @override
  Widget build(BuildContext context) {
    final e = element;
    final child = switch (e.kind) {
      ElementKind.words => _Words(e, content.text),
      ElementKind.title => _Words(e, content.reference ?? content.title),
      ElementKind.author => _Words(e, content.author),
      ElementKind.label => _Words(e, content.label),
      ElementKind.free => _Words(e, e.text),
      ElementKind.clock || ElementKind.date || ElementKind.count => _Ticking(
        still: still,
        every: e.kind == ElementKind.count
            ? const Duration(seconds: 1)
            : const Duration(minutes: 1),
        builder: (now) => switch (switch (e.kind) {
          ElementKind.clock => SlideClock.time(now),
          ElementKind.date => SlideClock.date(now),
          _ => SlideClock.left(e.text, now),
        }) {
          final text? => _Words(e, text),
          null => const SizedBox.expand(),
        },
      ),
      ElementKind.dots => CustomPaint(
        painter: _Dots(content.index, content.total, e.ink),
      ),
      ElementKind.shape => CustomPaint(painter: _Shape(e)),
      ElementKind.qr => _Qr(e.code),
      ElementKind.image => switch (SlideMedia.file(context, e.image)) {
        final file? => _Rounded(
          e.round,
          child: Image.file(
            file,
            fit: e.cover ? BoxFit.cover : BoxFit.contain,
            excludeFromSemantics: true,
            gaplessPlayback: true,
            errorBuilder: (_, _, _) => const SizedBox(),
          ),
        ),
        null => const SizedBox(),
      },
      ElementKind.video => switch (SlideMedia.file(context, e.video)) {
        final file? => _Rounded(
          e.round,
          child: LoopingVideo(
            file: file,
            fit: e.cover ? BoxFit.cover : BoxFit.contain,
            playing: !still,
          ),
        ),
        null => const SizedBox(),
      },
    };
    return Opacity(opacity: e.opacity / 100, child: child);
  }
}

/// Con gli angoli tondi, in percento del lato corto.
class _Rounded extends StatelessWidget {
  const _Rounded(this.round, {required this.child});

  final int round;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => ClipRRect(
      borderRadius: BorderRadius.circular(
        constraints.biggest.shortestSide * round / 100,
      ),
      child: SizedBox.fromSize(size: constraints.biggest, child: child),
    ),
  );
}

/// L'ora sulle slide. I test la possono fermare.
abstract final class SlideClock {
  static DateTime Function() now = DateTime.now;

  static const _days = [
    'lunedì',
    'martedì',
    'mercoledì',
    'giovedì',
    'venerdì',
    'sabato',
    'domenica',
  ];
  static const _months = [
    'gennaio',
    'febbraio',
    'marzo',
    'aprile',
    'maggio',
    'giugno',
    'luglio',
    'agosto',
    'settembre',
    'ottobre',
    'novembre',
    'dicembre',
  ];

  static String _two(int value) => '$value'.padLeft(2, '0');

  static String time(DateTime now) => '${_two(now.hour)}:${_two(now.minute)}';

  /// "domenica 28 dicembre".
  static String date(DateTime now) =>
      '${_days[now.weekday - 1]} ${now.day} ${_months[now.month - 1]}';

  /// L'ora e i minuti di un testo come "10:30". `null` se non è un'ora.
  static (int, int)? parse(String text) {
    final match = RegExp(r'^(\d{1,2})[:.](\d{2})$').firstMatch(text.trim());
    if (match == null) return null;
    final (hour, minute) = (int.parse(match[1]!), int.parse(match[2]!));
    return hour < 24 && minute < 60 ? (hour, minute) : null;
  }

  /// Quanto manca all'ora [until], come "04:59" o "1:20:00". `null` quando è
  /// arrivata: finito il conto non resta uno zero sullo schermo.
  static String? left(String until, DateTime now) {
    final target = parse(until);
    if (target == null) return null;
    var at = DateTime(now.year, now.month, now.day, target.$1, target.$2);
    // Poco prima di mezzanotte l'ora scelta può essere di domani.
    if (now.difference(at) > const Duration(hours: 12)) {
      at = DateTime(now.year, now.month, now.day + 1, target.$1, target.$2);
    }
    final seconds = (at.difference(now).inMilliseconds / 1000).ceil();
    if (seconds <= 0) return null;
    final rest = '${_two(seconds ~/ 60 % 60)}:${_two(seconds % 60)}';
    return seconds >= 3600 ? '${seconds ~/ 3600}:$rest' : rest;
  }
}

/// Si ridisegna a ogni minuto, o a ogni secondo, quando scatta davvero.
class _Ticking extends StatefulWidget {
  const _Ticking({
    required this.still,
    required this.every,
    required this.builder,
  });

  final bool still;
  final Duration every;
  final Widget Function(DateTime now) builder;

  @override
  State<_Ticking> createState() => _TickingState();
}

class _TickingState extends State<_Ticking> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _wait();
  }

  @override
  void didUpdateWidget(_Ticking old) {
    super.didUpdateWidget(old);
    if (old.still != widget.still || old.every != widget.every) _wait();
  }

  void _wait() {
    _timer?.cancel();
    if (widget.still) return;
    final every = widget.every.inMilliseconds;
    final passed = SlideClock.now().millisecondsSinceEpoch % every;
    _timer = Timer(Duration(milliseconds: every - passed), () {
      setState(() {});
      _wait();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.builder(SlideClock.now());
}

/// Una scritta, con la misura decisa da [SlideLayout].
class _Words extends StatelessWidget {
  const _Words(this.element, this.text);

  final SlideElement element;
  final String text;

  static const _shadow = Shadow(
    color: Color(0xA6000000),
    offset: Offset(0, 5),
    blurRadius: 22,
  );

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final e = element;
      final inner = SlideLayout.innerOf(e, Offset.zero & constraints.biggest);
      final layout = SlideLayout.text(text, e, inner.size);
      final style = SlideLayout.textStyle(layout.fontSize, e);
      final wraps = e.kind == ElementKind.words;
      Widget words(TextStyle style) => Text(
        e.shown(text),
        textAlign: e.align.text,
        textScaler: TextScaler.noScaling,
        softWrap: wraps,
        maxLines: wraps ? null : 1,
        overflow: TextOverflow.visible,
        style: style,
      );
      final shadows = [if (e.shadow) _shadow];
      Widget child = words(style.copyWith(shadows: shadows));
      if (e.outline) {
        // Il contorno è scuro sotto a una scritta chiara, e al contrario.
        final dark = e.ink.computeLuminance() > 0.4;
        child = Stack(
          children: [
            ExcludeSemantics(
              child: words(
                // Con un pennello suo non può avere anche un colore.
                TextStyle(
                  inherit: false,
                  fontFamily: style.fontFamily,
                  fontWeight: style.fontWeight,
                  fontVariations: style.fontVariations,
                  fontSize: style.fontSize,
                  height: style.height,
                  leadingDistribution: style.leadingDistribution,
                  letterSpacing: style.letterSpacing,
                  textBaseline: TextBaseline.alphabetic,
                  shadows: shadows,
                  foreground: Paint()
                    ..style = PaintingStyle.stroke
                    ..strokeJoin = StrokeJoin.round
                    ..strokeWidth = math.max(3, layout.fontSize * 0.09)
                    ..color = dark
                        ? const Color(0xFF000000)
                        : const Color(0xFFFFFFFF),
                ),
              ),
            ),
            words(style),
          ],
        );
      }
      final behind = e.boxInk.withValues(alpha: e.box / 100);
      final lines = e.box > 0 && e.boxLines;
      if (lines) {
        child = CustomPaint(
          painter: _LineBoxes(
            TextSpan(text: e.shown(text), style: style),
            align: e.align.text,
            wraps: wraps,
            color: behind,
          ),
          child: child,
        );
      }
      return DecoratedBox(
        decoration: BoxDecoration(
          color: lines ? null : behind,
          borderRadius: BorderRadius.circular(e.box > 0 ? 19 : 0),
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            inner.left,
            inner.top,
            constraints.maxWidth - inner.right,
            constraints.maxHeight - inner.bottom,
          ),
          child: Align(
            alignment: Alignment(e.align.x, e.vertical.y),
            child: child,
          ),
        ),
      );
    },
  );
}

/// Lo sfondo dietro a ogni riga, largo quanto le sue parole.
class _LineBoxes extends CustomPainter {
  const _LineBoxes(
    this.text, {
    required this.align,
    required this.wraps,
    required this.color,
  });

  final TextSpan text;
  final TextAlign align;
  final bool wraps;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final painter = TextPainter(
      text: text,
      textAlign: align,
      textDirection: TextDirection.ltr,
      textScaler: TextScaler.noScaling,
    )..layout(minWidth: wraps ? size.width : 0, maxWidth: _width(size));
    final em = text.style!.fontSize!;
    // Tutte insieme: dove due righe si toccano il colore non raddoppia.
    final path = Path();
    for (final line in painter.computeLineMetrics()) {
      if (line.width == 0) continue;
      final middle = line.baseline + (line.descent - line.ascent) / 2;
      path.addRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            line.left - em * 0.28,
            middle - em * 0.64,
            line.width + em * 0.56,
            em * 1.28,
          ),
          Radius.circular(em * 0.16),
        ),
      );
    }
    painter.dispose();
    canvas.drawPath(path, Paint()..color = color);
  }

  double _width(Size size) => wraps ? size.width : double.infinity;

  @override
  bool shouldRepaint(_LineBoxes old) =>
      old.text != text ||
      old.align != align ||
      old.wraps != wraps ||
      old.color != color;
}

/// Un pallino per slide, più grande quello di adesso.
class _Dots extends CustomPainter {
  const _Dots(this.index, this.total, this.color);

  final int index;
  final int total;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (total < 1) return;
    // Quando sono tanti si stringono, invece di uscire dal riquadro.
    final step = math.min(size.width / total, size.height * 1.1);
    final radius = math.min(step * 0.38, size.height / 2);
    final start = (size.width - step * (total - 1)) / 2;
    final paint = Paint()..color = color;
    for (var i = 0; i < total; i++) {
      canvas.drawCircle(
        Offset(start + step * i, size.height / 2),
        i == index ? radius : radius * 0.48,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(_Dots old) =>
      old.index != index || old.total != total || old.color != color;
}

class _Shape extends CustomPainter {
  const _Shape(this.element);

  final SlideElement element;

  /// Su una griglia 100×100.
  static const _star = 'M50 0Q50 50 100 50Q50 50 50 100Q50 50 0 50Q50 50 50 0Z';
  static const _cross = 'M42 0H58V28H86V44H58V100H42V44H14V28H42Z';

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint()..color = element.ink;
    final width = SlideLayout.canvas.width * element.edge / 100;
    final edge = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = element.edgeInk;
    final side = size.shortestSide;
    // Il bordo resta dentro al riquadro.
    final box = (Offset.zero & size).deflate(math.min(width, side) / 2);
    switch (element.shape) {
      case ElementShape.line || ElementShape.rectangle:
        final rect = RRect.fromRectAndRadius(
          box,
          Radius.circular(side * element.round / 100),
        );
        canvas.drawRRect(rect, fill);
        if (width > 0) canvas.drawRRect(rect, edge);
      case ElementShape.circle:
        final radius = box.shortestSide / 2;
        canvas.drawCircle(box.center, radius, fill);
        if (width > 0) canvas.drawCircle(box.center, radius, edge);
      case ElementShape.star || ElementShape.cross:
        final path = svgPath(
          element.shape == ElementShape.star ? _star : _cross,
        );
        canvas
          ..translate((size.width - side) / 2, (size.height - side) / 2)
          ..scale(side / 100)
          ..drawPath(path, fill);
        if (width > 0) {
          canvas.drawPath(path, edge..strokeWidth = width * 100 / side);
        }
    }
  }

  @override
  bool shouldRepaint(_Shape old) => old.element != element;
}

/// Sempre scuro su bianco, altrimenti un telefono non lo legge.
class _Qr extends StatelessWidget {
  const _Qr(this.code);

  final String code;

  @override
  Widget build(BuildContext context) {
    final dark = QrCode.unpack(code);
    if (dark.isEmpty) return const SizedBox();
    final side = math.sqrt(dark.length);
    return Center(
      child: AspectRatio(
        aspectRatio: 1,
        child: LayoutBuilder(
          builder: (context, constraints) => ColoredBox(
            color: const Color(0xFFFFFFFF),
            child: Padding(
              // Il margine di quattro quadretti che serve a chi inquadra.
              padding: EdgeInsets.all(constraints.maxWidth * 4 / (side + 8)),
              child: CustomPaint(painter: QrPainter(dark)),
            ),
          ),
        ),
      ),
    );
  }
}
