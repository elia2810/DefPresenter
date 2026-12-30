import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../theme/theme.dart';
import 'slide_content.dart';
import 'slide_theme.dart';

/// Quanto è grande una scritta della slide sulla tela 1920×1080.
///
/// È l'unico posto in cui si decide: proiettore, anteprime e avviso durante la
/// scrittura danno sempre lo stesso risultato.
@immutable
class SlideLayout {
  const SlideLayout._(this.fontSize, this._most);

  /// Le parole di [content] con il tema [theme].
  factory SlideLayout.of(
    SlideContent content, [
    SlideTheme theme = SlideTheme.classic,
  ]) {
    final words = theme.words;
    return SlideLayout.text(
      content.text,
      words,
      innerOf(words, boxOf(words, content, theme)).size,
    );
  }

  /// Una scritta in un riquadro di [area]. Solo le parole vanno a capo: le altre
  /// stanno su una riga.
  factory SlideLayout.text(String text, SlideElement element, Size area) {
    final shown = element.shown(text);
    // Solo ciò che cambia lo spazio occupato: il colore no.
    final key = (
      shown,
      element.kind,
      element.font,
      element.size,
      element.lineHeight,
      element.spacing,
      area,
    );
    final known = _cache.remove(key);
    final layout =
        known ??
        SlideLayout._(_fit(shown, element, area), _pixels(element.size));
    _cache[key] = layout;
    if (_cache.length > _cacheSize) _cache.remove(_cache.keys.first);
    return layout;
  }

  final double fontSize;

  /// La grandezza scelta nel tema.
  final double _most;

  /// Dal fondo della sala non si legge bene: meglio dividere la slide. Se il
  /// tema vuole le parole piccole, dividere non serve.
  bool get isSmall => fontSize < comfortableSize && fontSize < _most;

  static const canvas = Size(1920, 1080);
  static const comfortableSize = 64.0;
  static const _minSize = 12.0;

  static const _cacheSize = 512;
  static final _cache =
      <
        (String, ElementKind, SlideFont, double, double, int, Size),
        SlideLayout
      >{};

  static double _pixels(double percent) => canvas.width * percent / 100;

  /// Dove sta un elemento sulla tela. Se c'è un riferimento che si vede solo con
  /// la Bibbia, le parole gli lasciano il posto.
  static Rect boxOf(
    SlideElement element,
    SlideContent content,
    SlideTheme theme,
  ) {
    var box = _rect(element);
    if (element.kind != ElementKind.words || !content.isVerse) return box;
    for (final other in theme.elements) {
      if (!other.versesOnly || other.hidden) continue;
      final taken = _rect(other);
      if (!taken.overlaps(box)) continue;
      final below = taken.center.dy >= box.center.dy;
      final shorter = below
          ? Rect.fromLTRB(box.left, box.top, box.right, taken.top)
          : Rect.fromLTRB(box.left, taken.bottom, box.right, box.bottom);
      if (shorter.height > 0) box = shorter;
    }
    return box;
  }

  static Rect _rect(SlideElement e) => Rect.fromLTWH(
    canvas.width * e.x / 100,
    canvas.height * e.y / 100,
    canvas.width * e.w / 100,
    canvas.height * e.h / 100,
  );

  /// Lo spazio per la scritta. Con il riquadro dietro resta un margine.
  static Rect innerOf(SlideElement element, Rect box) {
    if (element.box == 0) return box;
    final x = math.min(boxPadding.left, box.width / 4);
    final y = math.min(boxPadding.top, box.height / 4);
    return Rect.fromLTRB(
      box.left + x,
      box.top + y,
      box.right - x,
      box.bottom - y,
    );
  }

  static const boxPadding = EdgeInsets.symmetric(horizontal: 38, vertical: 22);

  static TextStyle textStyle(double fontSize, SlideElement element) {
    // Le scritte piccole sono un poco più leggere delle parole.
    final light = switch (element.kind) {
      ElementKind.title ||
      ElementKind.author ||
      ElementKind.label ||
      ElementKind.date => true,
      _ => false,
    };
    return (light ? TextStyles.medium : TextStyles.strong).copyWith(
      fontFamily: element.font.family,
      fontWeight: light ? null : element.font.weight,
      fontSize: fontSize,
      height: element.lineHeight,
      letterSpacing: element.spacing == 0
          ? null
          : fontSize * element.spacing / 100,
      color: element.ink,
    );
  }

  static double _fit(String text, SlideElement element, Size area) {
    final most = _pixels(element.size);

    bool fits(double size, {required bool wrap}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: textStyle(size, element)),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout(maxWidth: wrap ? area.width : double.infinity);
      // `minIntrinsicWidth` è la parola più larga: non va mai spezzata.
      final widest = wrap ? painter.minIntrinsicWidth : painter.width;
      // Le misure salvate sono arrotondate: mezzo pixel non conta.
      final result =
          widest <= area.width + 0.5 && painter.height <= area.height + 0.5;
      painter.dispose();
      return result;
    }

    double largest({required bool wrap}) {
      if (fits(most, wrap: wrap)) return most;
      var low = math.min(_minSize, most);
      var high = most;
      while (high - low > 1) {
        final middle = ((low + high) / 2).floorToDouble();
        if (fits(middle, wrap: wrap)) {
          low = middle;
        } else {
          high = middle;
        }
      }
      return low;
    }

    // Prima si prova a tenere gli a capo di chi ha scritto il testo. Se così
    // diventa piccolo, per esempio con un versetto lungo, le righe si spezzano.
    final kept = largest(wrap: false);
    if (element.kind != ElementKind.words ||
        kept >= math.min(comfortableSize, most)) {
      return kept;
    }
    return math.max(kept, largest(wrap: true));
  }
}
