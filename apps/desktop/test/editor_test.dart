import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

void main() {
  Future<void> write(WidgetTester tester, String field, String text) async {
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
    expect(find.text('Canto nuovo').hitTestable(), findsNWidgets(2));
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
    expect(find.text('Canto di esempio (copia)'), findsNWidgets(2));

    await tester.click(find.text('Canto di esempio').first);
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
    expect(find.text('Il primo').hitTestable(), findsNWidgets(2));
  });
}
