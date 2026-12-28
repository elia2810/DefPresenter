import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'state/settings.dart';

/// Dove stanno i riquadri, secondo l'aspetto e la misura della finestra. Le
/// sezioni sono le stesse: chiedono qui il loro posto.
@immutable
sealed class DesktopLayout {
  const DesktopLayout(this.size);

  factory DesktopLayout.of(Size size, AppLook look, DeskColumns columns) =>
      switch (look) {
        AppLook.classic => ClassicLayout(size),
        AppLook.desk => DeskLayout(size, columns),
      };

  final Size size;

  /// In una finestra piccola si vede un riquadro alla volta.
  bool get narrow;

  /// L'elenco resta al suo posto anche quando non c'è niente di aperto e mentre
  /// si scrive.
  bool get fixedList;

  /// I pulsanti ai lati che portano alle altre sezioni.
  bool get sideButtons;

  /// Ciò che è in proiezione, in alto a destra. `null` se non c'è posto: allora
  /// c'è la barra in basso.
  Rect? get projection;

  /// Lo spazio sotto a [projection].
  Rect? get under;
  Rect get projectionBar;

  /// Lo stesso, con i posti che servono solo ai canti.
  DesktopLayout get forSongs => this;

  /// Le categorie dei canti. `null` se non hanno un riquadro loro: allora stanno
  /// nell'elenco.
  Rect? get categories => null;

  /// L'elenco dei canti o dei libri.
  Rect list({required bool open});

  /// Il canto o il capitolo aperto.
  Rect get detail;

  /// Un invito a importare, quando non c'è ancora niente.
  Rect get welcome;

  /// La scrittura di un canto, e le slide che ne vengono fuori.
  Rect get editor;
  Rect? get preview;

  /// La tavola della Bibbia e il testo del capitolo.
  Rect get table;
  Rect get text;
  Rect get settings;

  /// L'editor dei temi, dove ha una sezione sua.
  Rect get themes => Offset.zero & size;

  /// Quanto sta in alto un avviso, dal fondo.
  double get toastBottom;

  static Rect _rect(double left, double top, double right, double bottom) =>
      Rect.fromLTRB(left, top, math.max(left, right), math.max(top, bottom));
}

/// Pannelli sospesi sopra allo sfondo, con i pulsanti ai lati.
///
/// La proiezione sta in alto a destra se c'è posto, altrimenti in una barra in
/// basso. In ogni caso c'è sempre: se comparisse solo mentre si proietta, tutto
/// si sposterebbe sotto al mouse.
///
/// Sotto i 900 pixel i pannelli riempiono la finestra uno alla volta e i
/// pulsanti laterali scendono in basso, ai lati della barra.
class ClassicLayout extends DesktopLayout {
  const ClassicLayout(super.size);

  @override
  bool get narrow => size.width < 900;

  @override
  bool get fixedList => false;

  @override
  bool get sideButtons => true;

  /// C'è posto per la colonna a destra.
  bool get _roomy => size.width >= 1100 && size.height >= 620;

  static const _margin = 92.0;
  static const _gap = 14.0;

  double get _side => narrow ? 14 : _margin;
  double get _top => narrow
      ? 14
      : _roomy
      ? 24
      : 28;
  double get _bottom =>
      size.height -
      (narrow
          ? 92
          : _roomy
          ? 24
          : 114);

  double get _columnWidth => (size.width * 0.23).clamp(260, 340);

  /// Dove finiscono i pannelli a sinistra della colonna.
  double get _right =>
      _roomy ? size.width - _margin - _columnWidth - _gap : size.width - _side;

  /// Anteprima 16:9, due righe di testo e i pulsanti.
  double get _projectionHeight => (_columnWidth - 28) * 9 / 16 + 144;

  @override
  Rect? get projection => _roomy
      ? Rect.fromLTWH(
          size.width - _margin - _columnWidth,
          _top,
          _columnWidth,
          _projectionHeight,
        )
      : null;

  @override
  Rect? get under => switch (projection) {
    final top? => DesktopLayout._rect(
      top.left,
      top.bottom + _gap,
      top.right,
      _bottom,
    ),
    null => null,
  };

  @override
  Rect get projectionBar => narrow
      ? DesktopLayout._rect(
          88,
          size.height - 80,
          size.width - 88,
          size.height - 12,
        )
      : DesktopLayout._rect(
          28,
          size.height - 100,
          size.width - 28,
          size.height - 16,
        );

  /// Un pannello a tutta finestra, a parte la colonna.
  Rect get _full => DesktopLayout._rect(_side, _top, _right, _bottom);

  double get _listWidth =>
      _roomy ? ((_right - _margin) * 0.34).clamp(240, 340) : 320;

  @override
  Rect list({required bool open}) {
    if (narrow) return _full;
    if (open) {
      return DesktopLayout._rect(_margin, _top, _margin + _listWidth, _bottom);
    }
    if (_roomy) return _full;
    final left = math.max(_margin, size.width / 2 - 280);
    return DesktopLayout._rect(left, 56, size.width - left, _bottom);
  }

  @override
  Rect get detail => narrow
      ? _full
      : DesktopLayout._rect(
          _margin + _listWidth + (_roomy ? _gap : 16),
          _top,
          _right,
          _bottom,
        );

  @override
  Rect get welcome => list(open: false);

  static const _previewWidth = 350.0;

  @override
  Rect get editor => narrow || _roomy
      ? _full
      : DesktopLayout._rect(
          _margin,
          _top,
          size.width - _margin - _previewWidth - _gap,
          _bottom,
        );

  @override
  Rect? get preview => narrow
      ? null
      : under ??
            DesktopLayout._rect(
              size.width - _margin - _previewWidth,
              _top,
              size.width - _margin,
              _bottom,
            );

  double get _textWidth => (size.width * 0.26).clamp(290, 370);

  /// La tavola usa tutto il posto a sinistra: lì non ci sono pulsanti laterali.
  @override
  Rect get table {
    if (narrow) {
      return DesktopLayout._rect(
        14,
        14,
        size.width - 14,
        14 + (_bottom - 14) * 0.73,
      );
    }
    if (_roomy) return DesktopLayout._rect(28, _top, _right, _bottom);
    return DesktopLayout._rect(
      28,
      20,
      size.width - _margin - _textWidth - _gap,
      _bottom,
    );
  }

  @override
  Rect get text {
    if (narrow) {
      return DesktopLayout._rect(
        14,
        table.bottom + 12,
        size.width - 14,
        _bottom,
      );
    }
    return under ??
        DesktopLayout._rect(
          size.width - _margin - _textWidth,
          20,
          size.width - _margin,
          _bottom,
        );
  }

  @override
  Rect get settings {
    if (narrow || _roomy) return _full;
    final width = math.min(1160.0, size.width - 2 * _margin);
    final height = math.min(760.0, _bottom - _top);
    return Rect.fromCenter(
      center: Offset(size.width / 2, (_top + _bottom) / 2),
      width: width,
      height: math.max(0, height),
    );
  }

  @override
  double get toastBottom => narrow
      ? 92
      : _roomy
      ? 40
      : 122;
}

/// Riquadri a filo che riempiono la finestra, tra le schede in cima e la riga
/// di stato in fondo.
class DeskLayout extends DesktopLayout {
  const DeskLayout(super.size, this.columns) : _songs = false;

  const DeskLayout._songs(super.size, this.columns) : _songs = true;

  final DeskColumns columns;

  /// A sinistra dell'elenco c'è la colonna delle categorie.
  final bool _songs;

  static const _gap = Splitter.thickness;
  static const _barHeight = 68.0;

  @override
  bool get narrow => size.width < 900;

  @override
  bool get fixedList => !narrow;

  @override
  bool get sideButtons => false;

  static const _top = DeskTabs.height;
  double get _status => size.height - DeskStatus.height;
  double get _bottom => narrow ? _status - _barHeight - _gap : _status;

  /// Se la finestra è stretta le colonne lasciano posto al centro.
  double get _side => math.min(columns.side, size.width * 0.3);
  double get _list => math.min(columns.list, size.width * 0.27);

  double get _right => narrow ? size.width : size.width - _side - _gap;

  @override
  DeskLayout get forSongs => DeskLayout._songs(size, columns);

  /// In una finestra stretta toglierebbe il posto al canto.
  @override
  Rect? get categories => _songs && size.width >= 1200
      ? DesktopLayout._rect(0, _top, columns.categories, _bottom)
      : null;

  double get _listLeft => switch (categories) {
    final column? => column.right + _gap,
    null => 0,
  };
  double get _listRight => _listLeft + _list;

  Rect get _full => DesktopLayout._rect(0, _top, _right, _bottom);

  @override
  Rect? get projection => narrow
      ? null
      : Rect.fromLTWH(size.width - _side, _top, _side, _side * 9 / 16 + 74);

  @override
  Rect? get under => switch (projection) {
    final top? => DesktopLayout._rect(
      top.left,
      top.bottom + _gap,
      top.right,
      _bottom,
    ),
    null => null,
  };

  @override
  Rect get projectionBar =>
      DesktopLayout._rect(0, _bottom + _gap, size.width, _status);

  @override
  Rect list({required bool open}) => narrow
      ? _full
      : DesktopLayout._rect(_listLeft, _top, _listRight, _bottom);

  @override
  Rect get detail => narrow
      ? _full
      : DesktopLayout._rect(_listRight + _gap, _top, _right, _bottom);

  @override
  Rect get welcome => _full;

  @override
  Rect get editor => detail;

  @override
  Rect? get preview => under;

  @override
  Rect get table => narrow
      ? DesktopLayout._rect(0, _top, _right, _top + (_bottom - _top) * 0.68)
      : _full;

  @override
  Rect get text =>
      under ?? DesktopLayout._rect(0, table.bottom + _gap, _right, _bottom);

  @override
  Rect get settings => _full;

  /// Tutta la finestra: qui serve posto, e si lavora prima dell'incontro.
  @override
  Rect get themes => DesktopLayout._rect(0, _top, size.width, _status);

  /// Le fessure dopo le categorie, dopo l'elenco e prima della colonna.
  Rect? get categoriesSplitter => switch (categories) {
    final column? => Rect.fromLTWH(column.right, _top, _gap, column.height),
    null => null,
  };
  Rect get listSplitter =>
      Rect.fromLTRB(_listRight, _top, _listRight + _gap, _bottom);
  Rect get sideSplitter => Rect.fromLTRB(_right, _top, _right + _gap, _bottom);

  @override
  double get toastBottom => size.height - _bottom + 14;
}
