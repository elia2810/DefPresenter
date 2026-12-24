import 'dart:typed_data';

import 'package:defpresenter_desktop/src/bible/book_grid.dart';
import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';

BookItem extra(String name, [BookGroupKind? group]) => BookItem(
  id: name.hashCode,
  code: '',
  name: name,
  abbreviation: name,
  group: group,
  chapters: Int32List.fromList([1]),
);

List<List<int>> shape(BookGrid grid) => [
  for (final g in grid.groups) [for (final c in g.columns) c.length],
];

void main() {
  test('con i 66 libri è la tavola del mockup', () {
    final grid = BookGrid.of(fakeBooks(1));
    expect(grid.columnCount, 13);
    expect(grid.rowCount, 6);
    expect(shape(grid), [
      [5],
      [6, 6],
      [5],
      [5],
      [6, 6],
      [5],
      [5, 4, 4],
      [5, 4],
    ]);
    expect([for (final g in grid.groups) g.column], [0, 1, 3, 4, 5, 7, 8, 11]);
    expect(grid.groups[1].columns[1].first.number, 12);
  });

  test('solo il Nuovo Testamento', () {
    final grid = BookGrid.of(fakeBooks(1).skip(39).toList());
    expect(grid.columnCount, 6);
    expect(grid.rowCount, 5);
    expect(grid.groups.first.columns.first.first.number, 1);
  });

  test('i deuterocanonici allargano il loro gruppo', () {
    final books = [
      ...fakeBooks(1),
      for (final name in ['Tb', 'Gdt', '1Mac', '2Mac'])
        extra(name, BookGroupKind.history),
    ];
    final grid = BookGrid.of(books);
    expect(shape(grid)[1], [6, 5, 5]);
    expect(grid.rowCount, 6);
  });

  test('i libri non riconosciuti stanno in fondo', () {
    final grid = BookGrid.of([extra('Boh'), ...fakeBooks(1)]);
    expect(grid.groups.last.group, isNull);
    expect(grid.groups.last.label, 'Altri libri');
  });

  test('un libro solo, o nessuno', () {
    expect(shape(BookGrid.of([extra('Rut', BookGroupKind.history)])), [
      [1],
    ]);
    expect(BookGrid.of([]).groups, isEmpty);
  });

  test('i gruppi del motore e della grafica sono gli stessi', () {
    expect(
      [for (final g in BookGroupKind.values) g.name],
      [for (final g in BookGroup.values) g.name],
    );
  });
}
