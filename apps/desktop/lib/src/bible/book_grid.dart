import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';

/// Un libro con il suo numero nella Bibbia, da 1.
typedef NumberedBook = ({int number, BookItem book});

@immutable
class GridGroup {
  const GridGroup({
    required this.group,
    required this.column,
    required this.columns,
  });

  /// `null` per i libri non riconosciuti.
  final BookGroup? group;

  /// La prima colonna occupata.
  final int column;

  /// I libri di ogni colonna, dall'alto.
  final List<List<NumberedBook>> columns;

  String get label => group?.label ?? 'Altri libri';
  int get height => columns.map((c) => c.length).reduce(math.max);
}

/// La disposizione della tavola per i libri presenti, qualunque sia il canone.
///
/// Ogni gruppo occupa le colonne che servono, di sei libri al massimo, il più
/// possibile alte uguali. Con i 66 libri consueti il risultato è quello del
/// mockup.
@immutable
class BookGrid {
  const BookGrid._(this.groups, this.columnCount, this.rowCount);

  factory BookGrid.of(List<BookItem> books) {
    final byGroup = <BookGroup?, List<NumberedBook>>{
      for (final group in BookGroup.values) group: [],
      null: [],
    };
    for (final (i, book) in books.indexed) {
      byGroup[groupOf(book)]!.add((number: i + 1, book: book));
    }
    final groups = <GridGroup>[];
    var column = 0;
    var rows = 0;
    for (final MapEntry(key: group, value: books) in byGroup.entries) {
      if (books.isEmpty) continue;
      final count = (books.length / maxRows).ceil();
      final base = books.length ~/ count;
      final longer = books.length % count;
      final columns = <List<NumberedBook>>[];
      var taken = 0;
      for (var i = 0; i < count; i++) {
        final size = base + (i < longer ? 1 : 0);
        columns.add(books.sublist(taken, taken + size));
        taken += size;
      }
      groups.add(GridGroup(group: group, column: column, columns: columns));
      column += count;
      rows = math.max(rows, groups.last.height);
    }
    return BookGrid._(groups, column, rows);
  }

  static const maxRows = 6;

  final List<GridGroup> groups;
  final int columnCount;
  final int rowCount;
}

/// I gruppi del motore e quelli della base grafica hanno gli stessi nomi.
BookGroup? groupOf(BookItem book) => switch (book.group) {
  null => null,
  BookGroupKind.pentateuch => BookGroup.pentateuch,
  BookGroupKind.history => BookGroup.history,
  BookGroupKind.poetry => BookGroup.poetry,
  BookGroupKind.majorProphets => BookGroup.majorProphets,
  BookGroupKind.minorProphets => BookGroup.minorProphets,
  BookGroupKind.gospelsAndActs => BookGroup.gospelsAndActs,
  BookGroupKind.paul => BookGroup.paul,
  BookGroupKind.otherLetters => BookGroup.otherLetters,
};
