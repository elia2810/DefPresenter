import 'package:flutter/widgets.dart';

/// Lo schermo del proiettore quando resta libero: un desktop qualsiasi, solo per
/// far capire che lì c'è Windows. Riempie lo spazio.
class FreeScreen extends StatelessWidget {
  const FreeScreen({super.key});

  @override
  Widget build(BuildContext context) =>
      const CustomPaint(painter: _DesktopPainter(), child: SizedBox.expand());
}

/// Su una tela 160×90. I colori non seguono il tema: sullo schermo non lo fanno.
class _DesktopPainter extends CustomPainter {
  const _DesktopPainter();

  static const _sky = Color(0xFFCFE0F2);
  static const _petals = [
    Color(0xFF7FB0EA),
    Color(0xFF4C8ADD),
    Color(0xFF2A63BD),
  ];
  static const _folder = Color(0xFFF4C65A);
  static const _page = Color(0xFFFFFFFF);
  static const _writing = Color(0xFF3B4D63);
  static const _bar = Color(0xFFEEF3F9);

  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..clipRect(Offset.zero & size)
      ..drawColor(_sky, BlendMode.src)
      ..scale(size.width / 160, size.height / 90);
    void box(double x, double y, double w, double h, double r, Color color) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            Radius.circular(r),
          ),
          Paint()..color = color,
        );
    for (final (i, color) in _petals.indexed) {
      final inset = i * 13.0;
      canvas.drawOval(
        Rect.fromLTRB(54 + inset, 28 + inset * 1.4, 128 - inset, 128),
        Paint()..color = color,
      );
    }
    for (var i = 0; i < 3; i++) {
      box(6, 6 + i * 13, 7, i == 2 ? 7 : 5.5, 0.8, i == 2 ? _page : _folder);
      box(5.5, 14 + i * 13, 8, 0.8, 0.4, _writing);
    }
    box(0, 84.5, 160, 5.5, 0, _bar);
    for (final (i, color) in [
      _petals.last,
      _folder,
      _petals[1],
      _writing,
    ].indexed) {
      box(71 + i * 4.8, 85.9, 2.8, 2.8, 0.6, color);
    }
    box(150, 86, 6.5, 0.9, 0.4, _writing);
    box(151.5, 87.7, 5, 0.9, 0.4, _writing);
  }

  @override
  bool shouldRepaint(_DesktopPainter old) => false;
}
