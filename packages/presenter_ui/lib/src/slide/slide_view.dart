import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import 'backdrop.dart';
import 'backdrop_view.dart';
import 'element_view.dart';
import 'slide_content.dart';
import 'slide_layout.dart';
import 'slide_theme.dart';

/// Una slide, uguale ovunque: proiettore, anteprime e barra in basso.
///
/// Disegna gli elementi su una tela fissa 1920×1080 e la adatta allo spazio,
/// quindi gli a capo non cambiano mai. Non usa colori né scala del tema dell'app.
class SlideView extends StatelessWidget {
  const SlideView(
    this.content, {
    super.key,
    this.black = false,
    this.theme = SlideTheme.classic,
    this.idle,
    this.still = true,
    this.transparent = false,
  });

  /// Senza testo si vede [idle].
  final SlideContent content;
  final bool black;
  final SlideTheme theme;

  /// Cosa mostrare senza testo. `null` per il nero.
  final IdleScreen? idle;

  /// Sfondi e orologi fermi, per le anteprime.
  final bool still;

  /// Uno sfondo trasparente lascia vedere ciò che c'è dietro, invece del nero.
  final bool transparent;

  @override
  Widget build(BuildContext context) {
    final backdrop = backdropOf(
      content,
      black: black,
      theme: theme,
      idle: idle,
    );
    return Stack(
      fit: StackFit.expand,
      children: [
        BackdropView(
          backdrop == Backdrop.none && !transparent ? Backdrop.black : backdrop,
          still: still,
        ),
        if (!black && content.text.isNotEmpty)
          SlideElements(content, theme: theme, still: still),
      ],
    );
  }
}

/// Lo sfondo giusto per ciò che si mostra.
Backdrop backdropOf(
  SlideContent content, {
  required bool black,
  required SlideTheme theme,
  required IdleScreen? idle,
}) {
  if (black) return Backdrop.black;
  if (content.text.isNotEmpty) return theme.backdrop;
  return idle?.backdrop ?? Backdrop.black;
}

/// Gli elementi di una slide, senza sfondo.
class SlideElements extends StatelessWidget {
  const SlideElements(
    this.content, {
    super.key,
    this.theme = SlideTheme.classic,
    this.still = true,
    this.change = Duration.zero,
  });

  final SlideContent content;
  final SlideTheme theme;
  final bool still;

  /// Quanto ci mette un elemento a cambiare da una slide all'altra. Quelli che
  /// restano uguali, come un logo, non si muovono.
  final Duration change;

  @override
  Widget build(BuildContext context) => FittedBox(
    child: SizedBox.fromSize(
      size: SlideLayout.canvas,
      child: Stack(
        clipBehavior: Clip.hardEdge,
        children: [
          for (final element in theme.elements)
            if (!element.hidden)
              Positioned.fromRect(
                key: ValueKey(element.id),
                rect: SlideLayout.boxOf(element, content, theme),
                child: _element(element),
              ),
        ],
      ),
    ),
  );

  Widget _element(SlideElement element) {
    final shown = content.shownIn(element);
    final child = shown == null
        ? const SizedBox.expand(key: ValueKey('niente'))
        : ElementView(
            element,
            // Due slide uguali di seguito non lampeggiano.
            key: ValueKey(shown),
            content: content,
            still: still,
          );
    if (change == Duration.zero) return child;
    return AnimatedSwitcher(
      duration: change,
      layoutBuilder: _together,
      child: child,
    );
  }
}

Widget _together(Widget? current, List<Widget> previous) =>
    Stack(fit: StackFit.expand, children: [...previous, ?current]);

/// Lo schermo intero: il proiettore, e i telefoni che lo rispecchiano.
///
/// Sfondo ed elementi sfumano ognuno per conto suo: con lo stesso tema cambiano
/// solo le parole, e un video non riparte a ogni slide.
class SlideStage extends StatelessWidget {
  const SlideStage(
    this.content, {
    super.key,
    required this.black,
    required this.theme,
    required this.idle,
  });

  /// Senza testo quando non si presenta nulla.
  final SlideContent content;
  final bool black;
  final SlideTheme theme;
  final IdleScreen idle;

  @override
  Widget build(BuildContext context) {
    final still = MediaQuery.disableAnimationsOf(context);
    final backdrop = backdropOf(
      content,
      black: black,
      theme: theme,
      idle: idle,
    );
    final slide = still ? Duration.zero : Motion.slide;
    Widget fade(Duration duration, Widget child) => AnimatedSwitcher(
      duration: still ? Duration.zero : duration,
      layoutBuilder: _together,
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
            slide,
            black || content.text.isEmpty
                ? const SizedBox.expand(key: ValueKey('niente'))
                : SlideElements(
                    // Con lo stesso tema cambia un elemento alla volta.
                    key: ValueKey(theme),
                    content,
                    theme: theme,
                    still: false,
                    change: slide,
                  ),
          ),
        ],
      ),
    );
  }
}
