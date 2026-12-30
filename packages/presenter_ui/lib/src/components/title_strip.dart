import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/theme.dart';
import 'pressable.dart';

/// I nomi delle sezioni in alto, tutti in fila: quello che si guarda è chiaro,
/// gli altri si intravedono.
///
/// Sul PC e sui tablet i nomi stanno fermi e cambia solo il colore. Sui telefoni,
/// con [slides], la fila scorre e quello scelto va a sinistra: dopo l'ultimo
/// ricomincia dal primo, così gli altri restano sempre a portata di dito.
class TitleStrip<T> extends StatelessWidget {
  const TitleStrip({
    super.key,
    required this.titles,
    required this.value,
    required this.onChanged,
    this.second = false,
    this.slides = false,
  });

  final Map<T, String> titles;
  final T value;
  final ValueChanged<T> onChanged;

  /// La seconda fila, più piccola, dentro a una sezione.
  final bool second;
  final bool slides;

  /// Quanto è alta la fila. Non cresce con le scritte di Windows: i nomi sono già
  /// grandi.
  static double heightOf(BuildContext context, {bool second = false}) =>
      _measure(context, second).height;

  /// Sul telefono un poco più piccoli: deve vedersi che ce ne sono altri.
  static const _phone = (size: 42.0, height: 52.0, gap: 22.0, spacing: -1.1);

  static ({double size, double height, double gap, double spacing}) _measure(
    BuildContext context,
    bool second,
  ) => context.shape(
    second
        ? (size: 24, height: 44, gap: 24, spacing: -0.4)
        : (size: 46, height: 56, gap: 30, spacing: -1.2),
    second
        ? (size: 19, height: 32, gap: 20, spacing: -0.2)
        : (size: 34, height: 44, gap: 22, spacing: -0.9),
  );

  @override
  Widget build(BuildContext context) {
    final m = slides && !second ? _phone : _measure(context, second);
    final style = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: m.size,
        height: m.height / m.size,
        letterSpacing: m.spacing,
        fontWeight: FontWeight.w500,
        leadingDistribution: TextLeadingDistribution.even,
      ),
    );
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: m.gap,
      children: [
        for (final MapEntry(key: title, value: name) in titles.entries)
          _Title(
            name,
            style: style,
            selected: title == value,
            onTap: () => onChanged(title),
          ),
        if (slides)
          for (final MapEntry(key: title, value: name) in titles.entries)
            ExcludeSemantics(
              child: _Title(
                name,
                style: style,
                selected: false,
                onTap: () => onChanged(title),
              ),
            ),
      ],
    );
    if (!slides) {
      // In una finestra stretta si rimpiccioliscono tutti insieme.
      return SizedBox(
        height: m.height,
        child: FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: row,
        ),
      );
    }
    return SizedBox(
      height: m.height,
      child: _Sliding(before: _before(context, style, m.gap), child: row),
    );
  }

  /// Quanto posto occupano i nomi prima di quello scelto.
  double _before(BuildContext context, TextStyle style, double gap) {
    var width = 0.0;
    for (final MapEntry(key: title, value: name) in titles.entries) {
      if (title == value) break;
      final painter = TextPainter(
        text: TextSpan(text: name, style: style),
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout();
      width += painter.width + gap;
      painter.dispose();
    }
    return width;
  }
}

/// La fila dei telefoni: porta a sinistra il nome scelto, e si può trascinare per
/// arrivare a quelli che non ci stanno.
class _Sliding extends StatefulWidget {
  const _Sliding({required this.before, required this.child});

  /// Quanto posto occupano i nomi prima di quello scelto.
  final double before;
  final Widget child;

  @override
  State<_Sliding> createState() => _SlidingState();
}

class _SlidingState extends State<_Sliding> {
  late final _scroll = ScrollController(initialScrollOffset: widget.before);

  @override
  void didUpdateWidget(_Sliding old) {
    super.didUpdateWidget(old);
    if (old.before == widget.before || !_scroll.hasClients) return;
    final duration = context.motion(Motion.names);
    if (duration == Duration.zero) {
      _scroll.jumpTo(widget.before);
    } else {
      _scroll.animateTo(widget.before, duration: duration, curve: Motion.glide);
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    controller: _scroll,
    scrollDirection: Axis.horizontal,
    // Di lato i nomi escono dallo schermo, non dalla pagina.
    clipBehavior: Clip.none,
    child: widget.child,
  );
}

class _Title extends StatelessWidget {
  const _Title(
    this.name, {
    required this.style,
    required this.selected,
    required this.onTap,
  });

  final String name;
  final TextStyle style;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      onTap: onTap,
      radius: 8,
      selected: selected,
      builder: (context, state) => AnimatedDefaultTextStyle(
        duration: context.motion(Motion.names),
        curve: Motion.glide,
        style: style.copyWith(
          color: selected
              ? colors.ink
              : state.hovered
              ? colors.muted
              : colors.faint,
        ),
        child: Text(name, maxLines: 1, textScaler: TextScaler.noScaling),
      ),
    );
  }
}

/// Una riga piccola e maiuscola, sopra a un titolo o a un gruppo.
class Eyebrow extends StatelessWidget {
  const Eyebrow(this.text, {super.key, this.color});

  final String text;

  /// Di solito il colore in evidenza.
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text.toUpperCase(),
    // I lettori di schermo non la leggono lettera per lettera.
    semanticsLabel: text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyles.eyebrow.copyWith(color: color ?? context.colors.live),
  );
}
