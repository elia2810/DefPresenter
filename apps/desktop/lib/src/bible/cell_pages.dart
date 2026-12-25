import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// Come si dispongono tante caselle numerate in uno spazio.
///
/// Le caselle riempiono lo spazio, ma non scendono mai sotto [minCell]. Se così
/// non ci stanno tutte si va a pagine, e le ultime due caselle diventano le
/// freccette.
@immutable
class CellPages {
  const CellPages._(
    this.count,
    this.columns,
    this.rows,
    this.perPage,
    this.cell,
  );

  factory CellPages.of(int count, Size space, {int leastColumns = 5}) {
    int most(double space, double least) =>
        math.max(1, ((space + gap) / (least + gap)).floor());
    Size cell(int columns, int rows) => Size(
      (space.width - gap * (columns - 1)) / columns,
      (space.height - gap * (rows - 1)) / rows,
    );
    // Servono almeno un numero e le due freccette.
    final mostColumns = math.max(3, most(space.width, minCell.width));
    final mostRows = most(space.height, minCell.height);
    if (count > mostColumns * mostRows) {
      return CellPages._(
        count,
        mostColumns,
        mostRows,
        mostColumns * mostRows - 2,
        cell(mostColumns, mostRows),
      );
    }

    // Tra le disposizioni possibili, quella con le caselle più grandi. Con
    // pochi numeri qualche posto resta vuoto, invece di averne di enormi.
    CellPages? best;
    var bestScore = 0.0;
    for (var c = math.min(leastColumns, mostColumns); c <= mostColumns; c++) {
      final r = math.max(math.min(4, mostRows), (count / c).ceil());
      if (r > mostRows) continue;
      final size = cell(c, r);
      final score = math.min(size.width, size.height * 1.35);
      if (best == null || score > bestScore) {
        best = CellPages._(count, c, r, count, size);
        bestScore = score;
      }
    }
    return best!;
  }

  static const gap = 4.0;
  static const minCell = Size(40, 34);

  final int count;
  final int columns;
  final int rows;

  /// Quanti numeri in una pagina, senza contare le freccette.
  final int perPage;
  final Size cell;

  bool get paged => perPage < count;
  int get pages => count == 0 ? 1 : (count / perPage).ceil();

  /// La pagina in cui sta un numero.
  int pageOf(int index) => count == 0 ? 0 : index ~/ perPage;

  /// Il primo della pagina, e quello dopo l'ultimo.
  (int, int) range(int page) =>
      (page * perPage, math.min(count, (page + 1) * perPage));

  /// La misura dei numeri, in proporzione alle caselle.
  double get fontSize =>
      (math.min(cell.width, cell.height * 1.35) * 0.42).clamp(12, 22);
}
