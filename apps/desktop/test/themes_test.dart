import 'dart:convert';
import 'dart:io';

import 'package:defpresenter_desktop/src/state/look.dart';
import 'package:defpresenter_desktop/src/state/navigation.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:defpresenter_desktop/src/state/theme_editor.dart';
import 'package:defpresenter_desktop/src/themes/theme_board.dart';
import 'package:defpresenter_desktop/src/themes/theme_editor_view.dart';
import 'package:defpresenter_desktop/src/themes/theme_gallery.dart';
import 'package:defpresenter_desktop/src/widgets/live_preview.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

/// I temi: l'editor, e a chi si danno. Nei due aspetti.
void main() {
  AppSettings settings(AppLook look) =>
      AppSettings(appearance: Appearance(look: look));

  Future<FakeEngine> full() async {
    final engine = FakeEngine();
    await engine.fillCategories();
    return engine;
  }

  ThemeDraft draft(WidgetTester tester) =>
      tester.container.read(themeEditorProvider)!;
  SlideElement element(WidgetTester tester, ElementKind kind) =>
      draft(tester).theme.elements.firstWhere((e) => e.kind == kind);

  List<SlideTheme> saved(FakeEngine engine) => [
    for (final json in jsonDecode(engine.saved['slide_styles']!) as List)
      SlideTheme.parse(json)!,
  ];

  /// Il tema della slide in alto a destra, com'è sul proiettore.
  String shown(WidgetTester tester) => tester
      .widget<SlideView>(
        find
            .descendant(
              of: find.byType(LivePreview),
              matching: find.byType(SlideView),
            )
            .first,
      )
      .theme
      .id;

  Future<void> openThemes(WidgetTester tester, AppLook look) async {
    if (look == AppLook.desk) {
      tester.container.read(sectionProvider.notifier).goTo(Section.themes);
      await tester.pumpAndSettle();
    } else {
      await tester.click(tester.button('Apri le impostazioni'));
      await tester.click(find.widgetWithText(NavItem, 'Temi'));
    }
  }

  Finder card(String title) =>
      find.byWidgetPredicate((w) => w is OptionCard && w.title == title);

  /// Un punto della slide nell'editor, in percento.
  Offset at(WidgetTester tester, double x, double y) {
    final board = tester.getRect(
      find.descendant(
        of: find.byType(ThemeBoard),
        matching: find.byType(SlideView),
      ),
    );
    return board.topLeft +
        Offset(board.width * x / 100, board.height * y / 100);
  }

  Future<void> drag(WidgetTester tester, Offset from, Offset to) async {
    final mouse = await tester.startGesture(
      from,
      kind: PointerDeviceKind.mouse,
    );
    for (var i = 1; i <= 8; i++) {
      await mouse.moveTo(Offset.lerp(from, to, i / 8)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await mouse.up();
    await tester.pumpAndSettle();
  }

  Future<void> shortcut(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  for (final look in AppLook.values) {
    final desk = look == AppLook.desk;
    group(look.label, () {
      Future<FakeEngine> open(WidgetTester tester, {String? theme}) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
          still: true,
          size: const Size(1400, 860),
        );
        await openThemes(tester, look);
        if (theme != null) await tester.click(card(theme));
        return engine;
      }

      Future<void> save(WidgetTester tester) =>
          tester.click(find.widgetWithText(AppButton, 'Salva'));

      /// Una voce di uno dei tre menu di ciò che si può aggiungere.
      Future<void> add(WidgetTester tester, String menu, String what) async {
        await tester.click(find.widgetWithText(NavItem, menu));
        await tester.click(find.widgetWithText(MenuRow, what));
      }

      testWidgets('un tema nuovo con un testo, spostato e salvato', (
        tester,
      ) async {
        final engine = await open(tester);
        await tester.click(desk ? find.text('Nuovo') : card('Crea un tema'));
        expect(find.byType(ThemeEditorView), findsOneWidget);
        expect(draft(tester).theme.name, 'Il mio tema');
        await tester.enterText(tester.field('Nome del tema'), 'Domenica');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();

        await add(tester, 'Testo', 'Testo libero');
        expect(draft(tester).element!.kind, ElementKind.free);
        await tester.enterText(tester.field('Testo'), 'Benvenuti');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        // È nato al centro, 25-75 × 44-56: lo si porta più in alto.
        await drag(tester, at(tester, 50, 50), at(tester, 43, 27));
        final text = element(tester, ElementKind.free);
        expect(text.text, 'Benvenuti');
        expect(text.x, closeTo(18, 0.6));
        expect(text.y, closeTo(21, 0.6));

        await save(tester);
        final mine = saved(engine).last;
        expect(mine.name, 'Domenica');
        expect(mine.elements.last, text);
        expect(saved(engine), hasLength(SlideTheme.samples.length + 1));
        expect(engine.saved['slide_style_songs'], isNull);
        expect(engine.commands, isEmpty, reason: 'nulla va a schermo');
      });

      testWidgets('si aggancia al centro, e tirando un lato si allarga', (
        tester,
      ) async {
        await open(tester, theme: 'Fascia in basso');
        // Le parole stanno a 5-95 × 56-93.
        await drag(tester, at(tester, 20, 70), at(tester, 26, 47));
        var words = element(tester, ElementKind.words);
        expect(words.x, closeTo(11, 0.6));
        await drag(tester, at(tester, 40, 55), at(tester, 34.6, 56));
        words = element(tester, ElementKind.words);
        expect(words.x, closeTo(5, 0.001), reason: 'al centro in larghezza');

        final right = words.x + words.w;
        final middle = words.y + words.h / 2;
        await drag(
          tester,
          at(tester, right, middle),
          at(tester, right - 30, middle),
        );
        final narrow = element(tester, ElementKind.words);
        expect(narrow.w, closeTo(words.w - 30, 0.6));
        expect(narrow.x, words.x);
        await drag(
          tester,
          at(tester, narrow.x, middle),
          at(tester, narrow.x + 90, middle),
        );
        expect(
          element(tester, ElementKind.words).w,
          SlideElement.leastWidth,
          reason: 'non sparisce',
        );
      });

      testWidgets('annulla, rifai e tasti', (tester) async {
        final engine = await open(tester, theme: 'Carta');
        final before = draft(tester).theme;
        await tester.tapAt(at(tester, 50, 11));
        await tester.pumpAndSettle();
        expect(draft(tester).element!.kind, ElementKind.title);
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pumpAndSettle();
        expect(element(tester, ElementKind.title).x, 10.5);
        await shortcut(tester, LogicalKeyboardKey.keyD);
        expect(draft(tester).theme.elements, hasLength(4));
        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await tester.pumpAndSettle();
        expect(draft(tester).theme.elements, hasLength(3));
        for (var i = 0; i < 3; i++) {
          await shortcut(tester, LogicalKeyboardKey.keyZ);
        }
        expect(draft(tester).theme, before);
        await shortcut(tester, LogicalKeyboardKey.keyY);
        expect(element(tester, ElementKind.title).x, 10.5);

        // Le parole non si tolgono e non si duplicano.
        await tester.tapAt(at(tester, 50, 55));
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.delete);
        await shortcut(tester, LogicalKeyboardKey.keyD);
        expect(draft(tester).theme.elements, hasLength(3));
        // Bloccato non si muove.
        await tester.click(tester.button('Blocca'));
        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await drag(tester, at(tester, 50, 55), at(tester, 60, 65));
        expect(element(tester, ElementKind.words).y, before.words.y);
        // Esc lascia l'elemento, non tocca lo schermo.
        await engine.showSong(1, 0);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(draft(tester).selected, isNull);
        expect(engine.state.live, isNotNull);
      });

      testWidgets('un cursore trascinato è una modifica sola', (tester) async {
        final engine = await open(tester, theme: 'Carta');
        final slider = find.byWidgetPredicate(
          (w) => w is AppSlider && w.semanticLabel == 'Grandezza',
        );
        final mouse = await tester.startGesture(tester.getCenter(slider));
        for (var i = 0; i < 4; i++) {
          await mouse.moveBy(const Offset(12, 0));
          await tester.pump();
        }
        expect(engine.saved, isNot(contains('slide_styles')));
        await mouse.up();
        await tester.pumpAndSettle();
        expect(draft(tester).past, hasLength(1));
        expect(engine.saved, isNot(contains('slide_styles')));
        await save(tester);
        expect(saved(engine)[2].words.size, greaterThan(5.4));
      });

      testWidgets('QR, conto alla rovescia e livelli', (tester) async {
        await open(tester, theme: 'Carta');
        await add(tester, 'Altro', 'Codice QR');
        await tester.enterText(
          tester.field('Indirizzo o testo'),
          'https://example.org',
        );
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        final qr = element(tester, ElementKind.qr);
        expect(QrCode.unpack(qr.code), hasLength(21 * 21));
        await tester.enterText(tester.field('Indirizzo o testo'), 'x' * 1001);
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.text('È troppo lungo per un QR'), findsOneWidget);
        expect(element(tester, ElementKind.qr), qr);

        await add(tester, 'Altro', 'Conto alla rovescia');
        await tester.enterText(tester.field('Fino alle'), 'presto');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.text('Scrivi un’ora, come 10:30'), findsOneWidget);
        await tester.enterText(tester.field('Fino alle'), '18:45');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(element(tester, ElementKind.count).text, '18:45');

        await tester.click(tester.button('Nascondi: Codice QR'));
        expect(element(tester, ElementKind.qr).hidden, isTrue);
        // Un numero scritto a mano.
        await tester.click(find.widgetWithText(ListRow, 'Strofa o versetto'));
        final x = tester.field('Da sinistra');
        await tester.ensureVisible(x);
        await tester.enterText(x, '12,5');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(element(tester, ElementKind.words).x, 12.5);
      });

      testWidgets('per chi vale: canti, Bibbia e categorie', (tester) async {
        final engine = await open(tester, theme: 'Notte di stelle');
        await tester.click(find.text('Usa per…'));
        Finder toggle(String name) => find.widgetWithText(CategoryChip, name);
        await tester.click(toggle('Natale'));
        await tester.click(toggle('La Bibbia'));
        expect(engine.categoryThemes, {3: 'stelle'});
        expect(engine.saved['slide_style_bible'], 'stelle');
        expect(saved(engine), SlideTheme.samples);
        await tester.click(toggle('La Bibbia'));
        expect(engine.saved['slide_style_bible'], 'classico');
        await tester.tapAt(const Offset(4, 400));
        await tester.pumpAndSettle();
        expect(find.text('Per: Natale'), findsOneWidget);
        expect(tester.container.read(themeUseProvider('stelle')), 'Natale');

        // Eliminandolo, la categoria torna al tema solito.
        await tester.click(tester.button('Altre azioni sul tema'));
        await tester.click(find.text('Elimina il tema…'));
        await tester.click(find.text('Elimina'));
        expect(engine.categoryThemes, isEmpty);
        expect(card('Notte di stelle'), findsNothing);
        expect(saved(engine).map((t) => t.id), isNot(contains('stelle')));
      });

      testWidgets('il tema di un canto si vede subito sullo schermo', (
        tester,
      ) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
          still: true,
          size: const Size(1400, 860),
        );
        Finder row(String title) => find
            .byWidgetPredicate((w) => w is ListRow && w.title == title)
            .first;
        await tester.click(row('Canto di Natale'));
        await tester.click(tester.block('Ritornello').first);
        expect(shown(tester), 'classico');

        // Dalla categoria, con il clic destro.
        await tester.tap(
          find
                  .widgetWithText(NavItem, 'Natale')
                  .hitTestable()
                  .evaluate()
                  .isEmpty
              ? row('Canto di Natale')
              : find.widgetWithText(NavItem, 'Natale'),
          buttons: kSecondaryButton,
        );
        await tester.pumpAndSettle();
        await tester.click(find.text('Tema…'));
        if (find.text('Tema di «Natale»').evaluate().isEmpty) {
          // Nel Classico con un canto aperto le categorie sono in un menu.
          expect(find.text('Tema di «Canto di Natale»'), findsOneWidget);
          await tester.click(find.text('Fatto'));
          await tester.container.read(lookProvider).useForCategory(3, 'carta');
          await tester.pumpAndSettle();
        } else {
          await tester.click(card('Carta'));
          await tester.click(find.text('Fatto'));
        }
        expect(shown(tester), 'carta');

        // Il canto ne sceglie uno suo, poi torna a quello della categoria.
        await tester.click(find.text('Tema: Carta'));
        if (desk) await tester.click(find.text('Un altro tema…'));
        expect(card('Come «Natale»'), findsOneWidget);
        await tester.click(card('Bambini'));
        expect(engine.songThemes, {7: 'bambini'});
        expect(shown(tester), 'bambini');
        await tester.click(card('Come «Natale»'));
        expect(engine.songThemes, isEmpty);
        expect(shown(tester), 'carta');

        // Da qui si apre l'editor con il tema giusto.
        await tester.click(find.text('Modifica questo tema'));
        expect(draft(tester).theme.id, 'carta');
        expect(find.byType(ThemeEditorView), findsOneWidget);
      });

      testWidgets('ci sta anche in una finestra piccola', (tester) async {
        for (final size in const [Size(640, 520), Size(900, 600)]) {
          await tester.openApp(
            settings: settings(look),
            engine: await full(),
            still: true,
            size: size,
          );
          tester.container
              .read(themeEditorProvider.notifier)
              .show(SlideTheme.samples[1]);
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull, reason: '$size');
          for (final tab in ['Proprietà', 'Aggiungi e livelli']) {
            if (find.text(tab).evaluate().isEmpty) continue;
            await tester.click(find.text(tab));
            expect(tester.takeException(), isNull, reason: '$size $tab');
          }
        }
      });
    });
  }

  testWidgets('Classico: chiudere senza salvare lo chiede', (tester) async {
    final engine = await tester.openApp(still: true);
    await openThemes(tester, AppLook.classic);
    await tester.click(card('Colline'));
    await tester.click(tester.button('In alto'));
    await tester.click(tester.button('Chiudi'));
    expect(find.text('Salvare le modifiche a «Colline»?'), findsOneWidget);
    await tester.click(find.text('Annulla'));
    expect(find.byType(ThemeEditorView), findsOneWidget);
    await tester.click(tester.button('Chiudi'));
    await tester.click(find.text('Non salvare'));
    expect(find.byType(ThemeEditorView), findsNothing);
    expect(engine.saved, isNot(contains('slide_styles')));
    // Senza modifiche si chiude e basta.
    await tester.click(card('Colline'));
    await tester.click(tester.button('Chiudi'));
    expect(find.byType(ThemeEditorView), findsNothing);
  });

  testWidgets('da scrivania i tasti che non servono all’editor vanno allo '
      'schermo', (tester) async {
    final engine = await tester.openApp(
      settings: settings(AppLook.desk),
      still: true,
    );
    await engine.showSong(1, 0);
    await openThemes(tester, AppLook.desk);
    await tester.click(tester.button('Togli dallo schermo'));
    expect(engine.state.live, isNull);
    await engine.showSong(1, 0);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(engine.state.live, isNotNull, reason: 'lascia l’elemento');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(engine.state.live, isNull);
  });

  testWidgets('cambiando aspetto l’editor si chiude', (tester) async {
    await tester.openApp(settings: settings(AppLook.desk), still: true);
    await openThemes(tester, AppLook.desk);
    tester.container.read(sectionProvider.notifier).goTo(Section.settings);
    await tester.pumpAndSettle();
    await tester.click(find.widgetWithText(NavItem, 'Aspetto'));
    await tester.click(find.text('Classico'));
    expect(tester.container.read(themeEditorProvider), isNull);
    expect(find.byType(ThemeEditorView), findsNothing);
  });

  testWidgets('i file di un’immagine tolta restano finché si può annullare', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('defpresenter');
    addTearDown(() {
      try {
        folder.deleteSync(recursive: true);
      } on FileSystemException {
        // Un'anteprima può avere ancora il file aperto.
      }
    });
    final logo = File('${folder.path}/logo.png')
      ..writeAsBytesSync(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
          'WjR9awAAAABJRU5ErkJggg==',
        ),
      );
    await tester.openApp(
      settings: settings(AppLook.desk),
      still: true,
      folder: folder.path,
      pickImage: () async => logo.path,
    );
    await openThemes(tester, AppLook.desk);
    final editor = tester.container.read(themeEditorProvider.notifier)
      ..add(ElementKind.image);
    await tester.runAsync(() => editor.pickFile(draft(tester).element!));
    await tester.pumpAndSettle();
    final name = draft(tester).element!.image!;
    final copy = File('${folder.path}/$name');
    expect(copy.existsSync(), isTrue);
    editor.remove();
    await tester.runAsync(tester.container.read(lookProvider).clean);
    expect(copy.existsSync(), isTrue);
    editor.close();
    await tester.runAsync(() async {
      for (var i = 0; i < 50 && copy.existsSync(); i++) {
        await tester.container.read(lookProvider).clean();
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    });
    expect(copy.existsSync(), isFalse);
  });

  test('i temi si rileggono dalle impostazioni, anche quelli della 0.3', () {
    final old = AppSettings.fromMap({
      'slide_styles': jsonEncode([
        {'id': 'classico', 'name': 'Classico'},
        {'id': 'mio', 'name': 'Mio', 'font': 'serif', 'size': 80},
      ]),
      'slide_style_songs': 'mio',
    });
    final theme = themeOf(old, null);
    expect(theme.name, 'Mio');
    expect(theme.words.font, SlideFont.serif);
    expect(themeOf(old, null, bible: true), SlideTheme.classic);
    expect(themeOf(old, 'tolto').id, 'mio', reason: 'quello non c’è più');
    final again = AppSettings.fromMap(old.toMap());
    expect(again.slideThemes, old.slideThemes);
  });
}
