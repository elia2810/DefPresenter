import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/link.dart';
import '../state/navigation.dart';
import '../widgets/center_panel.dart';

/// Il secondo passo: cosa fare con questo telefono.
class ModePage extends ConsumerWidget {
  const ModePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(linkProvider.select((l) => l.pc?.label ?? 'PC'));
    final mode = ref.read(modeProvider.notifier);
    List<Widget> cards({required bool beside}) => [
      _ModeCard(
        title: 'Canto',
        text: 'Leggi le parole mentre canti, con la strofa dopo già pronta.',
        drawing: _Drawing.sing,
        beside: beside,
        onTap: mode.sing,
      ),
      _ModeCard(
        title: 'Comando',
        text:
            'Scegli canti e versetti e cambi le slide da qui. Serve il codice.',
        drawing: _Drawing.drive,
        beside: beside,
        onTap: mode.drive,
      ),
      _ModeCard(
        title: 'Specchio',
        text: 'Mostra a tutto schermo quello che c’è sul proiettore.',
        drawing: _Drawing.mirror,
        beside: beside,
        onTap: mode.mirror,
      ),
    ];
    return CenterPanel(
      title: 'Cosa devi fare?',
      text: 'Collegato a $name. Puoi cambiare quando vuoi.',
      maxWidth: 860,
      spacing: 18,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 620
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 12,
                  children: cards(beside: true),
                )
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      for (final card in cards(beside: false))
                        Expanded(child: card),
                    ],
                  ),
                ),
        ),
      ],
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.text,
    required this.drawing,
    required this.beside,
    required this.onTap,
  });

  final String title;
  final String text;
  final _Drawing drawing;

  /// Il disegno a sinistra del testo: sul telefono così ci stanno tutte.
  final bool beside;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final picture = AspectRatio(
      aspectRatio: 300 / 120,
      child: CustomPaint(painter: _ModePainter(drawing, colors)),
    );
    final words = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(title, style: TextStyles.heading),
        Text(text, style: TextStyles.body.copyWith(color: colors.muted)),
      ],
    );
    return Pressable(
      onTap: onTap,
      radius: Metrics.blockRadius,
      builder: (context, state) => AnimatedScale(
        duration: context.motion.fixed(Motion.color),
        scale: state.pressed ? 0.98 : 1,
        child: Surface(
          color: colors.card,
          radius: Metrics.blockRadius,
          padding: const EdgeInsets.all(18),
          child: beside
              ? Row(
                  spacing: 16,
                  children: [
                    SizedBox(width: 112, child: picture),
                    Expanded(child: words),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 16,
                  children: [picture, words],
                ),
        ),
      ),
    );
  }
}

enum _Drawing { sing, drive, mirror }

/// I disegni del mockup, su una tela 300×120.
class _ModePainter extends CustomPainter {
  const _ModePainter(this.drawing, this.colors);

  final _Drawing drawing;
  final PresenterColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(size.width / 300);
    void box(double x, double y, double w, double h, Color color) =>
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y, w, h),
            const Radius.circular(14),
          ),
          Paint()..color = color,
        );
    void lines(Color color, double width, List<(double, double)> rows) {
      for (final (y, length) in rows) {
        canvas.drawLine(
          Offset(18, y),
          Offset(18 + length, y),
          Paint()
            ..color = color
            ..strokeWidth = width
            ..strokeCap = StrokeCap.round,
        );
      }
    }

    void arrow(double x, double y, double side, Color color) => canvas.drawPath(
      Path()
        ..moveTo(x, y)
        ..relativeLineTo(11 * side, 11)
        ..relativeLineTo(-11 * side, 11),
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    switch (drawing) {
      case _Drawing.sing:
        box(0, 0, 300, 66, colors.cardHover);
        lines(colors.accent, 8, [(22, 150), (38, 200), (54, 120)]);
        box(0, 74, 300, 46, colors.cardHover);
        lines(colors.muted, 6, [(90, 120), (104, 160)]);
      case _Drawing.drive:
        box(0, 0, 300, 54, colors.cardHover);
        lines(colors.muted, 6, [(20, 130), (36, 180)]);
        box(0, 62, 86, 58, colors.cardHover);
        box(94, 62, 206, 58, colors.accent);
        arrow(48, 80, -1, colors.ink);
        arrow(192, 80, 1, colors.onAccent);
      case _Drawing.mirror:
        // Uno schermo grande e lo stesso, piccolo, in mano.
        box(0, 0, 214, 120, colors.cardHover);
        lines(colors.accent, 8, [(46, 130), (66, 170), (86, 100)]);
        box(228, 34, 72, 86, colors.cardHover);
        for (final (y, length) in [(66.0, 34.0), (77.0, 44.0), (88.0, 26.0)]) {
          canvas.drawLine(
            Offset(242, y),
            Offset(242 + length, y),
            Paint()
              ..color = colors.accent
              ..strokeWidth = 5
              ..strokeCap = StrokeCap.round,
          );
        }
    }
  }

  @override
  bool shouldRepaint(_ModePainter old) =>
      old.drawing != drawing || old.colors != colors;
}
