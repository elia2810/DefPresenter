import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// La fotocamera che legge i QR. I test mettono altro al suo posto.
final cameraProvider = Provider<Widget Function(ValueChanged<String> onText)>(
  (ref) => _Camera.new,
);

/// Un disegno di cosa inquadrare: toccandolo si accende la fotocamera.
class QrBox extends ConsumerStatefulWidget {
  const QrBox({
    super.key,
    required this.scanning,
    required this.onStart,
    required this.onLink,
  });

  final bool scanning;
  final VoidCallback onStart;
  final ValueChanged<PairingLink> onLink;

  @override
  ConsumerState<QrBox> createState() => _QrBoxState();
}

class _QrBoxState extends ConsumerState<QrBox>
    with SingleTickerProviderStateMixin {
  late final _line = AnimationController(vsync: this, duration: Motion.scan);
  bool _foreign = false;

  /// Il QR giusto è già stato letto: la fotocamera lo manda di continuo.
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.motion.reduced) {
      _line.stop();
    } else if (!_line.isAnimating) {
      _line.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(QrBox old) {
    super.didUpdateWidget(old);
    if (!widget.scanning) _foreign = _done = false;
  }

  @override
  void dispose() {
    _line.dispose();
    super.dispose();
  }

  void _read(String text) {
    if (!widget.scanning || _done) return;
    final link = PairingLink.parse(text);
    if (link != null) {
      _done = true;
      widget.onLink(link);
    } else if (!_foreign) {
      setState(() => _foreign = true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final scanning = widget.scanning;
    final box = ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: SizedBox(
        height: 230,
        child: ColoredBox(
          color: colors.near,
          child: Stack(
            fit: StackFit.expand,
            children: [
              if (scanning) ref.watch(cameraProvider)(_read),
              FittedBox(
                fit: BoxFit.cover,
                child: CustomPaint(
                  size: const Size(340, 230),
                  painter: _QrPainter(colors, _line, drawing: !scanning),
                ),
              ),
              Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: scanning
                          ? colors.panel.withValues(alpha: 0.8)
                          : null,
                      borderRadius: BorderRadius.circular(Metrics.smallRadius),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                      child: Text(
                        _foreign
                            ? 'Questo QR non è di DefPresenter'
                            : 'Inquadra il QR sul PC',
                        style: TextStyles.small.copyWith(
                          fontWeight: FontWeight.w500,
                          color: colors.ink,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
    if (scanning) return box;
    return Pressable(
      onTap: widget.onStart,
      radius: 20,
      semanticLabel: 'Inquadra il QR mostrato dal PC',
      builder: (context, state) => box,
    );
  }
}

class _Camera extends StatelessWidget {
  const _Camera(this.onText);

  final ValueChanged<String> onText;

  @override
  Widget build(BuildContext context) => MobileScanner(
    onDetect: (capture) {
      for (final code in capture.barcodes) {
        if (code.rawValue case final text?) onText(text);
      }
    },
    errorBuilder: (context, error) => Center(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 0, 24, 24),
        child: Text(
          error.errorCode == MobileScannerErrorCode.permissionDenied
              ? 'Manca il permesso per la fotocamera. Si dà nelle impostazioni '
                    'di Android, oppure scrivi l’indirizzo a mano.'
              : 'La fotocamera non parte. Scrivi l’indirizzo a mano.',
          textAlign: TextAlign.center,
          style: TextStyles.small.copyWith(color: context.colors.ink),
        ),
      ),
    ),
  );
}

/// Il monitor con il suo QR, preso dal mockup su una tela 340×230. Con la
/// fotocamera accesa restano solo gli angoli e la riga che scorre.
class _QrPainter extends CustomPainter {
  _QrPainter(this.colors, this.line, {required this.drawing})
    : super(repaint: line);

  final PresenterColors colors;
  final Animation<double> line;
  final bool drawing;

  @override
  void paint(Canvas canvas, Size size) {
    if (drawing) _monitor(canvas);
    final corners = Path()
      ..addPath(_corner(98, 54, 1, 1), Offset.zero)
      ..addPath(_corner(242, 54, -1, 1), Offset.zero)
      ..addPath(_corner(242, 146, -1, -1), Offset.zero)
      ..addPath(_corner(98, 146, 1, -1), Offset.zero);
    canvas
      ..drawPath(
        corners,
        Paint()
          ..color = colors.accent
          ..style = PaintingStyle.stroke
          ..strokeWidth = 5
          ..strokeCap = StrokeCap.round,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            106,
            38 + 122 * Curves.easeInOut.transform(line.value),
            128,
            3,
          ),
          const Radius.circular(2),
        ),
        Paint()..color = colors.accent,
      );
  }

  /// Un angolo arrotondato, da [x] e [y] verso l'esterno.
  static Path _corner(double x, double y, double right, double down) => Path()
    ..moveTo(x, y)
    ..relativeLineTo(0, -14 * down)
    ..relativeArcToPoint(
      Offset(14 * right, -14 * down),
      radius: const Radius.circular(14),
      clockwise: right * down > 0,
    )
    ..relativeLineTo(14 * right, 0);

  void _monitor(Canvas canvas) {
    final screen = Paint()..color = colors.cardHover;
    canvas
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(38, 6, 264, 190),
          const Radius.circular(12),
        ),
        screen,
      )
      ..drawPath(
        Path()..addPolygon(const [
          Offset(140, 196),
          Offset(200, 196),
          Offset(210, 230),
          Offset(130, 230),
        ], true),
        screen,
      )
      ..drawRRect(
        RRect.fromRectAndRadius(
          const Rect.fromLTWH(118, 48, 104, 104),
          const Radius.circular(10),
        ),
        Paint()..color = const Color(0xFFFFFFFF),
      );
    // Solo i tre riquadri e qualche quadretto: è un disegno, non un QR.
    final ink = Paint()..color = const Color(0xFF16252B);
    void square(double x, double y, double side) => canvas.drawRect(
      Rect.fromLTWH(128 + x * 4, 58 + y * 4, side * 4, side * 4),
      ink,
    );
    for (final (x, y) in const [(0.0, 0.0), (14.0, 0.0), (0.0, 14.0)]) {
      canvas.drawRect(
        Rect.fromLTWH(128 + x * 4 + 2, 58 + y * 4 + 2, 24, 24),
        Paint()
          ..color = ink.color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 4,
      );
      square(x + 2, y + 2, 3);
    }
    for (var i = 0; i < 21 * 21; i++) {
      final (x, y) = (i % 21, i ~/ 21);
      final corner = (x < 8 && y < 8) || (x > 12 && y < 8) || (x < 8 && y > 12);
      if (!corner && (x * 7 + y * 5 + x * y) % 11 < 5) {
        square(x.toDouble(), y.toDouble(), 1);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) =>
      old.colors != colors || old.drawing != drawing;
}
