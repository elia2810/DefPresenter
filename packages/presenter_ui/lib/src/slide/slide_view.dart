import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import 'backdrop_view.dart';
import 'slide_layout.dart';
import 'slide_style.dart';

/// Una slide, uguale ovunque: proiettore, anteprime e barra in basso.
///
/// Disegna il testo su una tela fissa 1920×1080 e la adatta allo spazio, quindi
/// gli a capo non cambiano mai. Non usa colori né scala del tema.
class SlideView extends StatelessWidget {
  const SlideView({
    super.key,
    required this.text,
    this.reference,
    this.black = false,
    this.style = SlideStyle.classic,
    this.idle,
    this.still = true,
  });

  final String text;

  /// Per i versetti, per esempio "Giovanni 3:16". Compare in piccolo.
  final String? reference;
  final bool black;
  final SlideStyle style;

  /// Cosa mostrare senza testo. `null` per il nero.
  final IdleScreen? idle;

  /// Sfondi fermi, per le anteprime.
  final bool still;

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      BackdropView(
        backdropOf(text: text, black: black, style: style, idle: idle),
        still: still,
      ),
      if (!black && text.isNotEmpty)
        SlideWords(text: text, reference: reference, style: style),
    ],
  );
}

/// Lo sfondo giusto per ciò che si mostra.
Backdrop backdropOf({
  required String text,
  required bool black,
  required SlideStyle style,
  required IdleScreen? idle,
}) {
  if (black) return Backdrop.black;
  if (text.isNotEmpty) return style.backdrop;
  return idle?.backdrop ?? Backdrop.black;
}

/// Solo il testo di una slide, senza sfondo.
class SlideWords extends StatelessWidget {
  const SlideWords({
    super.key,
    required this.text,
    this.reference,
    this.style = SlideStyle.classic,
  });

  final String text;
  final String? reference;
  final SlideStyle style;

  @override
  Widget build(BuildContext context) {
    final layout = SlideLayout.of(text, reference: reference, style: style);
    final horizontal = style.left ? -1.0 : 0.0;
    final shadows = [
      if (style.shadow)
        const Shadow(
          color: Color(0xA6000000),
          offset: Offset(0, 5),
          blurRadius: 22,
        ),
    ];
    return FittedBox(
      child: SizedBox.fromSize(
        size: SlideLayout.canvas,
        child: Padding(
          padding: SlideLayout.margin,
          child: Column(
            children: [
              Expanded(
                child: Align(
                  alignment: Alignment(horizontal, style.bottom ? 1 : 0),
                  child: Text(
                    style.shown(text),
                    textAlign: style.left ? TextAlign.left : TextAlign.center,
                    textScaler: TextScaler.noScaling,
                    style: SlideLayout.textStyle(
                      layout.fontSize,
                      style,
                    ).copyWith(shadows: shadows),
                  ),
                ),
              ),
              if (reference != null)
                SizedBox(
                  height: SlideLayout.referenceHeight,
                  child: Align(
                    alignment: Alignment(horizontal, 1),
                    child: Text(
                      reference!,
                      maxLines: 1,
                      textScaler: TextScaler.noScaling,
                      style: SlideLayout.referenceStyle(style)
                          .copyWith(shadows: shadows),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Lo schermo intero: il proiettore, e i telefoni che lo rispecchiano.
///
/// Sfondo e testo sfumano ognuno per conto suo: con lo stesso sfondo cambia solo
/// il testo, e un video non riparte a ogni slide.
class SlideStage extends StatelessWidget {
  const SlideStage({
    super.key,
    required this.text,
    this.reference,
    required this.black,
    required this.style,
    required this.idle,
  });

  /// Vuoto quando non si presenta nulla.
  final String text;
  final String? reference;
  final bool black;
  final SlideStyle style;
  final IdleScreen idle;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final backdrop = backdropOf(
      text: text,
      black: black,
      style: style,
      idle: idle,
    );
    final words = !black && text.isNotEmpty;
    Widget fade(Duration duration, Widget child) => AnimatedSwitcher(
      duration: still ? Duration.zero : duration,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: child,
    );
    return ColoredBox(
      color: const Color(0xFF000000),
      child: Stack(
        fit: StackFit.expand,
        children: [
          fade(
            Motion.backdrop,
            BackdropView(key: ValueKey(backdrop), backdrop, still: still),
          ),
          fade(
            Motion.slide,
            words
                ? SlideWords(
                    // Due slide uguali di seguito non lampeggiano.
                    key: ValueKey((text, reference, style)),
                    text: text,
                    reference: reference,
                    style: style,
                  )
                : const SizedBox.expand(key: ValueKey('niente')),
          ),
        ],
      ),
    );
  }
}
