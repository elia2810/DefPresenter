import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../theme/metrics.dart';

/// Un QR su fondo bianco, uguale con ogni tema: così si legge sempre.
class QrView extends StatelessWidget {
  const QrView({
    super.key,
    required this.dark,
    required this.semanticLabel,
    this.size = 132,
  });

  /// Una riga dopo l'altra, `true` dove è scuro. Sono sempre un quadrato.
  final List<bool> dark;
  final String semanticLabel;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
    image: true,
    label: semanticLabel,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: const Color(0xFFFFFFFF),
        borderRadius: BorderRadius.circular(Metrics.pictureRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: CustomPaint(size: Size.square(size), painter: QrPainter(dark)),
      ),
    ),
  );
}

/// I quadretti, senza il margine bianco.
class QrPainter extends CustomPainter {
  const QrPainter(this.dark);

  final List<bool> dark;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.sqrt(dark.length).round();
    if (side == 0) return;
    final module = size.width / side;
    final paint = Paint()
      ..color = const Color(0xFF000000)
      ..isAntiAlias = false;
    // Riga per riga, unendo i quadretti vicini: niente fessure in mezzo.
    for (var y = 0; y < side; y++) {
      var x = 0;
      while (x < side) {
        final start = x;
        while (x < side && dark[y * side + x]) {
          x++;
        }
        if (x > start) {
          canvas.drawRect(
            Rect.fromLTRB(
              start * module,
              y * module,
              x * module,
              (y + 1) * module,
            ),
            paint,
          );
        }
        x++;
      }
    }
  }

  @override
  bool shouldRepaint(QrPainter old) => old.dark != dark;
}
