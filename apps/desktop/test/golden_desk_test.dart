@Tags(['golden'])
library;

import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/output.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:defpresenter_desktop/src/state/theme_editor.dart';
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

  AppSettings desk([
    Ground ground = Ground.gray,
    AppLook look = AppLook.metro,
  ]) => AppSettings(
    fullLook: look,
    appearance: Appearance(look: look, ground: ground),
  );

  Future<void> showSong(WidgetTester tester) async {
    await tester.click(find.byType(ListRow).at(4));
    await tester.click(tester.block('Ritornello').first);
  }

  Finder tab(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is TitleStrip || w is DeskTabs),
    matching: find.text(label),
  );

  testWidgets('scelta della modalità', (tester) async {
    await tester.openApp(settings: AppSettings.fromMap({}));
    await check(tester, 'mode_simple');
    await tester.click(find.text('Completa'));
    await check(tester, 'mode_full');
  });

  testWidgets('canti', (tester) async {
    for (final ground in Ground.values) {
      await tester.openApp(settings: desk(ground));
      await showSong(tester);
      await check(tester, 'desk_song_${ground.name}');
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

  testWidgets('stile Da scrivania', (tester) async {
    for (final ground in [Ground.gray, Ground.light]) {
      await tester.openApp(settings: desk(ground, AppLook.desk));
      await showSong(tester);
      await check(tester, 'flat_song_${ground.name}');
    }
    await tester.click(tab('Bibbia').first);
    await check(tester, 'flat_bible');
    await tester.openApp(
      settings: desk(Ground.gray, AppLook.desk),
      still: true,
    );
    await tester.click(tab('Impostazioni').first);
    await tester.click(tester.named('Aspetto'));
    await check(tester, 'flat_settings');
    await tester.click(tab('Temi').first);
    await check(tester, 'flat_themes');
  });

  testWidgets('impostazioni', (tester) async {
    await tester.openApp(settings: desk(), still: true);
    await tester.click(tab('Impostazioni').first);
    for (final (page, name) in const [
      ('Aspetto', 'appearance'),
      ('Canti e Bibbia', 'library'),
      ('Telefoni', 'remote'),
    ]) {
      await tester.click(tester.named(page));
      await check(tester, 'desk_settings_$name');
    }
  });

  testWidgets('output', (tester) async {
    Output more(String id, String name, OutputKind kind, String theme) =>
        Output(
          id: id,
          name: name,
          kind: kind,
          screen: kind == OutputKind.screen ? 'ingresso' : null,
          screenName: 'TV ingresso',
          key: 'a1b2c3d4e5f6a7b8c9d0',
          device: kind == OutputKind.mirror ? 'b' : null,
          songs: theme,
          bible: 'classico',
          own: kind != OutputKind.web,
          rest: OutputRest.of(kind).first,
        );
    final engine = FakeEngine()
      ..setProjector(
        ProjectorStatus.showing,
        screens: const [
          ...FakeEngine.twoScreens,
          ScreenItem(
            id: 'ingresso',
            name: 'TV ingresso',
            width: 1920,
            height: 1080,
            control: false,
          ),
        ],
        others: {'tv2': ProjectorStatus.showing},
      )
      ..setWeb({'a1b2c3d4e5f6a7b8c9d0': 1})
      ..remote = fakeRemote(
        enabled: true,
        devices: const [
          DeviceItem(
            id: 'b',
            name: 'Tablet palco',
            tablet: true,
            canCommand: false,
            connected: true,
            mirroring: true,
          ),
        ],
      );
    await tester.openApp(
      engine: engine,
      settings: desk().copyWith(
        projectorScreen: 'sala',
        projectorName: 'EPSON PJ',
        remoteOn: true,
        songTheme: 'colline',
        slideThemes: [
          for (final theme in SlideTheme.samples)
            theme.id == 'fascia'
                ? theme.copyWith(background: SlideBackground.none)
                : theme,
        ],
        moreOutputs: [
          more('tv2', 'TV 2', OutputKind.screen, 'carta'),
          more('live', 'Diretta', OutputKind.web, 'fascia'),
          more('m', 'Tablet palco', OutputKind.mirror, 'stelle'),
        ],
      ),
      still: true,
      size: const Size(1440, 900),
    );
    await engine.showSong(1, 0);
    await tester.click(tab('Impostazioni').first);
    await check(tester, 'desk_outputs');
    Finder output(String name) =>
        find.byWidgetPredicate((w) => w is ListRow && w.title == name);
    await tester.click(output('Diretta'));
    await check(tester, 'desk_outputs_web');
    await tester.click(find.text('NDI®'));
    await check(tester, 'desk_outputs_ndi_missing');
    engine.setNdi({'live': 1});
    await tester.pumpAndSettle();
    await check(tester, 'desk_outputs_ndi');
    await tester.click(output('Tablet palco'));
    await check(tester, 'desk_outputs_tablet');
    await tester.click(find.text('Aggiungi'));
    await check(tester, 'desk_outputs_add');
  });

  testWidgets('aspetto di un canto solo', (tester) async {
    final engine = await tester.openApp(
      settings: desk(),
      still: true,
      size: const Size(1440, 900),
    );
    await tester.click(find.byType(ListRow).at(4));
    await tester.click(find.text('Tema: Classico'));
    await check(tester, 'desk_song_look_menu');
    await tester.click(find.text('Personalizza solo questo canto…'));
    final editor = tester.container.read(themeEditorProvider.notifier);
    ThemeDraft draft() => tester.container.read(themeEditorProvider)!;
    editor.change(
      draft().theme.copyWith(
        background: SlideBackground.drawing,
        tint: Tint.plum,
        drawing: WallpaperKind.arches,
      ),
    );
    editor.look(1);
    editor.changeOnly(shown: true);
    editor.changeElement(
      draft().theme.words.copyWith(
        font: SlideFont.serif,
        ink: const Color(0xFF252528),
        box: 100,
        boxInk: const Color(0xFFFFC9AD),
        boxLines: true,
        line: 1.5,
      ),
    );
    await tester.pumpAndSettle();
    await check(tester, 'desk_song_look');
    await tester.click(tab('Temi').first);
    await check(tester, 'desk_unsaved');
    expect(engine.looks, isEmpty);
  });

  testWidgets('sfondo del tema', (tester) async {
    await tester.openApp(
      settings: desk(),
      still: true,
      size: const Size(1440, 860),
    );
    await tester.click(tab('Temi').first);
    await tester.click(find.text('Colline'));
    await tester.click(find.widgetWithText(ListRow, 'Sfondo'));
    await tester.click(find.text('Usa per…'));
    await check(tester, 'desk_theme_background');
    await tester.tapAt(const Offset(5, 500));
    await tester.pumpAndSettle();
    tester.view.physicalSize = const Size(700, 640);
    await tester.pumpAndSettle();
    await check(tester, 'desk_small_theme');
  });

  testWidgets('schermo libero', (tester) async {
    await tester.openApp(
      settings: desk().copyWith(idle: const IdleScreen(free: true)),
      still: true,
    );
    await tester.click(tab('Impostazioni').first);
    await tester.click(tester.named('Schermo d’attesa'));
    await check(tester, 'desk_free_idle');
  });

  testWidgets('categorie e scaletta', (tester) async {
    for (final ground in Ground.values) {
      final engine = FakeEngine();
      await engine.fillCategories();
      await tester.openApp(settings: desk(ground), engine: engine);
      await tester.click(
        find.widgetWithText(ListRow, 'Canto di esempio').first,
      );
      await tester.click(tester.block('Ritornello').first);
      await check(tester, 'desk_categories_${ground.name}');
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.click(find.byType(ListRow).first);
    await tester.click(find.byType(ListRow).at(2));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await check(tester, 'desk_picked');
  });

  testWidgets('temi', (tester) async {
    for (final ground in Ground.values) {
      final engine = FakeEngine();
      await engine.fillCategories();
      await engine.setCategoryTheme(3, 'stelle');
      await tester.openApp(
        settings: desk(ground),
        engine: engine,
        still: true,
        size: const Size(1440, 860),
      );
      await tester.click(tab('Temi').first);
      await tester.click(find.text('Notte di stelle'));
      await check(tester, 'desk_themes_${ground.name}');
    }
    await tester.click(tab('Canti').first);
    await tester.click(
      find.byWidgetPredicate(
        (w) => w is ListRow && w.title == 'Canto di Natale',
      ),
    );
    await tester.click(find.text('Tema: Notte di stelle'));
    await tester.click(find.text('Un altro tema…'));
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
