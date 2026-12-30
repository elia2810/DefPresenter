import 'package:flutter/widgets.dart';

/// La scacchiera dietro a una slide trasparente: fa capire che lì si vedrà
/// altro, per esempio la telecamera. Non segue il tema dell'app.
class ClearGround extends StatelessWidget {
  const ClearGround({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      CustomPaint(painter: const _Squares(), child: child);
}

class _Squares extends CustomPainter {
  const _Squares();

  static const _across = 16;

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(const Color(0xFF8E8E96), BlendMode.src);
    final side = size.width / _across;
    final paint = Paint()..color = const Color(0xFFA6A6AE);
    for (var y = 0; y * side < size.height; y++) {
      for (var x = y % 2; x < _across; x += 2) {
        canvas.drawRect(Rect.fromLTWH(x * side, y * side, side, side), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_Squares old) => false;
}
