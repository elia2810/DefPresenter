import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

void main() {
  Finder cell(String label) =>
      find.byWidgetPredicate((w) => w is GridCell && w.semanticLabel == label);
  GridCell at(WidgetTester tester, String label) => tester.widget(cell(label));

  Future<void> doubleClick(WidgetTester tester, Finder finder) async {
    await tester.tap(finder);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  Iterable<String> verses(WidgetTester tester) => tester
      .widgetList<GridCell>(find.byType(GridCell))
      .where((c) => c.shade == CellShade.verse)
      .map((c) => c.label);

  testWidgets('libro, capitolo, e doppio clic sul versetto', (tester) async {
    final engine = await tester.openApp();
    await tester.click(tester.button('Apri la Bibbia'));
    expect(at(tester, 'Genesi').selected, isTrue);

    await tester.click(cell('Giovanni'));
    await tester.click(cell('Capitolo 3'));
    expect(find.text('Giovanni 3'), findsOneWidget);
    await tester.click(cell('Versetto 16'));
    expect(find.text('Giovanni 3:16'), findsOneWidget);
    expect(tester.button('Proietta, Giovanni 3:16'), findsOneWidget);
    expect(engine.commands, isEmpty, reason: 'un clic sceglie e basta');

    await doubleClick(tester, cell('Versetto 16'));
    expect(engine.commands, ['chapter 1042 3 15']);
    expect(at(tester, 'Versetto 16').live, isTrue);
  });

  testWidgets('un altro doppio clic non toglie il versetto', (tester) async {
    final engine = await tester.openApp();
    await tester.click(tester.button('Apri la Bibbia'));
    await doubleClick(tester, cell('Versetto 2'));
    await tester.pump(const Duration(seconds: 1));
    await doubleClick(tester, cell('Versetto 2'));
    expect(engine.state.live!.index, 1);
  });

  testWidgets('anche dal testo a fianco', (tester) async {
    final engine = await tester.openApp();
    await tester.click(tester.button('Apri la Bibbia'));
    final row = find.byWidgetPredicate((w) => w is VerseRow && w.number == '3');
    await tester.click(row);
    expect(at(tester, 'Versetto 3').selected, isTrue);
    await doubleClick(tester, row);
    expect(engine.commands, ['chapter 1000 1 2']);
  });

  testWidgets('spazio proietta il versetto scelto, poi la scelta lo segue', (
    tester,
  ) async {
    final engine = await tester.openApp();
    await tester.click(tester.button('Apri la Bibbia'));
    await tester.click(cell('Versetto 7'));
    for (var i = 0; i < 2; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
    }
    expect(engine.commands, ['chapter 1000 1 6', 'next']);
    expect(at(tester, 'Versetto 8').selected, isTrue);

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(engine.state.live, isNull);
    expect(at(tester, 'Versetto 8').selected, isTrue);
  });

  testWidgets('la tavola non si muove quando si proietta', (tester) async {
    await tester.openApp();
    await tester.click(tester.button('Apri la Bibbia'));
    final before = tester.getRect(cell('Versetto 16'));
    await doubleClick(tester, cell('Versetto 16'));
    expect(tester.getRect(cell('Versetto 16')), before);
  });

  testWidgets('le freccette mostrano gli altri numeri', (tester) async {
    final engine = await tester.openApp(size: const Size(900, 560));
    await tester.click(tester.button('Apri la Bibbia'));
    await tester.click(cell('Salmi'));
    expect(cell('Capitolo 1'), findsOneWidget);
    expect(cell('Capitolo 119'), findsNothing);
    final forward = tester.button('Capitoli successivi');
    final place = tester.getRect(forward);
    while (cell('Capitolo 119').evaluate().isEmpty) {
      await tester.click(forward);
      expect(tester.getRect(forward), place, reason: 'non cambia mai posto');
    }
    await tester.click(cell('Capitolo 119'));
    expect(find.text('Salmi 119'), findsOneWidget);

    // Andando avanti la pagina gira da sola.
    final last = int.parse(verses(tester).last);
    expect(last, lessThan(30));
    await doubleClick(tester, cell('Versetto $last'));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(engine.state.live!.index, last);
    expect(at(tester, 'Versetto ${last + 1}').live, isTrue);
    await tester.click(tester.button('Versetti precedenti'));
    expect(verses(tester).last, '$last');
  });

  testWidgets('se ci stanno tutti le freccette non ci sono', (tester) async {
    await tester.openApp(size: const Size(1920, 1080));
    await tester.click(tester.button('Apri la Bibbia'));
    await tester.click(cell('Salmi'));
    expect(cell('Capitolo 150'), findsOneWidget);
    expect(find.byType(ArrowCell), findsNothing);
  });

  testWidgets('la tavola si apre a ogni misura di finestra', (tester) async {
    for (final size in const [
      Size(640, 520),
      Size(899, 560),
      Size(900, 520),
      Size(1100, 700),
      Size(2560, 1400),
    ]) {
      await tester.openApp(size: size);
      await tester.click(tester.button('Apri la Bibbia'));
      expect(cell('Genesi'), findsOneWidget, reason: '$size');
      expect(find.byType(VerseRow), findsWidgets, reason: '$size');
      expect(tester.takeException(), isNull, reason: '$size');
    }
  });

  testWidgets('la ricerca spegne gli altri libri', (tester) async {
    await tester.openApp();
    await tester.click(tester.button('Apri la Bibbia'));
    await tester.enterText(find.byType(TextField).hitTestable(), 'giov');
    await tester.pumpAndSettle();
    expect(at(tester, 'Giovanni').dimmed, isFalse);
    expect(at(tester, 'Salmi').dimmed, isTrue);
  });

  testWidgets('vista a elenco', (tester) async {
    final engine = await tester.openApp(
      settings: const AppSettings(bibleAsList: true),
    );
    await tester.click(tester.button('Apri la Bibbia'));
    await tester.enterText(find.byType(TextField).hitTestable(), 'giu');
    await tester.pumpAndSettle();
    expect(find.text('Genesi'), findsNothing);
    expect(find.text('1 capitolo'), findsOneWidget);
    await tester.click(find.text('Giuda'));
    expect(find.text('Giuda 1'), findsOneWidget);
    expect(tester.button('Capitolo 1'), findsOneWidget);
    // Qui, come nei canti, basta un clic.
    await tester.click(find.text('Versetto 2'));
    expect(engine.commands, ['chapter 1064 1 1']);
  });

  group('versioni', () {
    testWidgets('restano capitolo e versetto', (tester) async {
      final engine = await tester.openApp();
      await tester.click(tester.button('Apri la Bibbia'));
      await tester.click(cell('Giovanni'));
      await tester.click(cell('Capitolo 3'));
      await tester.click(cell('Versetto 16'));

      await tester.click(find.text('NTP'));
      expect(cell('Genesi'), findsNothing);
      expect(at(tester, 'Giovanni').selected, isTrue);
      expect(at(tester, 'Capitolo 3').selected, isTrue);
      expect(at(tester, 'Versetto 16').selected, isTrue);
      await doubleClick(tester, cell('Versetto 16'));
      expect(engine.commands, ['chapter 2042 3 15']);
    });

    testWidgets('se il libro non c\'è si va al primo', (tester) async {
      await tester.openApp();
      await tester.click(tester.button('Apri la Bibbia'));
      await tester.click(find.text('NTP'));
      expect(at(tester, 'Libro Mt').selected, isTrue);
    });

    testWidgets('con più di tre se ne sceglie una per scheda', (tester) async {
      final engine = await tester.openApp(
        engine: FakeEngine(
          bibles: [
            for (var i = 1; i <= 4; i++)
              FakeBible(i, 'Bibbia $i', 'B$i', fakeBooks(i * 1000)),
          ],
        ),
      );
      await tester.click(tester.button('Apri la Bibbia'));
      expect(find.text('B4'), findsNothing);
      await tester.click(tester.button('Cambia B2'));
      await tester.click(find.text('Bibbia 4'));
      expect(find.text('B4'), findsOneWidget);
      expect(find.text('B2'), findsNothing);
      expect(engine.saved['version_tabs'], '1,4,3');
      expect((await engine.activeBible())!.id, 4);

      // Una che c'è già scambia il posto.
      await tester.click(tester.button('Cambia B1'));
      await tester.click(find.text('Bibbia 3'));
      expect(engine.saved['version_tabs'], '3,4,1');
    });

    testWidgets('una Bibbia sola non ha niente da scegliere', (tester) async {
      await tester.openApp(
        engine: FakeEngine(bibles: [FakeEngine.sampleBibles.first]),
      );
      await tester.click(tester.button('Apri la Bibbia'));
      expect(find.text('ESE'), findsOneWidget);
      expect(tester.button('Cambia ESE'), findsNothing);
    });

    testWidgets('dalla barra si torna anche a un\'altra Bibbia', (
      tester,
    ) async {
      final engine = await tester.openApp();
      await tester.click(tester.button('Apri la Bibbia'));
      await doubleClick(tester, cell('Versetto 1'));
      await tester.click(find.text('NTP'));
      expect(engine.state.live!.title, 'Genesi 1');

      await tester.click(find.text('Genesi 1'));
      expect(at(tester, 'Genesi').selected, isTrue);
      expect(at(tester, 'Versetto 1').live, isTrue);
    });
  });
}
