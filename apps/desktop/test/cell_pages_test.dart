import 'package:defpresenter_desktop/src/bible/cell_pages.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ogni numero si raggiunge, a qualunque misura', () {
    for (final space in const [
      Size(120, 60),
      Size(290, 170),
      Size(444, 290),
      Size(689, 380),
      Size(1200, 700),
    ]) {
      for (var count = 0; count <= 200; count++) {
        final pages = CellPages.of(count, space);
        final seen = [
          for (var p = 0; p < pages.pages; p++)
            for (var i = pages.range(p).$1; i < pages.range(p).$2; i++) i,
        ];
        expect(seen, [for (var i = 0; i < count; i++) i]);
        for (final i in seen) {
          final (from, to) = pages.range(pages.pageOf(i));
          expect(i >= from && i < to, isTrue);
        }
        final arrows = pages.paged ? 2 : 0;
        expect(
          pages.perPage + arrows <= pages.columns * pages.rows,
          isTrue,
          reason: '$count in $space',
        );
        if (space.width >= 290) {
          expect(pages.cell.width, greaterThanOrEqualTo(40));
          expect(pages.cell.height, greaterThanOrEqualTo(34));
        }
      }
    }
  });

  test('le freccette ci sono solo se servono', () {
    expect(CellPages.of(21, const Size(444, 290)).paged, isFalse);
    expect(CellPages.of(176, const Size(444, 290)).pages, 3);
    expect(CellPages.of(176, const Size(900, 600)).paged, isFalse);
  });

  test('con pochi numeri le caselle non diventano enormi', () {
    final one = CellPages.of(1, const Size(444, 290));
    expect((one.columns, one.rows), (5, 4));
  });
}
