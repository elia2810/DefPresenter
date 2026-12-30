import 'package:defpresenter_desktop/src/state/navigation.dart';
import 'package:defpresenter_desktop/src/state/output.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:defpresenter_desktop/src/state/song_look.dart';
import 'package:defpresenter_desktop/src/state/theme_editor.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

/// Semplice fa meno cose di Completa, ma non toglie nulla di ciò che lì si è
/// preparato.
void main() {
  const diretta = Output(
    id: 'live',
    name: 'Diretta',
    kind: OutputKind.web,
    key: 'chiave',
    songs: 'fascia',
    bible: 'fascia',
    rest: OutputRest.transparent,
  );
  const ingresso = Output(
    id: 'tv2',
    name: 'TV ingresso',
    kind: OutputKind.screen,
    screen: 'ingresso',
    songs: 'carta',
    bible: 'carta',
  );

  Finder card(String title) =>
      find.byWidgetPredicate((w) => w is OptionCard && w.title == title);
  Finder page(String name) => find.widgetWithText(NavItem, name);
  Future<void> settings(WidgetTester tester, String name) async {
    await tester.click(tester.button('Apri le impostazioni'));
    await tester.click(page(name));
  }

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.click(finder);
  }

  testWidgets('gli altri output restano accesi, e lo dice', (tester) async {
    final engine = await tester.openApp(
      settings: const AppSettings(
        projectorScreen: 'sala',
        moreOutputs: [ingresso, diretta],
      ),
      still: true,
    );
    expect(engine.screens, {Output.main: 'sala', 'tv2': 'ingresso'});
    await settings(tester, 'Schermo');
    expect(find.text('Sono accesi anche 2 altri output'), findsOneWidget);
    await tapVisible(tester, find.text('Aprili in Completa'));
    await tester.click(find.widgetWithText(AppButton, 'Passa a Completa'));
    expect(tester.container.read(settingsPageProvider), SettingsPage.outputs);
    expect(find.textContaining('TV ingresso'), findsWidgets);
    expect(engine.screens, {
      Output.main: 'sala',
      'tv2': 'ingresso',
    }, reason: 'sugli schermi non cambia nulla');
  });

  testWidgets('cosa si vede quando non si presenta', (tester) async {
    final engine = await tester.openApp(still: true);
    await settings(tester, 'Schermo');
    AppSettings now() => AppSettings.fromMap(engine.saved);
    await tapVisible(tester, card('Stelle'));
    expect(now().idle.kind, IdleKind.stars);
    // Il nero vale solo per questo schermo: lo sfondo scelto resta.
    await tapVisible(tester, card('Nero'));
    expect(now().mainOutput.rest, OutputRest.black);
    expect(now().idle.kind, IdleKind.stars);
    await tapVisible(tester, card('Schermo libero'));
    expect(now().mainOutput.rest, OutputRest.free);
    await tapVisible(tester, card('Raggi'));
    expect(now().mainOutput.rest, OutputRest.idle);
    expect(now().idle.kind, IdleKind.rays);
  });

  testWidgets('scuro o chiaro, senza toccare i temi già pronti', (
    tester,
  ) async {
    final engine = await tester.openApp(still: true);
    await settings(tester, 'Temi');
    AppSettings now() => AppSettings.fromMap(engine.saved);
    SlideTheme used(String id) =>
        now().slideThemes.firstWhere((t) => t.id == id);
    await tapVisible(tester, find.text('Chiaro').last);
    expect(now().songTheme, 'semplice-canti');
    expect(now().bibleTheme, 'classico', reason: 'solo i canti');
    final mine = used('semplice-canti');
    expect(mine.color, const Color(0xFFFFFFFF));
    expect(
      {
        for (final e in mine.elements)
          if (e.kind.isText) e.ink,
      },
      {const Color(0xFF0B0B10)},
      reason: 'anche il titolo si deve leggere',
    );
    expect(used('classico'), SlideTheme.classic);

    await tapVisible(tester, tester.button('Parole Blu'));
    await tapVisible(tester, find.text('Con grazie'));
    expect(used('semplice-canti').words.font, SlideFont.serif);
    expect(now().slideThemes, hasLength(SlideTheme.samples.length + 1));

    await tapVisible(tester, find.text('Per la Bibbia'));
    await tapVisible(tester, card('Lettura'));
    expect(now().bibleTheme, 'lettura');
    expect(now().songTheme, 'semplice-canti');
  });

  testWidgets('un canto con un aspetto suo si vede, e si cambia in Completa', (
    tester,
  ) async {
    final engine = FakeEngine();
    engine.looks[5] = SongLook(theme: SlideTheme.samples[2]).text!;
    await tester.openApp(engine: engine, still: true);
    await tester.click(find.text('Canto di esempio').first);
    await tester.click(find.text('Aspetto solo suo'));
    expect(find.text('Ha un aspetto tutto suo'), findsOneWidget);
    await tester.click(find.text('Cambialo in Completa'));
    await tester.click(find.widgetWithText(AppButton, 'Passa a Completa'));
    expect(tester.container.read(themeEditorProvider)!.song!.id, 5);
    expect(engine.looks, hasLength(1));
  });

  testWidgets('in Semplice scegliere un tema toglie l’aspetto suo', (
    tester,
  ) async {
    final engine = FakeEngine();
    engine.looks[5] = SongLook(theme: SlideTheme.samples[2]).text!;
    await tester.openApp(engine: engine, still: true);
    await tester.click(find.text('Canto di esempio').first);
    await tester.click(find.text('Aspetto solo suo'));
    await tester.click(card('Bambini'));
    expect(engine.looks, isEmpty);
    expect(engine.songThemes, {5: 'bambini'});
    await tester.click(card('Come gli altri canti'));
    expect(engine.songThemes, isEmpty);
    await tester.click(find.text('Fatto'));
    expect(find.text('Tema: Classico'), findsOneWidget);
  });
}
