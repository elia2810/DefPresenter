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
      ElementKind.shape => CustomPaint(painter: _Shape(e.shape, e.ink)),
      ElementKind.qr => _Qr(e.code),
      ElementKind.image => switch (SlideMedia.file(context, e.image)) {
        final file? => Image.file(
          file,
          fit: BoxFit.contain,
          excludeFromSemantics: true,
          gaplessPlayback: true,
          errorBuilder: (_, _, _) => const SizedBox(),
        ),
        null => const SizedBox(),
      },
    };
    return Opacity(opacity: e.opacity / 100, child: child);
  }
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
      return DecoratedBox(
        decoration: BoxDecoration(
          color: Color.fromRGBO(0, 0, 0, e.box / 100),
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
  const _Shape(this.shape, this.color);

  final ElementShape shape;
  final Color color;

  /// Su una griglia 100×100.
  static const _star = 'M50 0Q50 50 100 50Q50 50 50 100Q50 50 0 50Q50 50 50 0Z';
  static const _cross = 'M42 0H58V28H86V44H58V100H42V44H14V28H42Z';

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final side = size.shortestSide;
    switch (shape) {
      case ElementShape.line || ElementShape.rectangle:
        canvas.drawRect(Offset.zero & size, paint);
      case ElementShape.circle:
        canvas.drawCircle(size.center(Offset.zero), side / 2, paint);
      case ElementShape.star || ElementShape.cross:
        canvas
          ..translate((size.width - side) / 2, (size.height - side) / 2)
          ..scale(side / 100)
          ..drawPath(
            svgPath(shape == ElementShape.star ? _star : _cross),
            paint,
          );
    }
  }

  @override
  bool shouldRepaint(_Shape old) => old.shape != shape || old.color != color;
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
