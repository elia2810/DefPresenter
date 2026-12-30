import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

void main() {
  Future<void> write(WidgetTester tester, String field, String text) async {
    // Tutto il testo insieme sta dietro al suo selettore.
    if (field == 'Testo' && tester.any(find.text('Strofe'))) {
      await tester.click(find.text('Testo intero'));
    }
    await tester.enterText(tester.field(field), text);
    await tester.pumpAndSettle();
  }

  AppButton appButton(WidgetTester tester, String label) =>
      tester.widget(find.widgetWithText(AppButton, label).hitTestable());

  testWidgets('un canto nuovo: anteprima mentre si scrive, poi si apre', (
    tester,
  ) async {
    final engine = await tester.openApp();
    await tester.click(tester.button('Aggiungi un canto'));
    await tester.click(find.text('Scrivi un canto'));
    expect(find.text('Nuovo canto'), findsOneWidget);
    expect(find.text('Ancora nessuna slide'), findsOneWidget);
    expect(appButton(tester, 'Salva').onTap, isNull);

    await write(tester, 'Testo', '[Strofa 1]\nuna riga\n\nseconda slide');
    expect(find.text('2 slide'), findsOneWidget);
    expect(find.byType(SlideView), findsNWidgets(3), reason: 'e la barra');
    expect(find.text('Testo piccolo, meglio dividerla'), findsNothing);
    await write(tester, 'Testo', List.filled(14, 'una riga').join('\n'));
    expect(find.text('Testo piccolo, meglio dividerla'), findsOneWidget);

    expect(appButton(tester, 'Salva').onTap, isNull, reason: 'manca il titolo');
    await write(tester, 'Titolo', ' Canto nuovo ');
    await tester.click(find.text('Salva'));
    expect(find.text('Nuovo canto').hitTestable(), findsNothing);
    expect(find.text('Canto nuovo').hitTestable(), findsOneWidget);
    expect(await engine.songCount(), 9);
  });

  testWidgets('mentre si scrive i tasti della regia non fanno nulla', (
    tester,
  ) async {
    final engine = await tester.openApp();
    await tester.click(find.text('Canto di esempio'));
    await tester.click(tester.button('Altre azioni sul canto'));
    await tester.click(find.text('Modifica'));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    // Anche fuori dai campi: il canto aperto non si vede.
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(engine.commands, isEmpty);
    expect(find.text('Modifica canto'), findsOneWidget);
  });

  testWidgets('Annulla chiede conferma solo se si perde qualcosa', (
    tester,
  ) async {
    final engine = await tester.openApp();
    await tester.click(find.text('Canto di esempio'));
    Future<void> edit() async {
      await tester.click(tester.button('Altre azioni sul canto'));
      await tester.click(find.text('Modifica'));
    }

    await edit();
    await tester.click(find.text('Annulla').hitTestable());
    expect(find.text('Modifica canto').hitTestable(), findsNothing);

    await edit();
    await write(tester, 'Titolo', 'Altro');
    await tester.click(find.text('Annulla').hitTestable());
    expect(find.text('Buttare le modifiche?'), findsOneWidget);
    await tester.click(find.text('Butta'));
    expect(find.text('Modifica canto').hitTestable(), findsNothing);
    expect((await engine.song(5))!.title, 'Canto di esempio');

    // La volta dopo si riparte dal canto salvato.
    await edit();
    expect(find.text('Altro'), findsNothing);
  });

  group('strofe', () {
    List<String> labels(WidgetTester tester) => [
      for (final tag in tester.widgetList<VerseTag>(find.byType(VerseTag)))
        tag.label,
    ];
    Finder words(int index) => find.descendant(
      of: find.byWidgetPredicate((w) => w is AppField && w.grows).at(index),
      matching: find.byType(TextField),
    );
    TextEditingController controller(WidgetTester tester, int index) =>
        tester.widget<TextField>(words(index)).controller!;
    Future<void> type(WidgetTester tester, int index, String text) async {
      await tester.ensureVisible(words(index));
      await tester.enterText(words(index), text);
      await tester.pumpAndSettle();
    }

    Future<void> choose(WidgetTester tester, int index, String kind) async {
      await tester.ensureVisible(find.byType(VerseTag).at(index));
      await tester.pumpAndSettle();
      await tester.click(find.byType(VerseTag).at(index));
      await tester.click(find.widgetWithText(MenuRow, kind));
    }

    Future<FakeEngine> create(WidgetTester tester, AppLook look) async {
      final engine = await tester.openApp(
        settings: AppSettings(appearance: Appearance(look: look)),
      );
      await tester.click(tester.button('Aggiungi un canto'));
      await tester.click(find.text('Scrivi un canto'));
      await write(tester, 'Titolo', 'Canto nuovo');
      return engine;
    }

    for (final look in AppLook.values) {
      testWidgets('si scrive e si dice che cos’è, ${look.mode.label}', (
        tester,
      ) async {
        final engine = await create(tester, look);
        expect(labels(tester), ['Strofa 1']);

        // Invio due volte comincia la prossima, con il cursore già lì.
        await type(tester, 0, 'uno\n\n');
        expect(labels(tester), ['Strofa 1', 'Strofa 2']);
        expect(controller(tester, 0).text, 'uno');
        expect(tester.widget<TextField>(words(1)).focusNode!.hasFocus, isTrue);
        await type(tester, 1, 'rit');
        await choose(tester, 1, 'Ritornello');
        expect(labels(tester), ['Strofa 1', 'Ritornello']);

        await tester.click(tester.button('Aggiungi: Strofa'));
        await type(tester, 2, 'due');
        await tester.click(tester.button('Aggiungi: Ripeti il ritornello'));
        await tester.click(find.text('Salva'));
        expect(
          (await engine.song(9))!.text,
          '[Strofa 1]\nuno\n\n[Ritornello]\nrit\n\n'
          '[Strofa 2]\ndue\n\n[Ritornello]\nrit',
        );
      });
    }

    testWidgets('incollando tutto si dividono da sole', (tester) async {
      await create(tester, AppLook.simple);
      await type(tester, 0, 'uno\n\nrit\n\ndue\n\nrit');
      expect(labels(tester), [
        'Strofa 1',
        'Ritornello',
        'Strofa 2',
        'Ritornello',
      ]);
      // Le parti uguali sono la stessa: cambiano nome insieme.
      await choose(tester, 1, 'Bridge');
      expect(labels(tester), ['Strofa 1', 'Bridge', 'Strofa 2', 'Bridge']);
    });

    testWidgets('un nome a piacere, e quello tra parentesi quadre', (
      tester,
    ) async {
      final engine = await create(tester, AppLook.simple);
      await type(tester, 0, '[Finale]\nciao');
      expect(labels(tester), ['Finale']);
      expect(controller(tester, 0).text, 'ciao');

      await tester.click(find.byType(VerseTag));
      await tester.enterText(tester.field('Un altro nome'), 'Tutti insieme');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pumpAndSettle();
      expect(labels(tester), ['Tutti insieme']);
      await tester.click(find.text('Salva'));
      expect((await engine.song(9))!.text, '[Tutti insieme]\nciao');
    });

    testWidgets('Cancella all’inizio riunisce, i pulsanti spostano', (
      tester,
    ) async {
      await create(tester, AppLook.desk);
      await type(tester, 0, 'uno\n\ndue\n\ntre');
      await tester.click(tester.button('Sposta su: Strofa 3'));
      expect(controller(tester, 1).text, 'tre');
      await tester.click(tester.button('Togli: Strofa 3'));
      expect(labels(tester), ['Strofa 1', 'Strofa 2']);

      await tester.showKeyboard(words(1));
      controller(tester, 1).selection = const TextSelection.collapsed(
        offset: 0,
      );
      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pumpAndSettle();
      expect(labels(tester), ['Strofa 1']);
      expect(controller(tester, 0).text, 'uno\ntre');
      expect(controller(tester, 0).selection.baseOffset, 4);
    });

    testWidgets('dal testo intero si torna con gli stessi nomi', (
      tester,
    ) async {
      final engine = await tester.openApp();
      await tester.click(find.text('Canto di esempio'));
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();
      final before = labels(tester);
      await tester.click(find.text('Testo intero'));
      expect(
        tester.widget<TextField>(tester.field('Testo')).controller!.text,
        isNot(contains('[')),
      );
      await tester.click(find.text('Strofe'));
      expect(labels(tester), before);
      // Non è cambiato niente: si esce senza domande.
      await tester.click(find.text('Annulla').hitTestable());
      expect(find.text('Buttare le modifiche?'), findsNothing);
      expect(find.text('Modifica canto').hitTestable(), findsNothing);
      expect(engine.commands, isEmpty);
    });
  });

  testWidgets('modificare un canto a schermo non cambia lo schermo', (
    tester,
  ) async {
    final engine = await tester.openApp();
    await tester.click(find.text('Canto di esempio'));
    await tester.click(tester.block('Strofa 1'));
    final shown = engine.state.live!.slides.first.text;

    await tester.click(tester.button('Altre azioni sul canto'));
    await tester.click(find.text('Modifica'));
    await write(tester, 'Testo', '[Strofa 1]\ntesto nuovo');
    await tester.click(find.text('Salva'));
    expect(engine.state.live!.slides.first.text, shown);
    expect(find.textContaining('resta la versione di prima'), findsOneWidget);
    // Il blocco nuovo non è quello a schermo: cliccandolo si proietta.
    expect(find.text('In proiezione'), findsNothing);
    await tester.click(find.text('testo nuovo'));
    expect(engine.commands.last, 'song 5 0');
    expect(find.text('In proiezione'), findsOneWidget);
  });

  testWidgets('se il salvataggio fallisce non si perde il testo', (
    tester,
  ) async {
    final engine = await tester.openApp();
    await tester.click(tester.button('Aggiungi un canto'));
    await tester.click(find.text('Scrivi un canto'));
    await write(tester, 'Titolo', 'Titolo');
    await write(tester, 'Testo', 'testo importante');
    engine.failure = 'Il disco è pieno';
    await tester.click(find.text('Salva'));
    expect(find.text('Non riesco a salvare il canto'), findsOneWidget);
    expect(find.text('Il disco è pieno'), findsOneWidget);
    expect(find.text('testo importante'), findsWidgets);
    await tester.click(find.text('Salva'));
    expect(await engine.songCount(), 9);
  });

  testWidgets('duplica ed elimina, con conferma', (tester) async {
    final engine = await tester.openApp();
    await tester.click(find.text('Canto di esempio'));
    await tester.click(tester.block('Strofa 1'));
    await tester.click(tester.button('Altre azioni sul canto'));
    await tester.click(find.text('Duplica'));
    expect(find.text('Canto di esempio (copia)'), findsWidgets);

    await tester.click(tester.button('Chiudi il canto'));
    await tester.openSong('Canto di esempio');
    await tester.click(tester.button('Altre azioni sul canto'));
    await tester.click(find.text('Elimina…'));
    expect(find.textContaining('finché non lo togli'), findsOneWidget);
    await tester.click(find.text('Annulla').hitTestable());
    expect(await engine.songCount(), 9);

    await tester.click(tester.button('Altre azioni sul canto'));
    await tester.click(find.text('Elimina…'));
    await tester.click(find.text('Elimina'));
    expect(await engine.songCount(), 8);
    expect(tester.block('Strofa 2').hitTestable(), findsNothing);
    expect(engine.state.live, isNotNull, reason: 'la proiezione continua');
  });

  testWidgets('in una finestra piccola resta solo il testo', (tester) async {
    await tester.openApp(size: const Size(640, 520));
    await tester.click(tester.button('Aggiungi un canto'));
    await tester.click(find.text('Scrivi un canto'));
    await write(tester, 'Testo', 'uno\n\ndue');
    expect(find.text('2 slide').hitTestable(), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('la prima volta non c’è nessun canto', (tester) async {
    await tester.openApp(engine: FakeEngine(songs: []));
    expect(find.text('Ancora nessun canto'), findsOneWidget);
    await tester.click(find.text('Scrivi un canto'));
    await write(tester, 'Titolo', 'Il primo');
    await tester.click(find.text('Salva'));
    expect(find.text('Ancora nessun canto').hitTestable(), findsNothing);
    expect(find.text('Il primo').hitTestable(), findsOneWidget);
  });
}
