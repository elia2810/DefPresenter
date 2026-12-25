import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Dove stanno i pannelli, secondo la finestra.
///
/// La barra in basso c'è sempre: se comparisse solo mentre si proietta, tutto si
/// sposterebbe sotto al mouse.
///
/// Sotto i 900 pixel i pannelli riempiono la finestra uno alla volta e i
/// pulsanti laterali scendono in basso, ai lati della barra.
@immutable
class DesktopLayout {
  const DesktopLayout(this.size);

  final Size size;

  bool get narrow => size.width < 900;

  double get _side => narrow ? 14 : 92;
  double get _top => narrow ? 14 : 28;
  double get _bottom => size.height - (narrow ? 92 : 114);

  /// Un pannello a tutta finestra.
  Rect get full => _rect(_side, _top, size.width - _side, _bottom);

  /// L'elenco: al centro, oppure di lato quando qualcosa è aperto.
  Rect list({required bool open}) {
    if (narrow) return full;
    if (open) return _rect(92, _top, 92 + 320, _bottom);
    final left = math.max(92.0, size.width / 2 - 280);
    return _rect(left, 56, size.width - left, _bottom);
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

  /// Un avviso, sopra la barra.
  double get toastBottom => narrow ? 92 : 122;

  double get _textWidth => (size.width * 0.26).clamp(290, 370);

  /// La tavola della Bibbia, che usa tutto il posto a sinistra: lì non ci sono
  /// pulsanti laterali.
  Rect get table => narrow
      ? _rect(14, 14, size.width - 14, 14 + (_bottom - 14) * 0.73)
      : _rect(28, 20, size.width - 92 - _textWidth - 14, _bottom);

  /// Il testo del capitolo, a destra della tavola o sotto se non c'è spazio.
  Rect get text => narrow
      ? _rect(14, table.bottom + 12, size.width - 14, _bottom)
      : _rect(size.width - 92 - _textWidth, 20, size.width - 92, _bottom);

  Rect get settings {
    if (narrow) return full;
    final width = math.min(1160.0, size.width - 184);
    final height = math.min(760.0, _bottom - _top);
    return Rect.fromCenter(
      center: Offset(size.width / 2, (_top + _bottom) / 2),
      width: width,
      height: math.max(0, height),
    );
  }

  Rect get projectionBar => narrow
      ? _rect(88, size.height - 80, size.width - 88, size.height - 12)
      : _rect(28, size.height - 100, size.width - 28, size.height - 16);

  static Rect _rect(double left, double top, double right, double bottom) =>
      Rect.fromLTRB(left, top, math.max(left, right), math.max(top, bottom));
}
