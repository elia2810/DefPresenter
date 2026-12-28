@Tags(['golden'])
library;

import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

/// L'aspetto da scrivania, e la scelta al primo avvio.
void main() {
  Future<void> check(WidgetTester tester, String name) => expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );

  AppSettings desk([Brightness brightness = Brightness.dark]) => AppSettings(
    appearance: Appearance(look: AppLook.desk, brightness: brightness),
  );

  Future<void> showSong(WidgetTester tester) async {
    await tester.click(find.byType(ListRow).at(4));
    await tester.click(tester.block('Ritornello').first);
  }

  Finder tab(String label) =>
      find.ancestor(of: find.text(label), matching: find.byType(Pressable));

  testWidgets('scelta dell’aspetto', (tester) async {
    await tester.openApp(settings: AppSettings.fromMap({}));
    await check(tester, 'look_classic');
    await tester.click(find.text('Da scrivania'));
    await check(tester, 'look_desk');
  });

  testWidgets('canti', (tester) async {
    for (final brightness in Brightness.values) {
      await tester.openApp(settings: desk(brightness));
      await showSong(tester);
      await check(tester, 'desk_song_${brightness.name}');
    }
    await tester.openApp(settings: desk().copyWith(songsAsSlides: true));
    await tester.click(find.byType(ListRow).at(4));
    await tester.click(find.byType(SlideCard).at(1));
    await check(tester, 'desk_song_slides');
    await tester.tap(find.byType(ListRow).at(5), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    await check(tester, 'desk_song_menu');
    await tester.click(find.text('Modifica'));
    await check(tester, 'desk_editor');
    await tester.click(find.byType(VerseTag).first);
    await check(tester, 'desk_editor_kinds');
  });

  testWidgets('Bibbia', (tester) async {
    await tester.openApp(settings: desk());
    await tester.click(tab('Bibbia').first);
    await tester.click(tester.button('Giovanni'));
    await tester.click(tester.button('Versetto 3').first);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    await check(tester, 'desk_bible');
    await tester.openApp(settings: desk().copyWith(bibleAsList: true));
    await tester.click(tab('Bibbia').first);
    await tester.click(find.text('Genesi'));
    await check(tester, 'desk_bible_list');
  });

  testWidgets('impostazioni', (tester) async {
    await tester.openApp(settings: desk(), still: true);
    await tester.click(tab('Impostazioni').first);
    for (final (page, name) in const [
      ('Aspetto', 'appearance'),
      ('Libreria', 'library'),
      ('Proiettore', 'projector'),
      ('Telefono e tablet', 'remote'),
    ]) {
      await tester.click(find.widgetWithText(NavItem, page));
      await check(tester, 'desk_settings_$name');
    }
  });

  testWidgets('schermo libero', (tester) async {
    await tester.openApp(
      settings: desk().copyWith(idle: const IdleScreen(free: true)),
      still: true,
    );
    await tester.click(tab('Impostazioni').first);
    await tester.click(find.widgetWithText(NavItem, 'Schermo d’attesa'));
    await check(tester, 'desk_free_idle');
  });

  testWidgets('categorie e scaletta', (tester) async {
    for (final brightness in Brightness.values) {
      final engine = FakeEngine();
      await engine.fillCategories();
      await tester.openApp(settings: desk(brightness), engine: engine);
      await tester.click(
        find.widgetWithText(ListRow, 'Canto di esempio').first,
      );
      await tester.click(tester.block('Ritornello').first);
      await check(tester, 'desk_categories_${brightness.name}');
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.click(find.byType(ListRow).first);
    await tester.click(find.byType(ListRow).at(2));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await check(tester, 'desk_picked');
  });

  testWidgets('temi', (tester) async {
    for (final brightness in Brightness.values) {
      final engine = FakeEngine();
      await engine.fillCategories();
      await engine.setCategoryTheme(3, 'stelle');
      await tester.openApp(
        settings: desk(brightness),
        engine: engine,
        still: true,
        size: const Size(1440, 860),
      );
      await tester.click(tab('Temi').first);
      await tester.click(find.text('Notte di stelle'));
      await check(tester, 'desk_themes_${brightness.name}');
    }
    await tester.click(tab('Canti').first);
    await tester.click(
      find.byWidgetPredicate(
        (w) => w is ListRow && w.title == 'Canto di Natale',
      ),
    );
    await tester.click(find.text('Tema: Notte di stelle'));
    await check(tester, 'desk_theme_picker');
  });

  testWidgets('vuoto e finestra piccola', (tester) async {
    await tester.openApp(
      settings: desk(),
      engine: FakeEngine(songs: [], bibles: []),
    );
    await check(tester, 'desk_empty');
    await tester.openApp(settings: desk(), size: const Size(700, 560));
    await showSong(tester);
    await check(tester, 'desk_small');
  });
}
