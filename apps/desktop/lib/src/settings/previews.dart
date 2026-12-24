import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

enum LayoutPreviewKind { vertical, grid, table, list }

/// I disegnini delle viste, presi dal mockup su una tela 220×96.
class LayoutPreview extends StatelessWidget {
  const LayoutPreview(this.kind, {super.key});

  final LayoutPreviewKind kind;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 220 / 96,
    child: CustomPaint(painter: _LayoutPainter(kind, context.colors)),
  );
}

class _LayoutPainter extends CustomPainter {
  const _LayoutPainter(this.kind, this.colors);

  final LayoutPreviewKind kind;
  final PresenterColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 220);
    void box(double x, double y, double w, double h, double r, Color color) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          Paint()..color = color,
        );
    switch (kind) {
      case LayoutPreviewKind.vertical:
        for (var i = 0; i < 4; i++) {
          box(30, 4 + i * 24, 160, 20, 6, colors.muted);
        }
      case LayoutPreviewKind.grid:
        for (final x in [30.0, 113.0]) {
          for (final y in [4.0, 52.0]) {
            box(x, y, 77, 42, 8, colors.muted);
          }
        }
      case LayoutPreviewKind.list:
        box(50, 4, 120, 18, 7, colors.muted);
        for (var i = 0; i < 4; i++) {
          box(50, 28 + i * 18, 120, 14, 5, colors.cardHover);
        }
      case LayoutPreviewKind.table:
        const cell = 18.0;
        const gap = 2.6;
        // Colonne alte come nella tavola vera, da sinistra a destra.
        const columns = [
          (BookGroup.pentateuch, 3),
          (BookGroup.history, 4),
          (BookGroup.history, 4),
          (BookGroup.poetry, 3),
          (BookGroup.majorProphets, 3),
          (BookGroup.minorProphets, 4),
          (BookGroup.minorProphets, 4),
          (BookGroup.gospelsAndActs, 3),
          (BookGroup.paul, 3),
          (BookGroup.otherLetters, 2),
        ];
        final left = (220 - columns.length * (cell + gap) + gap) / 2;
        for (final (c, (group, count)) in columns.indexed) {
          for (var r = 4 - count; r < 4; r++) {
            box(
              left + c * (cell + gap),
              7 + r * (cell + gap),
              cell,
              cell,
              4,
              colors.book(group),
            );
          }
        }
    }
  }

  @override
  bool shouldRepaint(_LayoutPainter old) =>
      old.kind != kind || old.colors != colors;
}

/// Uno schermo con il suo numero, su una tela 160×104.
class ScreenPreview extends StatelessWidget {
  const ScreenPreview(this.number, {super.key});

  final int number;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 160 / 104,
    child: FittedBox(
      child: CustomPaint(
        painter: _ScreenPainter(context.colors.cardHover),
        child: SizedBox(
          width: 160,
          height: 104,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 14, 22),
            child: Center(
              child: Text(
                '$number',
                textScaler: TextScaler.noScaling,
                style: TextStyles.strong.copyWith(fontSize: 36, height: 1),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _ScreenPainter extends CustomPainter {
  const _ScreenPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(14, 4, 132, 78),
          const Radius.circular(8),
        ),
        paint,
      )
      ..drawPath(
        Path()..addPolygon(const [
          Offset(66, 82),
          Offset(94, 82),
          Offset(99, 98),
          Offset(61, 98),
        ], true),
        paint,
      );
  }

  @override
  bool shouldRepaint(_ScreenPainter old) => old.color != color;
}
