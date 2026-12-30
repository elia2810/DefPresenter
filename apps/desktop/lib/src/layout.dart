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
      look == AppLook.simple
      ? SimpleLayout(size)
      : DeskLayout(size, columns, flat: look == AppLook.desk);

  final Size size;

  /// La finestra è piccola.
  bool get narrow;

  /// Si vede una cosa alla volta: aprendo un canto l'elenco lascia il posto.
  bool get singlePane;

  /// L'elenco resta al suo posto anche quando non c'è niente di aperto e mentre
  /// si scrive.
  bool get fixedList;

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

  /// `null` in una finestra bassa: i numeri dei versetti servono di più.
  Rect? get text;

  /// Sotto questa altezza la tavola prende tutto.
  static const _lowBible = 400.0;
  Rect get settings;

  /// L'editor dei temi, dove ha una sezione sua.
  Rect get themes => Offset.zero & size;

  /// Quanto sta in alto un avviso, dal fondo.
  double get toastBottom;

  static Rect _rect(double left, double top, double right, double bottom) =>
      Rect.fromLTRB(left, top, math.max(left, right), math.max(top, bottom));
}

/// La Semplice: i nomi in alto, sotto una cosa sola alla volta, e a destra ciò che
/// è in proiezione.
///
/// La proiezione sta a destra se c'è posto, altrimenti in una barra in basso. In
/// ogni caso c'è sempre: se comparisse solo mentre si proietta, tutto si
/// sposterebbe sotto al mouse.
class SimpleLayout extends DesktopLayout {
  const SimpleLayout(super.size);

  @override
  bool get narrow => size.width < 900;

  @override
  bool get singlePane => true;

  @override
  bool get fixedList => false;

  /// C'è posto per la colonna a destra.
  bool get _roomy => size.width >= 1100 && size.height >= 620;

  static const _gap = 32.0;
  static const _columnWidth = 352.0;
  static const _barHeight = 80.0;

  double get _left => narrow ? 20 : 48;
  double get _end => size.width - (narrow ? 20 : 36);
  double get _right => _roomy ? _end - _columnWidth - _gap : _end;
  static const _start = 14.0;
  double get _bottom =>
      size.height - (_roomy ? 28 : _barHeight + (narrow ? 26 : 34));

  /// Una riga piccola e i nomi delle sezioni.
  static const _names = 16.0 + 56;

  /// La ricerca non ci sta accanto ai nomi: va sotto.
  bool get toolsBelow => _right - _left < 800;

  /// I nomi, con accanto o sotto ciò che serve alla sezione.
  Rect header({required bool settings}) => Rect.fromLTRB(
    _left,
    _start,
    _right,
    _start +
        _names +
        (settings
            ? 8 + 44
            : toolsBelow
            ? 12 + 48
            : 0),
  );

  Rect _under(Rect header) =>
      DesktopLayout._rect(_left, header.bottom + 20, _right, _bottom);

  /// Ciò che si è aperto prende anche il posto dei nomi.
  Rect get _whole => DesktopLayout._rect(_left, _start, _right, _bottom);
  Rect get _content => _under(header(settings: false));

  /// Anteprima 16:9, tre righe di testo e i pulsanti.
  static const _projectionHeight = (_columnWidth - 32) * 9 / 16 + 238;

  @override
  Rect? get projection => _roomy
      ? Rect.fromLTWH(
          _end - _columnWidth,
          _start,
          _columnWidth,
          _projectionHeight,
        )
      : null;

  @override
  Rect? get under => switch (projection) {
    final top? => DesktopLayout._rect(
      top.left,
      top.bottom + 14,
      top.right,
      _bottom,
    ),
    null => null,
  };

  @override
  Rect get projectionBar => Rect.fromLTRB(
    _left,
    size.height - _barHeight - 14,
    _end,
    size.height - 14,
  );

  @override
  Rect list({required bool open}) => _content;

  @override
  Rect get detail => _whole;

  @override
  Rect get welcome => _content;

  /// Accanto a chi scrive, se la finestra non è troppo piccola.
  static const _previewWidth = 330.0;

  @override
  Rect get editor => narrow || _roomy
      ? _whole
      : DesktopLayout._rect(
          _left,
          _start,
          _right - _previewWidth - 20,
          _bottom,
        );

  @override
  Rect? get preview => narrow
      ? null
      : under ??
            DesktopLayout._rect(
              _right - _previewWidth,
              _start,
              _right,
              _bottom,
            );

  double get _textWidth => (size.width * 0.3).clamp(270, 340);

  @override
  Rect get table => narrow
      ? DesktopLayout._rect(
          _left,
          _content.top,
          _right,
          _content.top +
              _content.height *
                  (_content.height < DesktopLayout._lowBible ? 1 : 0.68),
        )
      : _roomy
      ? _content
      : DesktopLayout._rect(
          _left,
          _content.top,
          _right - _textWidth - 20,
          _bottom,
        );

  @override
  Rect? get text => narrow
      ? _content.height < DesktopLayout._lowBible
            ? null
            : DesktopLayout._rect(_left, table.bottom + 12, _right, _bottom)
      : under ??
            DesktopLayout._rect(
              _right - _textWidth,
              _content.top,
              _right,
              _bottom,
            );

  @override
  Rect get settings => _under(header(settings: true));

  @override
  double get toastBottom => size.height - _bottom + 8;
}

/// La Completa: riquadri affiancati che riempiono la finestra, tra i nomi in alto
/// e la riga di stato in fondo. Con [flat] sono a filo, senza spazi intorno.
class DeskLayout extends DesktopLayout {
  const DeskLayout(super.size, this.columns, {required this.flat})
    : _songs = false;

  const DeskLayout._songs(super.size, this.columns, {required this.flat})
    : _songs = true;

  final bool flat;

  final DeskColumns columns;

  /// A sinistra dell'elenco c'è la colonna delle categorie.
  final bool _songs;

  Shape get _shape => Shape(flat ? AppLook.desk : AppLook.metro);
  double get _gap => Splitter.thicknessOf(_shape);
  static const _barHeight = 68.0;

  /// Lo spazio ai lati della finestra.
  double get _edge => flat ? 0 : 16;

  /// I nomi delle sezioni, e quelli delle impostazioni sotto.
  static const names = 44.0;
  static const pages = 34.0;
  static const namesTop = 12.0;

  @override
  bool get narrow => size.width < 900;

  @override
  bool get singlePane => narrow;

  @override
  bool get fixedList => !narrow;

  double get _top => flat ? DeskTabs.height : namesTop + names + 12;
  double get _status => size.height - DeskStatus.heightOf(_shape);
  double get _bottom => narrow ? _status - _barHeight - _gap : _status;

  /// Se la finestra è stretta le colonne lasciano posto al centro.
  double get _side => math.min(columns.side, size.width * 0.3);
  double get _list => math.min(columns.list, size.width * 0.27);

  double get _end => size.width - _edge;
  double get _right => narrow ? _end : _end - _side - _gap;

  @override
  DeskLayout get forSongs => DeskLayout._songs(size, columns, flat: flat);

  /// In una finestra stretta toglierebbe il posto al canto.
  @override
  Rect? get categories => _songs && size.width >= 1200
      ? DesktopLayout._rect(_edge, _top, _edge + columns.categories, _bottom)
      : null;

  double get _listLeft => switch (categories) {
    final column? => column.right + _gap,
    null => _edge,
  };
  double get _listRight => _listLeft + _list;

  Rect get _full => DesktopLayout._rect(_edge, _top, _right, _bottom);

  @override
  Rect? get projection => narrow
      ? null
      : Rect.fromLTWH(
          _end - _side,
          _top,
          _side,
          flat ? _side * 9 / 16 + 74 : (_side - 20) * 9 / 16 + 162,
        );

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
      DesktopLayout._rect(_edge, _bottom + _gap, _end, _status);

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
      ? DesktopLayout._rect(
          _edge,
          _top,
          _right,
          _top + (_bottom - _top) * (_low ? 1 : 0.68),
        )
      : _full;

  bool get _low => _bottom - _top < DesktopLayout._lowBible;

  @override
  Rect? get text => narrow && _low
      ? null
      : under ??
            DesktopLayout._rect(_edge, table.bottom + _gap, _right, _bottom);

  @override
  Rect get settings =>
      flat ? _full : DesktopLayout._rect(_edge, _top + pages, _right, _bottom);

  /// Tutta la finestra: qui serve posto, e si lavora prima dell'incontro.
  @override
  Rect get themes => DesktopLayout._rect(_edge, _top, _end, _status);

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
