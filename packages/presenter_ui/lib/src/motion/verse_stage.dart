import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../components/title_strip.dart';
import '../theme/metrics.dart';
import '../theme/theme.dart';
import 'motion.dart';

@immutable
class Verse {
  const Verse({required this.label, required this.lines});

  final String label;
  final List<String> lines;
}

/// "Ora" e "Dopo" della modalità Canto: quella di adesso sulla pagina, quella dopo
/// in un riquadro. Al cambio, la strofa dopo sale e si ingrandisce fino a prendere
/// il posto di quella attuale.
class VerseStage extends StatelessWidget {
  const VerseStage({
    super.key,
    required this.verses,
    required this.index,
    this.showNext = true,
    this.sideBySide = false,
    this.fontSize = 21,
    this.padding = const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
    this.endText = 'Fine del canto',
  });

  final List<Verse> verses;
  final int index;
  final bool showNext;

  /// Affiancate, per il tablet in orizzontale.
  final bool sideBySide;
  final double fontSize;

  /// Dentro al riquadro di "Dopo".
  final EdgeInsets padding;

  /// Mostrato in "Dopo" quando non c'è altro.
  final String endText;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final items = [
        ...verses,
        Verse(label: '', lines: [endText]),
      ];
      final first = math.max(0, index - 1);
      final last = math.min(items.length - 1, index + 2);
      return ClipRect(
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            for (var i = first; i <= last; i++)
              _VerseCard(
                key: ValueKey(i),
                verse: items[i],
                place: switch (i - index) {
                  < 0 => _Place.past,
                  0 => _Place.now,
                  1 => _Place.next,
                  _ => _Place.later,
                },
                rect: _rect(i - index, size),
                visible: i == index || (i == index + 1 && showNext),
                count: '${index + 1} di ${verses.length}',
                smallScale: sideBySide ? 0.64 : 0.68,
                fontSize: fontSize,
                padding: padding,
              ),
          ],
        ),
      );
    },
  );

  Rect _rect(int offset, Size size) {
    final (w, h) = (size.width, size.height);
    if (sideBySide && showNext) {
      return switch (offset) {
        < 0 => Rect.fromLTWH(-0.66 * w, 0, 0.62 * w, h),
        0 => Rect.fromLTWH(0, 0, 0.62 * w, h),
        1 => Rect.fromLTWH(0.62 * w + 16, 0, 0.38 * w - 16, h),
        _ => Rect.fromLTWH(1.1 * w, 0, 0.38 * w - 16, h),
      };
    }
    final now = showNext ? 0.57 * h : h;
    final next = math.max(0.0, 0.43 * h - 12);
    return switch (offset) {
      < 0 => Rect.fromLTWH(0, -1.05 * now, w, now),
      0 => Rect.fromLTWH(0, 0, w, now),
      1 => Rect.fromLTWH(0, showNext ? now + 12 : 1.1 * h, w, next),
      _ => Rect.fromLTWH(0, 1.1 * h, w, next),
    };
  }
}

enum _Place { past, now, next, later }

class _VerseCard extends StatelessWidget {
  const _VerseCard({
    super.key,
    required this.verse,
    required this.place,
    required this.rect,
    required this.visible,
    required this.count,
    required this.smallScale,
    required this.fontSize,
    required this.padding,
  });

  final Verse verse;
  final _Place place;
  final Rect rect;
  final bool visible;

  /// A che punto si è, accanto a "Ora".
  final String count;
  final double smallScale;
  final double fontSize;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final duration = context.motion(Motion.verse);
    final large = place == _Place.now || place == _Place.past;
    final when = switch (place) {
      _Place.now => 'Ora',
      _Place.next => 'Dopo',
      _ => '',
    };
    return AnimatedPositioned.fromRect(
      rect: rect,
      duration: duration,
      curve: Motion.verseCurve,
      child: ExcludeSemantics(
        excluding: !visible,
        child: AnimatedOpacity(
          opacity: visible ? 1 : 0,
          duration: duration,
          child: AnimatedContainer(
            duration: duration,
            // Senza rimbalzo: uno spazio non può scendere sotto lo zero.
            curve: Curves.easeOutCubic,
            padding: large ? const EdgeInsets.only(top: 4) : padding,
            decoration: BoxDecoration(
              color: colors.panel.withValues(alpha: large ? 0 : 1),
              borderRadius: BorderRadius.circular(Metrics.panelRadius),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Eyebrow(
                        [
                          when,
                          verse.label,
                        ].where((t) => t.isNotEmpty).join(', '),
                        color: large ? null : colors.muted,
                      ),
                    ),
                    if (place == _Place.now)
                      Text(
                        count,
                        style: TextStyles.small.copyWith(
                          height: 1.15,
                          color: colors.muted,
                        ),
                      ),
                  ],
                ),
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween(end: large ? 1 : 0),
                    duration: duration,
                    curve: Motion.verseCurve,
                    builder: (context, size, _) => _VerseText(
                      lines: verse.lines,
                      fontSize:
                          fontSize * (smallScale + (1 - smallScale) * size),
                      color: Color.lerp(
                        colors.muted,
                        colors.ink,
                        size.clamp(0.0, 1.0),
                      )!,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _VerseText extends StatelessWidget {
  const _VerseText({
    required this.lines,
    required this.fontSize,
    required this.color,
  });

  final List<String> lines;
  final double fontSize;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final style = TextStyles.strong.copyWith(
      fontSize: fontSize,
      height: 1.36,
      color: color,
    );
    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [for (final line in lines) HangingLine(line, style: style)],
      ),
    );
  }
}

/// Un verso. Se va a capo, la parte che continua rientra e le righe hanno
/// lunghezza simile, così si capisce dove comincia il verso dopo.
class HangingLine extends StatelessWidget {
  const HangingLine(this.text, {super.key, required this.style});

  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    final indent = scaler.scale(this.style.fontSize!) * 0.9;
    // Si misura con lo stesso carattere con cui Text lo scrive.
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    return LayoutBuilder(
      builder: (context, constraints) {
        final rows = _balance(constraints.maxWidth, indent, scaler, style);
        return Semantics(
          label: text,
          excludeSemantics: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (final (i, row) in rows.indexed)
                Padding(
                  padding: EdgeInsets.only(left: i == 0 ? 0 : indent),
                  child: Text(row, style: style),
                ),
            ],
          ),
        );
      },
    );
  }

  List<String> _balance(
    double width,
    double indent,
    TextScaler scaler,
    TextStyle style,
  ) {
    final words = text.split(' ');
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    );
    double measure(String s) {
      painter
        ..text = TextSpan(text: s, style: style)
        ..layout();
      return painter.width;
    }

    List<String> wrap(double limit) {
      final rows = <String>[];
      var row = '';
      for (final word in words) {
        final longer = row.isEmpty ? word : '$row $word';
        final available = limit - (rows.isEmpty ? 0 : indent);
        if (row.isNotEmpty && measure(longer) > available) {
          rows.add(row);
          row = word;
        } else {
          row = longer;
        }
      }
      return rows..add(row);
    }

    var best = wrap(width);
    if (best.length > 1) {
      // Il limite più stretto che non aggiunge righe dà righe simili.
      var low = width / 2;
      var high = width;
      while (high - low > 4) {
        final middle = (low + high) / 2;
        final rows = wrap(middle);
        if (rows.length == best.length) {
          high = middle;
          best = rows;
        } else {
          low = middle;
        }
      }
    }
    painter.dispose();
    return best;
  }
}
