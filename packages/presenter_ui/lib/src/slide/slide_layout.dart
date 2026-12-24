import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';

import '../theme/theme.dart';

/// Quanto è grande il testo di una slide sulla tela 1920×1080.
///
/// È l'unico posto in cui si decide: proiettore, anteprime e avviso durante la
/// scrittura danno sempre lo stesso risultato.
@immutable
class SlideLayout {
  const SlideLayout._(this.fontSize);

  factory SlideLayout.of(String text, {String? reference}) {
    final key = (text, reference != null);
    final known = _cache.remove(key);
    final layout = known ?? SlideLayout._(_fit(text, reference != null));
    _cache[key] = layout;
    if (_cache.length > _cacheSize) _cache.remove(_cache.keys.first);
    return layout;
  }

  final double fontSize;

  /// Dal fondo della sala non si legge bene: meglio dividere la slide.
  bool get isSmall => fontSize < comfortableSize;

  static const canvas = Size(1920, 1080);
  static const margin = EdgeInsets.symmetric(horizontal: 96, vertical: 72);
  static const referenceHeight = 88.0;
  static const maxSize = 120.0;
  static const comfortableSize = 64.0;
  static const _minSize = 16.0;
  static const _lineHeight = 1.35;

  static const _cacheSize = 256;
  static final _cache = <(String, bool), SlideLayout>{};

  static TextStyle style(double fontSize) => TextStyles.strong.copyWith(
    fontSize: fontSize,
    height: _lineHeight,
    color: const Color(0xFFFFFFFF),
  );

  static double _fit(String text, bool hasReference) {
    final width = canvas.width - margin.horizontal;
    final height =
        canvas.height - margin.vertical - (hasReference ? referenceHeight : 0);

    bool fits(double size, {required bool wrap}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style(size)),
        textAlign: TextAlign.center,
        textDirection: TextDirection.ltr,
        textScaler: TextScaler.noScaling,
      )..layout(maxWidth: wrap ? width : double.infinity);
      // `minIntrinsicWidth` è la parola più larga: non va mai spezzata.
      final widest = wrap ? painter.minIntrinsicWidth : painter.width;
      final result = widest <= width && painter.height <= height;
      painter.dispose();
      return result;
    }

    double largest({required bool wrap}) {
      var low = _minSize;
      var high = maxSize;
      if (fits(high, wrap: wrap)) return high;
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
    if (kept >= comfortableSize) return kept;
    return math.max(kept, largest(wrap: true));
  }
}
