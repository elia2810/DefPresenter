import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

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
