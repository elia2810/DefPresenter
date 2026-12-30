import 'dart:convert';
import 'dart:ui' as ui;

import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/projector/slide_picture.dart';
import 'package:defpresenter_desktop/src/settings/outputs_page.dart';
import 'package:defpresenter_desktop/src/state/look.dart';
import 'package:defpresenter_desktop/src/state/navigation.dart';
import 'package:defpresenter_desktop/src/state/output.dart';
import 'package:defpresenter_desktop/src/state/remote.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:defpresenter_desktop/src/state/song_look.dart';
import 'package:defpresenter_desktop/src/state/theme_editor.dart';
import 'package:defpresenter_desktop/src/widgets/live_preview.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

/// Più output, ognuno con i suoi temi, e l'aspetto di un canto solo.
void main() {
  const desk = AppSettings(
    appearance: Appearance(look: AppLook.desk),
    projectorScreen: 'sala',
    projectorName: 'EPSON PJ',
  );
  const palco = ScreenItem(
    id: 'palco',
    name: 'Monitor palco',
    width: 1920,
    height: 1080,
    control: false,
  );
  const tablet = DeviceItem(
    id: 'b',
    name: 'Tablet palco',
    tablet: true,
    canCommand: false,
    connected: true,
    mirroring: true,
  );

  AppSettings again(FakeEngine engine) => AppSettings.fromMap(engine.saved);

  Future<FakeEngine> open(
    WidgetTester tester, {
    AppSettings settings = desk,
    FakeEngine? engine,
  }) async {
    final app = await tester.openApp(
      settings: settings,
      engine: engine,
      still: true,
      size: const Size(1440, 900),
    );
    tester.container
        .read(settingsPageProvider.notifier)
        .open(SettingsPage.outputs);
    tester.container.read(sectionProvider.notifier).goTo(Section.settings);
    await tester.pumpAndSettle();
    return app;
  }

  Finder row(String title) => find.descendant(
    of: find.byType(OutputsPage),
    matching: find.byWidgetPredicate((w) => w is ListRow && w.title == title),
  );

  Future<void> add(WidgetTester tester, String what) async {
    await tester.click(find.text('Aggiungi'));
    await tester.click(find.text(what));
  }

  testWidgets('un secondo schermo, con i suoi temi', (tester) async {
    final engine = FakeEngine()
      ..setProjector(
        ProjectorStatus.showing,
        screens: [...FakeEngine.twoScreens, palco],
      );
    await open(tester, engine: engine);
    expect(engine.screens, {Output.main: 'sala'});
    await add(tester, 'Su un altro schermo collegato al PC');
    // Prende il primo schermo libero.
    final second = again(engine).moreOutputs.single;
    expect((second.name, second.screen), ('TV 2', 'palco'));
    expect(engine.screens, {Output.main: 'sala', second.id: 'palco'});
    engine.setProjector(
      ProjectorStatus.showing,
      others: {second.id: ProjectorStatus.showing},
    );
    await tester.pumpAndSettle();
    expect(find.text('2 output accesi'), findsOneWidget);

    // Non si può prendere lo schermo di un altro, né quello della regia.
    await tester.tap(row('EPSON PJ'), warnIfMissed: false);
    await tester.tap(row('Schermo del PC'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(engine.screens[second.id], 'palco');

    await tester.click(tester.button('Cambia il tema dei canti'));
    expect(find.text('Tema dei canti su TV 2'), findsOneWidget);
    await tester.click(
      find.byWidgetPredicate((w) => w is OptionCard && w.title == 'Carta'),
    );
    await tester.click(find.text('Fatto'));
    expect(again(engine).moreOutputs.single.songs, 'carta');
    expect(again(engine).songTheme, 'classico', reason: 'TV 1 resta com’è');
    expect(engine.saved['slide_styles'], isNotEmpty, reason: 'al server serve');

    // Un nome suo, poi spento, poi eliminato.
    await tester.enterText(tester.field('Nome dell’output'), 'Palco');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pumpAndSettle();
    expect(row('Palco'), findsOneWidget);
    await tester.click(tester.button('Palco acceso'));
    expect(engine.screens, {Output.main: 'sala'});
    await tester.click(tester.button('Elimina Palco'));
    await tester.click(find.widgetWithText(AppButton, 'Elimina'));
    expect(again(engine).moreOutputs, isEmpty);
    expect(engine.saved['outputs'], isEmpty);
    expect(find.text('TV 1'), findsWidgets);
    expect(tester.button('Elimina TV 1'), findsNothing);
  });

  testWidgets('ogni output fa vedere la sua slide', (tester) async {
    const live = Output(
      id: 'live',
      name: 'Diretta',
      kind: OutputKind.web,
      key: 'chiave',
      songs: 'fascia',
      bible: 'fascia',
      own: false,
      rest: OutputRest.transparent,
    );
    final engine = FakeEngine()..setWeb({'chiave': 1});
    await open(
      tester,
      engine: engine,
      settings: desk.copyWith(moreOutputs: [live]),
    );
    engine.songThemes[1] = 'carta';
    await engine.showSong(1, 0);
    await tester.pumpAndSettle();
    List<String> shown() => [
      for (final slide in tester.widgetList<SlideView>(
        find.descendant(
          of: find.byType(OutputsNow),
          matching: find.byType(SlideView),
        ),
      ))
        slide.theme.id,
    ];
    // Sullo schermo vale il tema del canto, nella diretta si è scelto di no.
    expect(shown(), ['carta', 'fascia']);
    engine.setWeb({'chiave': 0});
    await tester.pumpAndSettle();
    expect(shown(), ['carta'], reason: 'nessuno guarda la pagina');
    expect(find.textContaining('nessuno la guarda'), findsOneWidget);
  });

  testWidgets('la pagina web: indirizzo, chiave e immagini', (tester) async {
    final engine = FakeEngine();
    await open(tester, engine: engine);
    await add(tester, 'In una pagina web');
    final page = again(engine).moreOutputs.single;
    expect(page.name, 'Diretta');
    expect(page.rest, OutputRest.transparent);
    expect(page.key, matches(r'^[0-9a-f]{20}$'));
    expect(engine.web.viewers.keys, [page.key]);
    expect(
      find.text('http://127.0.0.1:47490/live/${page.key}'),
      findsOneWidget,
    );
    expect(Output.newKey(), isNot(Output.newKey()));

    // La prima immagine, poi una per ogni cambio che si vede davvero.
    Future<int> frames() async {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();
      return engine.webFrames[page.key]?.length ?? 0;
    }

    expect(await frames(), 1);
    await engine.showSong(1, 0);
    await tester.pumpAndSettle();
    expect(await frames(), 2);
    tester.container
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(songsAsSlides: true));
    await tester.pumpAndSettle();
    expect(await frames(), 2);

    await tester.click(tester.button('Diretta acceso'));
    expect(engine.web.viewers, isEmpty);
  });

  testWidgets('NDI: si installa a parte, poi le slide partono da sole', (
    tester,
  ) async {
    final opened = <SystemPage>[];
    final engine = FakeEngine();
    await tester.openApp(
      settings: desk,
      engine: engine,
      still: true,
      size: const Size(1440, 900),
      openSystemPage: (page) async => opened.add(page),
    );
    tester.container
        .read(settingsPageProvider.notifier)
        .open(SettingsPage.outputs);
    tester.container.read(sectionProvider.notifier).goTo(Section.settings);
    await tester.pumpAndSettle();
    await add(tester, 'In rete con NDI®');
    final output = again(engine).moreOutputs.single;
    expect((output.name, output.kind), ('Diretta', OutputKind.ndi));
    expect(output.rest, OutputRest.transparent);
    expect(engine.ndiSources, {output.id: 'DefPresenter, Diretta'});
    expect(find.textContaining('NDI da installare'), findsOneWidget);
    await tester.click(find.text('Scarica NDI Runtime'));
    await tester.click(find.text('ndi.video'));
    expect(opened, [SystemPage.ndiRuntime, SystemPage.ndiSite]);

    Future<int> frames() async {
      // Il disegno finisce fuori dal tempo finto dei test.
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 400)),
      );
      await tester.pumpAndSettle();
      return engine.ndiFrames[output.id]?.length ?? 0;
    }

    expect(await frames(), 0, reason: 'non c’è nessuno a cui mandarle');
    engine.setNdi({output.id: 0});
    await tester.pumpAndSettle();
    expect(find.text('Manca NDI su questo PC'), findsNothing);
    expect(find.textContaining('NDI, nessuno lo guarda'), findsOneWidget);
    expect(await frames(), 1);
    await engine.showSong(1, 0);
    await tester.pumpAndSettle();
    expect(await frames(), 2);
    expect(engine.ndiFrames[output.id]!.last, hasLength(1920 * 1080 * 4));
    expect(engine.webFrames, isEmpty);

    engine.setNdi({output.id: 2});
    await tester.pumpAndSettle();
    expect(row('Diretta'), findsOneWidget);
    expect(find.textContaining('NDI, nessuno lo guarda'), findsNothing);
    engine.setNdi({});
    await tester.pumpAndSettle();
    expect(find.textContaining('NDI, non parte'), findsOneWidget);
    await tester.click(tester.button('Diretta acceso'));
    expect(engine.ndiSources, isEmpty);
    expect(find.textContaining('NDI, spento'), findsOneWidget);
  });

  testWidgets('un tablet compare da solo e ritrova le sue scelte', (
    tester,
  ) async {
    final engine = FakeEngine()
      ..remote = fakeRemote(enabled: true, devices: [tablet]);
    await open(tester, engine: engine, settings: desk.copyWith(remoteOn: true));
    expect(find.text('Telefoni e tablet'), findsOneWidget);
    await tester.click(row('Tablet palco'));
    expect(find.text('Lo stesso di TV 1'), findsOneWidget);
    expect(tester.button('Dimentica le scelte per Tablet palco'), findsNothing);
    expect(engine.saved['outputs'], isNull, reason: 'non si è scelto nulla');

    await tester.click(find.text('Lo stesso di TV 1'));
    await tester.click(find.text('Temi scelti per lui'));
    var saved = again(engine).moreOutputs.single;
    expect((saved.device, saved.follow), ('b', null));
    await tester.click(tester.button('Cambia il tema dei canti'));
    await tester.click(
      find.byWidgetPredicate((w) => w is OptionCard && w.title == 'Bambini'),
    );
    await tester.click(find.text('Fatto'));
    saved = again(engine).moreOutputs.single;
    expect(saved.songs, 'bambini');
    final settings = tester.container.read(settingsProvider);
    expect(themeOn(settings, saved, null).id, 'bambini');

    // Scollegato resta in elenco.
    engine.setRemoteState(fakeRemote(enabled: true));
    await tester.pumpAndSettle();
    expect(row('Tablet palco'), findsOneWidget);
    expect(find.textContaining('Scollegato'), findsWidgets);
    await tester.click(tester.button('Dimentica le scelte per Tablet palco'));
    await tester.click(find.widgetWithText(AppButton, 'Dimentica'));
    expect(row('Tablet palco'), findsNothing);
  });

  testWidgets('aggiungere un telefono spiega come si fa', (tester) async {
    final engine = await open(tester);
    await add(tester, 'Su un telefono o un tablet');
    expect(find.text('Consenti'), findsOneWidget);
    await tester.click(find.text('Consenti'));
    expect(engine.saved['remote_on'], 'yes');
    expect(find.text('3. Scegli Specchio'), findsOneWidget);
    await tester.click(find.text('Fatto'));
    expect(find.text('3. Scegli Specchio'), findsNothing);
  });

  testWidgets('se un secondo schermo si scollega dice quale', (tester) async {
    const second = Output(
      id: 'tv2',
      name: 'TV ingresso',
      kind: OutputKind.screen,
      screen: 'palco',
      songs: 'classico',
      bible: 'classico',
    );
    final engine = FakeEngine()
      ..setProjector(
        ProjectorStatus.showing,
        others: {'tv2': ProjectorStatus.showing},
      );
    await open(
      tester,
      engine: engine,
      settings: desk.copyWith(moreOutputs: [second]),
    );
    engine.setProjector(
      ProjectorStatus.showing,
      others: {'tv2': ProjectorStatus.disconnected},
    );
    await tester.pumpAndSettle();
    expect(find.text('TV ingresso: schermo scollegato'), findsWidgets);
  });

  test('gli output si rileggono, e chi aggiorna trova TV 1 com’era', () {
    final old = AppSettings.fromMap({
      'projector_screen': 'sala',
      'slide_style_songs': 'carta',
      'idle_screen': '{"free":true}',
    });
    expect(old.outputs, hasLength(1));
    expect(old.mainOutput.name, 'TV 1');
    expect((old.mainOutput.screen, old.mainOutput.songs), ('sala', 'carta'));
    expect(old.mainOutput.rest, OutputRest.free);
    expect(old.toMap()['outputs'], isEmpty);

    final changed = old
        .withOutput(old.mainOutput.copyWith(rest: OutputRest.black, own: false))
        .withOutput(
          const Output(
            id: 'm',
            name: 'Tablet',
            kind: OutputKind.mirror,
            device: 'b',
            follow: 'tolto',
            songs: 'carta',
            bible: 'classico',
          ),
        );
    final read = AppSettings.fromMap(changed.toMap());
    expect(read.outputs, changed.outputs);
    expect(read.mainOutput.rest, OutputRest.black);
    expect(read.output('tolto').id, Output.main);
    for (final wrong in ['7', '[7,{"id":"x"},{"kind":"web"}]', 'rotto']) {
      expect(AppSettings.fromMap({'outputs': wrong}).moreOutputs, isEmpty);
    }
  });

  group('aspetto di un canto solo', () {
    Future<FakeEngine> personalize(WidgetTester tester) async {
      final engine = await tester.openApp(
        settings: desk,
        still: true,
        size: const Size(1440, 900),
      );
      await tester.click(
        find.byWidgetPredicate(
          (w) => w is ListRow && w.title == 'Canto di esempio',
        ),
      );
      await tester.click(tester.block('Strofa 1'));
      await tester.click(find.text('Tema: Classico'));
      await tester.click(find.text('Personalizza solo questo canto…'));
      return engine;
    }

    ThemeDraft draft(WidgetTester tester) =>
        tester.container.read(themeEditorProvider)!;
    Finder slide(int i) => find.byWidgetPredicate(
      (w) =>
          w is OptionCard &&
          w.title == ['Strofa 1', 'Ritornello', 'Strofa 2'][i],
    );
    SlideTheme shown(WidgetTester tester) => tester
        .widget<SlideView>(
          find
              .descendant(
                of: find.byType(LivePreview, skipOffstage: false),
                matching: find.byType(SlideView, skipOffstage: false),
                skipOffstage: false,
              )
              .first,
        )
        .theme;

    testWidgets('tutte le slide, poi solo il ritornello', (tester) async {
      final engine = await personalize(tester);
      expect(find.text('Aspetto solo di questo canto'), findsNothing);
      expect(draft(tester).song!.title, 'Canto di esempio');
      final editor = tester.container.read(themeEditorProvider.notifier);
      void paint(Color ink) =>
          editor.changeElement(draft(tester).theme.words.copyWith(ink: ink));
      const yellow = Color(0xFFFFE08A);
      const pink = Color(0xFFFFC9AD);
      paint(yellow);
      await tester.pumpAndSettle();
      expect(engine.looks, isEmpty, reason: 'finché non si salva');

      await tester.click(slide(1).first);
      await tester.click(find.text('Solo «Ritornello»'));
      paint(pink);
      await tester.pumpAndSettle();
      expect(find.text('Diversa'), findsNWidgets(2), reason: 'torna due volte');
      // Cambiando le altre, il ritornello resta com'è.
      await tester.click(find.text('Tutte, tranne le diverse'));
      expect(draft(tester).slide, 0);
      paint(const Color(0xFF000000));
      await tester.pumpAndSettle();

      await tester.click(find.widgetWithText(AppButton, 'Salva'));
      final look = SongLook.parse(engine.looks.values.single)!;
      expect(look.theme!.words.ink, const Color(0xFF000000));
      expect(look.slides.values.single.words.ink, pink);

      // A schermo segue la slide, e nel canto si vede com'è.
      await tester.click(tester.button('Torna al canto'));
      expect(tester.container.read(sectionProvider), Section.songs);
      expect(find.text('Aspetto solo suo'), findsOneWidget);
      expect(shown(tester).words.ink, const Color(0xFF000000));
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(shown(tester).words.ink, pink);

      // Si può tornare come gli altri.
      await tester.click(find.text('Aspetto solo suo'));
      await tester.click(find.text('Come gli altri canti'));
      await tester.click(
        find.byWidgetPredicate(
          (w) => w is AppButton && w.primary && w.label == 'Togli',
        ),
      );
      expect(engine.looks, isEmpty);
      expect(shown(tester), SlideTheme.classic);
    });

    testWidgets('uscendo senza salvare lo chiede', (tester) async {
      final engine = await personalize(tester);
      tester.container
          .read(themeEditorProvider.notifier)
          .changeElement(draft(tester).theme.words.copyWith(shadow: true));
      await tester.pumpAndSettle();
      tester.container.read(sectionProvider.notifier).goTo(Section.themes);
      await tester.pumpAndSettle();
      expect(
        find.text('Salvare le modifiche a «Canto di esempio»?'),
        findsOneWidget,
      );
      await tester.click(find.widgetWithText(AppButton, 'Salva').last);
      expect(engine.looks, hasLength(1));
      expect(draft(tester).song, isNull, reason: 'ora si modificano i temi');
    });

    test('un aspetto che non si capisce vale come se non ci fosse', () {
      for (final wrong in [null, 'rotto', '7', '[]']) {
        expect(SongLook.parse(wrong), isNull);
      }
      final look = SongLook.parse(
        jsonEncode({
          'slides': [
            {'text': 'uno', 'theme': SlideTheme.samples[2]},
            {'text': 'due', 'theme': 7},
            7,
          ],
        }),
      )!;
      expect(look.slides.keys, ['uno']);
      expect(SongLook.parse(look.text), look);
      final style = SongStyle(SlideTheme.classic, look);
      expect(style.of('uno').id, 'carta');
      expect(style.of('altro'), SlideTheme.classic);
      expect(const SongLook().text, isNull);
    });
  });

  testWidgets('un’immagine trasparente della slide, senza finestra', (
    tester,
  ) async {
    await tester.pumpWidget(const SizedBox());
    final clear = SlideTheme.samples
        .firstWhere((t) => t.name == 'Fascia in basso')
        .copyWith(background: SlideBackground.none);
    final pixels = await tester.runAsync(() async {
      final png = await pictureOf(
        SlideView(SlideContent.sample, theme: clear, transparent: true),
        folder: '',
      );
      final codec = await ui.instantiateImageCodec(png!);
      final image = (await codec.getNextFrame()).image;
      expect((image.width, image.height), (1920, 1080));
      return image.toByteData();
    });
    // Gli stessi pixel, come li vuole NDI: i colori non sono moltiplicati.
    final raw = await tester.runAsync(
      () => pictureOf(
        SlideView(SlideContent.sample, theme: clear, transparent: true),
        folder: '',
        format: PictureFormat.pixels,
      ),
    );
    expect(raw, hasLength(1920 * 1080 * 4));
    expect(raw![(960 * 1920 + 1700) * 4 + 3], closeTo(166, 2));
    expect(raw[3], 0);
    int alpha(int x, int y) => pixels!.getUint8((y * 1920 + x) * 4 + 3);
    expect(alpha(4, 4), 0, reason: 'dietro si vede la telecamera');
    expect(alpha(1700, 960), closeTo(166, 2), reason: 'la fascia, al 65%');
  });
}
