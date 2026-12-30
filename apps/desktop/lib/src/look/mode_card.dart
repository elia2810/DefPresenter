import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Una modalità dell'app, con un disegno di com'è.
class ModeCard extends StatelessWidget {
  const ModeCard({
    super.key,
    required this.mode,
    required this.selected,
    required this.onTap,
  });

  final AppMode mode;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OptionCard(
    title: mode.label,
    subtitle: switch (mode) {
      AppMode.simple => 'Cerchi, apri e proietti',
      AppMode.full => 'Prepari anche temi, schermi e diretta',
    },
    compact: true,
    selected: selected,
    preview: ModePicture(mode),
    onTap: onTap,
  );
}

/// L'app in piccolo.
class ModePicture extends StatelessWidget {
  const ModePicture(this.mode, {super.key});

  final AppMode mode;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(context.shape(12, 2)),
    child: AspectRatio(
      aspectRatio: 16 / 9,
      child: CustomPaint(painter: _ModePainter(mode, context.colors)),
    ),
  );
}

/// Su una tela 320×180.
class _ModePainter extends CustomPainter {
  const _ModePainter(this.mode, this.colors);

  final AppMode mode;
  final PresenterColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 320, size.height / 180);
    void box(double x, double y, double w, double h, double r, Color color) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          Paint()..color = color,
        );
    final c = colors;
    box(0, 0, 320, 180, 0, c.page);
    final names = mode == AppMode.simple ? 3 : 4;
    for (var i = 0; i < names; i++) {
      box(20 + i * 58, 16, 46, 9, 2, i == 0 ? c.ink : c.line);
    }
    switch (mode) {
      case AppMode.simple:
        for (final (i, x) in [20.0, 112.0].indexed) {
          for (var y = 0; y < 2; y++) {
            final live = i == 0 && y == 1;
            box(x, 42 + y * 48, 86, 42, 10, live ? c.live : c.card);
          }
        }
        box(208, 16, 92, 116, 12, c.panel);
        box(216, 24, 76, 44, 7, c.cardHover);
        box(216, 78, 76, 18, 9, c.live);
      case AppMode.full:
        for (final (x, w) in [(20.0, 44.0), (70.0, 52.0), (240.0, 60.0)]) {
          box(x, 38, w, 126, 7, c.panel);
          for (var i = 0; i < 5; i++) {
            box(
              x + 7,
              50 + i * 13,
              w * (i.isEven ? 0.62 : 0.45),
              4,
              2,
              c.muted,
            );
          }
        }
        box(128, 38, 106, 72, 7, const Color(0xFF000000));
        final frame = RRect.fromRectAndRadius(
          const Rect.fromLTWH(140, 52, 82, 44),
          const Radius.circular(2),
        );
        canvas.drawRRect(
          frame,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5
            ..color = const Color(0xFFFFFFFF),
        );
        box(148, 62, 66, 7, 2, const Color(0xFFFFFFFF));
        box(148, 76, 48, 7, 2, const Color(0xFFFFFFFF));
        for (var i = 0; i < 3; i++) {
          box(128 + i * 36, 118, 32, 22, 5, i == 0 ? c.live : c.card);
        }
    }
  }

  @override
  bool shouldRepaint(_ModePainter old) =>
      old.mode != mode || old.colors != colors;
}
