@Tags(['golden'])
library;

import 'dart:async';

import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/importer.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'library_test.dart' show importBible, importSong;
import 'support.dart';

/// Le schermate della libreria, da confrontare con `docs/mockup`.
void main() {
  Future<void> matches(WidgetTester tester, String name) => expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );

  Future<void> start(WidgetTester tester, FakeImport import) async {
    (tester.container.read(engineProvider) as FakeEngine).nextImport = import;
    unawaited(tester.container.read(importerProvider.notifier).start(['x']));
    await tester.pumpAndSettle();
  }

  final songs = [
    importSong('Canto nuovo uno', ImportStatus.new_),
    importSong('Canto nuovo due', ImportStatus.new_),
    importSong('Canto di lode', ImportStatus.different),
    importSong('Inno di esempio', ImportStatus.different),
    importSong('Canto di Natale', ImportStatus.same),
    importSong(
      'appunti.doc',
      ImportStatus.failed,
      note: 'Formato non riconosciuto',
    ),
  ];

  testWidgets('schermate vuote', (tester) async {
    await tester.openApp(
      engine: FakeEngine(songs: [], bibles: []),
    );
    await matches(tester, 'empty_songs');
    await tester.click(tester.button('Apri la Bibbia'));
    await matches(tester, 'empty_bible');
  });

  testWidgets('menu ed eliminazione', (tester) async {
    await tester.openApp();
    await tester.click(tester.button('Aggiungi un canto'));
    await matches(tester, 'menu_add');
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    await tester.click(find.text('Canto di esempio'));
    await tester.click(tester.button('Altre azioni sul canto'));
    await matches(tester, 'menu_song');
    await tester.click(find.text('Elimina…'));
    await matches(tester, 'menu_delete');
  });

  testWidgets('scrittura di un canto', (tester) async {
    await tester.openApp();
    await tester.click(tester.button('Aggiungi un canto'));
    await tester.click(find.text('Scrivi un canto'));
    await tester.enterText(tester.field('Titolo'), 'Canto nuovo');
    await tester.enterText(
      find.descendant(
        of: find.byWidgetPredicate((w) => w is AppField && w.grows),
        matching: find.byType(TextField),
      ),
      '[Strofa 1]\nQui va la prima riga della strofa,\n'
      'poi una seconda riga un poco più lunga,\n\n'
      '[Finale]\n${List.filled(12, 'una slide con tante righe').join('\n')}',
    );
    await tester.pumpAndSettle();
    await matches(tester, 'editor');
    tester.view.physicalSize = const Size(640, 600);
    await tester.pumpAndSettle();
    await matches(tester, 'small_editor');
  });

  testWidgets('importazione', (tester) async {
    await tester.openApp();
    await start(tester, FakeImport(songs: songs));
    await matches(tester, 'import_songs');
    tester.view.physicalSize = const Size(640, 600);
    await tester.pumpAndSettle();
    await matches(tester, 'small_import');
    tester.view.physicalSize = const Size(1280, 764);
    await tester.pumpAndSettle();
    await tester.click(find.text('Importa 4 canti'));
    await matches(tester, 'import_report');
    await tester.click(find.text('Chiudi'));
    await matches(tester, 'toast');
    await start(tester, FakeImport(bibles: [importBible]));
    await matches(tester, 'import_bible');
  });

  testWidgets('categorie e scaletta', (tester) async {
    Future<FakeEngine> full() async {
      final engine = FakeEngine();
      await engine.fillCategories();
      return engine;
    }

    await tester.openApp(engine: await full());
    await matches(tester, 'categories');
    await tester.click(find.widgetWithText(NavItem, 'Santa Cena'));
    await matches(tester, 'category_empty');
    await tester.click(find.text('Aggiungi canti').last);
    await matches(tester, 'category_fill');
    await tester.click(find.text('Fatto'));
    await tester.click(find.widgetWithText(NavItem, 'Tutti i canti'));
    await tester.click(find.text('Seleziona'));
    await tester.click(find.byType(ListRow).first);
    await tester.click(find.byType(ListRow).at(2));
    await tester.click(find.text('Metti in categoria'));
    await matches(tester, 'picking');

    await tester.openApp(
      engine: await full(),
      settings: const AppSettings(
        appearance: Appearance(brightness: Brightness.light),
      ),
    );
    await tester.click(find.widgetWithText(ListRow, 'Canto di esempio').first);
    await matches(tester, 'song_with_setlist');
    await tester.click(find.text('Lode, Adorazione'));
    await matches(tester, 'song_categories');

    await tester.openApp(engine: await full(), size: const Size(640, 600));
    await tester.click(tester.button('Categoria: Tutti i canti'));
    await matches(tester, 'small_categories');
    await tester.click(find.text('Scaletta'));
    await matches(tester, 'small_setlist');

    await tester.openApp(engine: await full());
    await start(tester, FakeImport(songs: songs));
    await tester.click(find.widgetWithText(CategoryChip, 'Natale'));
    await matches(tester, 'import_categories');
  });

  testWidgets('impostazioni, Libreria', (tester) async {
    await tester.openApp();
    await tester.click(tester.button('Apri le impostazioni'));
    await tester.click(find.text('Canti e Bibbia'));
    await matches(tester, 'settings_library');
    tester.view.physicalSize = const Size(640, 600);
    await tester.pumpAndSettle();
    await matches(tester, 'small_library');
  });
}
