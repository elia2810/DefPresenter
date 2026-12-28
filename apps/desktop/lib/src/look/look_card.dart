import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Uno degli aspetti dell'app, con un disegno di com'è.
class LookCard extends StatelessWidget {
  const LookCard({
    super.key,
    required this.look,
    required this.selected,
    required this.onTap,
  });

  final AppLook look;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OptionCard(
    title: look.label,
    subtitle: switch (look) {
      AppLook.classic => 'Pannelli sospesi, sfondi e pulsanti grandi',
      AppLook.desk => 'Riquadri a filo, righe compatte e schede in alto',
    },
    compact: true,
    selected: selected,
    preview: ClipRRect(
      borderRadius: BorderRadius.circular(context.shape(12, 2)),
      child: AspectRatio(
        aspectRatio: 16 / 10,
        child: CustomPaint(
          painter: _LookPainter(look, context.colors.brightness),
        ),
      ),
    ),
    onTap: onTap,
  );
}

/// L'app in piccolo, su una tela 320×200. Ogni disegno ha i colori del suo
/// aspetto, qualunque sia quello in uso.
class _LookPainter extends CustomPainter {
  const _LookPainter(this.look, this.brightness);

  final AppLook look;
  final Brightness brightness;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 320, size.height / 200);
    switch (look) {
      case AppLook.classic:
        _classic(
          canvas,
          PresenterColors.of(brightness, Tint.petrol, Accent.peach),
        );
      case AppLook.desk:
        _desk(canvas, PresenterColors.desk(brightness, Tint.petrol));
    }
  }

  static void _box(
    Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    double r,
    Color color,
  ) => canvas.drawRRect(
    RRect.fromRectAndRadius(Rect.fromLTWH(x, y, w, h), Radius.circular(r)),
    Paint()..color = color,
  );

  void _classic(Canvas canvas, PresenterColors c) {
    _box(canvas, 0, 0, 320, 200, 0, c.sky);
    canvas.drawPath(
      Path()
        ..moveTo(0, 130)
        ..cubicTo(80, 90, 150, 170, 320, 110)
        ..lineTo(320, 200)
        ..lineTo(0, 200)
        ..close(),
      Paint()..color = c.middle,
    );
    _box(canvas, 26, 12, 62, 176, 9, c.panel);
    _box(canvas, 94, 12, 122, 176, 9, c.panel);
    _box(canvas, 222, 12, 72, 74, 9, c.panel);
    _box(canvas, 32, 18, 50, 12, 5, c.card);
    for (var i = 0; i < 6; i++) {
      _box(canvas, 36, 40 + i * 20, i.isEven ? 38 : 30, 5, 2.5, c.muted);
    }
    for (var i = 0; i < 4; i++) {
      final live = i == 1;
      _box(canvas, 101, 32 + i * 38, 108, 32, 7, live ? c.accent : c.card);
      final ink = live ? c.onAccent : c.muted;
      _box(canvas, 132, 41 + i * 38, 62, 4, 2, ink);
      _box(canvas, 132, 50 + i * 38, 46, 4, 2, ink);
    }
    _box(canvas, 228, 18, 60, 34, 5, c.near);
    _box(canvas, 228, 68, 60, 12, 5, c.accent);
    _box(canvas, 5, 92, 16, 16, 5, c.panel);
    _box(canvas, 299, 92, 16, 16, 5, c.panel);
  }

  void _desk(Canvas canvas, PresenterColors c) {
    _box(canvas, 0, 0, 320, 200, 0, c.sky);
    _box(canvas, 0, 0, 34, 12, 0, c.panel);
    _box(canvas, 0, 0, 34, 1.5, 0, c.highlight);
    for (final (x, w) in [(8.0, 18.0), (44.0, 16.0), (72.0, 26.0)]) {
      _box(canvas, x, 5, w, 3, 1, c.muted);
    }
    for (final (x, w, h) in [
      (0.0, 78.0, 179.0),
      (80.0, 154.0, 179.0),
      (236.0, 84.0, 74.0),
    ]) {
      _box(canvas, x, 12, w, h, 0, c.panel);
    }
    _box(canvas, 236, 88, 84, 103, 0, c.panel);
    for (final (x, w) in [(0.0, 78.0), (80.0, 154.0)]) {
      _box(canvas, x, 12, w, 11, 0, c.card);
    }
    _box(canvas, 236, 88, 84, 11, 0, c.card);
    for (var i = 0; i < 13; i++) {
      final y = 28 + i * 12.0;
      final chosen = i == 3;
      if (chosen) _box(canvas, 0, y - 4, 78, 12, 0, c.accent);
      _box(
        canvas,
        6,
        y,
        34 + (i * 17 % 26),
        3.5,
        1,
        chosen ? c.onAccent : c.muted,
      );
    }
    for (var i = 0; i < 5; i++) {
      final y = 24 + i * 33.0;
      if (i == 1) {
        _box(canvas, 80, y, 154, 32, 0, c.live);
        _box(canvas, 81.5, y + 1.5, 151, 29, 0, c.liveCard);
      } else {
        _box(canvas, 80, y + 32, 154, 1, 0, c.sky);
      }
      _box(canvas, 87, y + 8, 24, 4, 1, c.muted);
      _box(canvas, 124, y + 8, 84, 4, 1, c.ink);
      _box(canvas, 124, y + 17, 62, 4, 1, c.ink);
    }
    _box(canvas, 236, 12, 84, 47, 0, const Color(0xFF1F4F5C));
    _box(canvas, 256, 70, 34, 10, 1.5, c.accent);
    _box(canvas, 240, 70, 13, 10, 1.5, c.cardHover);
    _box(canvas, 293, 70, 22, 10, 1.5, c.cardHover);
  }

  @override
  bool shouldRepaint(_LookPainter old) =>
      old.look != look || old.brightness != brightness;
}
