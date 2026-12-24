import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Dove stanno i pannelli, secondo la finestra e la barra "In proiezione".
///
/// Sotto i 900 pixel i pannelli riempiono la finestra uno alla volta e i
/// pulsanti laterali scendono in basso, ai lati della barra.
@immutable
class DesktopLayout {
  const DesktopLayout(this.size, {required this.live});

  final Size size;
  final bool live;

  bool get narrow => size.width < 900;

  double get _side => narrow ? 14 : 92;
  double get _top => narrow ? 14 : 28;
  double get _bottom => size.height - (narrow ? 92 : (live ? 120 : 28));

  /// Un pannello a tutta finestra.
  Rect get full => _rect(_side, _top, size.width - _side, _bottom);

  /// L'elenco: al centro, oppure di lato quando qualcosa è aperto.
  Rect list({required bool open}) {
    if (narrow) return full;
    if (open) return _rect(92, _top, 92 + 320, _bottom);
    final left = math.max(92.0, size.width / 2 - 280);
    final bottom = live ? _bottom : size.height - 56;
    return _rect(left, 56, size.width - left, bottom);
  }

  /// Il pannello grande accanto all'elenco.
  Rect get detail => narrow ? full : _rect(428, _top, size.width - 92, _bottom);

  /// La scrittura di un canto, con le slide di fianco.
  Rect get editor => narrow
      ? full
      : _rect(92, _top, size.width - 92 - _previewWidth - 14, _bottom);

  Rect get preview => narrow
      ? full
      : _rect(size.width - 92 - _previewWidth, _top, size.width - 92, _bottom);

  static const _previewWidth = 350.0;

  /// Un avviso, sopra la barra "In proiezione" se c'è.
  double get toastBottom => narrow ? 92 : (live ? 128 : 24);

  /// I capitoli e i versetti di un libro aperto dalla tavola: affiancati, o uno
  /// sopra l'altro se non c'è spazio.
  Rect get chapters => narrow
      ? _rect(14, 14, size.width - 14, 14 + size.height * 0.4)
      : _rect(92, _top, 92 + 320, _bottom);

  Rect get verses => narrow
      ? _rect(14, 26 + size.height * 0.4, size.width - 14, _bottom)
      : detail;

  Rect get settings {
    if (narrow) return full;
    final width = math.min(900.0, size.width - 184);
    final height = math.min(640.0, _bottom - _top);
    return Rect.fromCenter(
      center: Offset(size.width / 2, (_top + _bottom) / 2),
      width: width,
      height: math.max(0, height),
    );
  }

  Rect get projectionBar => narrow
      ? _rect(88, size.height - 80, size.width - 88, size.height - 12)
      : _rect(92, size.height - 104, size.width - 92, size.height - 20);

  static Rect _rect(double left, double top, double right, double bottom) =>
      Rect.fromLTRB(left, top, math.max(left, right), math.max(top, bottom));
}
