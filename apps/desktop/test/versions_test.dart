import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/versions.dart';
import 'package:flutter_test/flutter_test.dart';

BibleItem bible(int id) => BibleItem(
  id: id,
  name: 'Bibbia $id',
  abbreviation: 'B$id',
  language: 'it',
  bookCount: 66,
);

void main() {
  List<int> tabs(int count, List<int> chosen, int? active) => [
    for (final b in versionTabs(
      [for (var i = 1; i <= count; i++) bible(i)],
      chosen,
      active,
    ))
      b.id,
  ];

  test('senza scelte sono le prime tre', () {
    expect(tabs(0, [], null), isEmpty);
    expect(tabs(1, [], 1), [1]);
    expect(tabs(5, [], 1), [1, 2, 3]);
  });

  test('prima quelle scelte, senza doppioni né Bibbie rimosse', () {
    expect(tabs(5, [4, 9, 4, 2], 4), [4, 2, 1]);
  });

  test('quella in uso c\'è sempre', () {
    expect(tabs(5, [1, 2, 3], 5), [1, 2, 5]);
  });
}
