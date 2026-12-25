import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../svg_path.dart';
import '../theme/colors.dart';
import '../theme/theme.dart';
import 'wallpaper_paths.dart';

/// Gli sfondi disegnati. "La tua immagine" si aggiunge con [Wallpaper.image].
enum WallpaperKind {
  hills('Colline'),
  arches('Arcate'),
  rays('Raggi'),
  stars('Stelle'),
  plain('Tinta unita');

  const WallpaperKind(this.label);

  final String label;
}

/// Lo sfondo dell'app. Riempie lo spazio e sfuma quando cambia.
class Wallpaper extends StatelessWidget {
  const Wallpaper(this.kind, {super.key}) : image = null;

  /// L'immagine scelta dall'utente, ritagliata per riempire.
  const Wallpaper.image(ImageProvider this.image, {super.key})
    : kind = WallpaperKind.plain;

  final WallpaperKind kind;
  final ImageProvider? image;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final image = this.image;
    return ColoredBox(
      color: colors.sky,
      child: AnimatedSwitcher(
        duration: context.motion.fixed(Motion.wallpaper),
        layoutBuilder: (current, previous) =>
            Stack(fit: StackFit.expand, children: [...previous, ?current]),
        child: image != null
            ? Image(
                key: ValueKey(image),
                image: image,
                fit: BoxFit.cover,
                excludeFromSemantics: true,
                gaplessPlayback: true,
                // Se il file non c'è più resta il colore di fondo.
                errorBuilder: (_, _, _) => const SizedBox.expand(),
              )
            : RepaintBoundary(
                key: ValueKey(kind),
                child: CustomPaint(
                  size: Size.infinite,
                  painter: _WallpaperPainter(kind, colors),
                ),
              ),
      ),
    );
  }
}

/// Un disegno che si muove piano, per il proiettore. I colori non vengono dal
/// tema: sullo schermo devono essere sempre gli stessi.
class LivingWallpaper extends StatefulWidget {
  const LivingWallpaper(
    this.kind, {
    super.key,
    required this.colors,
    this.moving = true,
  });

  final WallpaperKind kind;
  final PresenterColors colors;
  final bool moving;

  @override
  State<LivingWallpaper> createState() => _LivingWallpaperState();
}

class _LivingWallpaperState extends State<LivingWallpaper>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker = createTicker(
    (elapsed) =>
        _time.value = elapsed.inMicroseconds / Duration.microsecondsPerSecond,
  );
  final _time = ValueNotifier(0.0);

  void _update() {
    final moving = widget.moving && !MediaQuery.disableAnimationsOf(context);
    if (moving == _ticker.isActive) return;
    if (moving) {
      _ticker.start();
    } else {
      _ticker.stop();
      _time.value = 0;
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _update();
  }

  @override
  void didUpdateWidget(LivingWallpaper old) {
    super.didUpdateWidget(old);
    _update();
  }

  @override
  void dispose() {
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: widget.colors.sky,
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.infinite,
        painter: _WallpaperPainter(widget.kind, widget.colors, _time),
      ),
    ),
  );
}

class _WallpaperPainter extends CustomPainter {
  const _WallpaperPainter(this.kind, this.colors, [this.time])
    : super(repaint: time);

  final WallpaperKind kind;
  final PresenterColors colors;

  /// Da quanti secondi si muove. All'inizio il disegno è quello fermo.
  final ValueListenable<double>? time;

  /// Va e viene tra -1 e 1 in [period] secondi, partendo da 0.
  double _sway(double period) =>
      math.sin((time?.value ?? 0) * 2 * math.pi / period);

  static const _canvas = Size(1600, 764);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    // Come `preserveAspectRatio="xMidYMid slice"`: riempie e resta centrato.
    final scale = math.max(
      size.width / _canvas.width,
      size.height / _canvas.height,
    );
    canvas
      ..clipRect(Offset.zero & size)
      ..translate(
        (size.width - _canvas.width * scale) / 2,
        (size.height - _canvas.height * scale) / 2,
      )
      ..scale(scale);

    switch (kind) {
      case WallpaperKind.hills:
        // Luna, poi le colline dalla più lontana alla più vicina.
        _moving(canvas, WallpaperPaths.hills, [
          Offset(0, -26 * _sway(28)),
          Offset(60 * _sway(32), 0),
          Offset(-54 * _sway(24), 0),
          Offset(64 * _sway(18), 0),
        ]);
      case WallpaperKind.arches:
        _moving(canvas, WallpaperPaths.arches, [
          Offset(44 * _sway(36), 0),
          Offset(30 * _sway(36), 0),
          Offset(16 * _sway(36), 0),
        ]);
      case WallpaperKind.rays:
        // I raggi girano attorno al loro centro, i cerchi stanno fermi.
        canvas
          ..save()
          ..translate(800, 860)
          ..rotate(0.12 * _sway(36))
          ..translate(-800, -860);
        _shapes(canvas, WallpaperPaths.rays.take(1));
        canvas.restore();
        _shapes(canvas, WallpaperPaths.rays.skip(1));
      case WallpaperKind.stars:
        _shapes(canvas, WallpaperPaths.stars.take(1));
        _stars(canvas, WallpaperPaths.smallStars, 13, colors.muted);
        _stars(canvas, WallpaperPaths.bigStars, 26, colors.moon);
        _shapes(canvas, WallpaperPaths.stars.skip(1));
      case WallpaperKind.plain:
        break;
    }
  }

  void _shapes(Canvas canvas, Iterable<WallpaperShape> shapes) {
    for (final (tone, data) in shapes) {
      canvas.drawPath(svgPath(data), Paint()..color = _color(tone));
    }
  }

  /// Ogni forma con il suo spostamento.
  void _moving(
    Canvas canvas,
    List<WallpaperShape> shapes,
    List<Offset> offsets,
  ) {
    for (final (i, shape) in shapes.indexed) {
      canvas
        ..save()
        ..translate(offsets[i].dx, offsets[i].dy);
      _shapes(canvas, [shape]);
      canvas.restore();
    }
  }

  void _stars(
    Canvas canvas,
    List<(int, int)> centers,
    double radius,
    Color color,
  ) {
    for (final (i, (cx, cy)) in centers.indexed) {
      final x = cx.toDouble();
      final y = cy.toDouble();
      final path = Path()
        ..moveTo(x, y - radius)
        ..quadraticBezierTo(x, y, x + radius, y)
        ..quadraticBezierTo(x, y, x, y + radius)
        ..quadraticBezierTo(x, y, x - radius, y)
        ..quadraticBezierTo(x, y, x, y - radius)
        ..close();
      // Ognuna brilla per conto suo. Ferme sono tutte accese.
      final fade = _sway(5.0 + i * 7 % 6).abs() * 0.75;
      canvas.drawPath(
        path,
        Paint()..color = color.withValues(alpha: color.a * (1 - fade)),
      );
    }
  }

  Color _color(WallpaperTone tone) => switch (tone) {
    WallpaperTone.far => colors.far,
    WallpaperTone.middle => colors.middle,
    WallpaperTone.near => colors.near,
    WallpaperTone.moon => colors.moon,
  };

  @override
  bool shouldRepaint(_WallpaperPainter old) =>
      old.kind != kind || old.colors != colors;
}
