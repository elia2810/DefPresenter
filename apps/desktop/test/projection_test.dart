import 'package:defpresenter_desktop/src/state/songs.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

void main() {
  Future<void> key(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyEvent(key);
    await tester.pumpAndSettle();
  }

  testWidgets('dal canto allo schermo, e indietro', (tester) async {
    final engine = await tester.openApp();
    expect(find.text('Niente in presentazione'), findsOneWidget);
    expect(tester.button('Proietta, Niente di aperto'), findsOneWidget);

    await tester.click(find.text('Canto di esempio'));
    expect(tester.button('Proietta, Strofa 1'), findsOneWidget);
    await tester.click(tester.block('Ritornello').first);
    expect(engine.commands, ['song 5 1']);
    expect(find.text('In proiezione'), findsOneWidget);
    expect(find.text('Niente in presentazione'), findsNothing);

    await tester.click(tester.button('Avanti, Strofa 2'));
    expect(engine.state.live!.index, 2);
    await tester.click(tester.button('Indietro'));
    expect(engine.state.live!.index, 1);

    await tester.click(find.text('Nero'));
    expect(engine.state.black, isTrue);
    expect(find.text('Schermo nero'), findsNWidgets(2));

    await tester.click(find.text('Togli'));
    expect(engine.state.live, isNull);
    expect(find.text('Niente in presentazione'), findsOneWidget);
  });

  testWidgets('un altro clic sul blocco a schermo lo toglie', (tester) async {
    final engine = await tester.openApp();
    await tester.click(find.text('Canto di esempio'));
    await tester.click(tester.block('Strofa 1'));
    await tester.click(tester.block('Strofa 1').first);
    expect(engine.commands, ['song 5 0', 'clear']);
  });

  testWidgets('guardare altro non cambia lo schermo', (tester) async {
    final engine = await tester.openApp();
    await tester.click(find.text('Canto di esempio'));
    await tester.click(tester.block('Strofa 2'));

    await tester.click(tester.button('Chiudi il canto'));
    await tester.click(find.text('Canto di lode'));
    await tester.click(tester.button('Chiudi il canto'));
    await tester.goTo('Bibbia');
    await tester.click(tester.button('Giovanni'));
    await tester.click(tester.button('Capitolo 3'));
    expect(engine.commands, ['song 5 2']);
    expect(
      find.text('Canto di esempio'),
      findsOneWidget,
      reason: 'nella barra',
    );

    // Dalla barra si torna a ciò che è a schermo.
    await tester.click(find.text('Canto di esempio'));
    expect(find.text('In proiezione'), findsOneWidget);
    expect(find.bySemanticsLabel('Chiudi il canto'), findsOneWidget);
  });

  testWidgets('dice quando non c\'è altro', (tester) async {
    final engine = await tester.openApp();
    await tester.click(find.text('Canto di esempio'));
    await tester.ensureVisible(tester.block('Strofa 3'));
    await tester.pumpAndSettle();
    await tester.click(tester.block('Strofa 3'));
    await tester.tap(tester.button('Fine, del canto'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(engine.commands, ['song 5 4']);
  });

  group('tastiera', () {
    testWidgets('frecce, spazio e N', (tester) async {
      final engine = await tester.openApp();
      await tester.click(find.text('Canto di esempio'));

      // Senza niente a schermo si comincia dal canto aperto.
      await key(tester, LogicalKeyboardKey.space);
      expect(engine.commands, ['song 5 0']);
      await key(tester, LogicalKeyboardKey.arrowRight);
      await key(tester, LogicalKeyboardKey.arrowDown);
      expect(engine.state.live!.index, 2);
      await key(tester, LogicalKeyboardKey.arrowLeft);
      await key(tester, LogicalKeyboardKey.arrowUp);
      expect(engine.state.live!.index, 0);
      await key(tester, LogicalKeyboardKey.keyN);
      expect(engine.state.black, isTrue);
      await key(tester, LogicalKeyboardKey.keyN);
      expect(engine.state.black, isFalse);
    });

    testWidgets('Esc finisce la presentazione', (tester) async {
      final engine = await tester.openApp();
      await key(tester, LogicalKeyboardKey.escape);
      expect(engine.commands, isEmpty, reason: 'non c\'è niente da togliere');
      await tester.click(find.text('Canto di esempio'));
      await key(tester, LogicalKeyboardKey.space);

      // Mentre si cerca, il primo Esc esce solo dalla ricerca.
      await tester.click(tester.button('Chiudi il canto'));
      await tester.tap(find.byType(TextField).hitTestable());
      await tester.pumpAndSettle();
      await key(tester, LogicalKeyboardKey.escape);
      expect(engine.state.live, isNotNull);
      await key(tester, LogicalKeyboardKey.escape);
      expect(engine.commands, ['song 5 0', 'clear']);

      // Il canto è pronto per ricominciare.
      await tester.click(find.text('Canto di esempio'));
      await key(tester, LogicalKeyboardKey.space);
      expect(engine.state.live!.index, 0);
    });

    testWidgets('mentre si scrive i tasti restano al testo', (tester) async {
      final engine = await tester.openApp();
      await tester.click(find.text('Canto di esempio'));
      await key(tester, LogicalKeyboardKey.space);
      await tester.click(tester.button('Chiudi il canto'));
      final before = engine.commands.length;

      await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
      await tester.sendKeyEvent(LogicalKeyboardKey.keyF);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
      await tester.pumpAndSettle();
      for (final k in [
        LogicalKeyboardKey.space,
        LogicalKeyboardKey.keyN,
        LogicalKeyboardKey.arrowLeft,
        LogicalKeyboardKey.arrowDown,
      ]) {
        await key(tester, k);
      }
      expect(engine.commands.length, before);

      await tester.enterText(find.byType(TextField).hitTestable(), 'natale');
      await tester.pumpAndSettle();
      expect(find.text('Canto di Natale'), findsOneWidget);
      expect(find.text('Canto di lode'), findsNothing);

      // Esc esce dalla ricerca e la tastiera torna alla regia.
      await key(tester, LogicalKeyboardKey.escape);
      await key(tester, LogicalKeyboardKey.space);
      expect(engine.commands.last, 'next');
    });

    testWidgets('tenere premuto un tasto vale una volta sola', (tester) async {
      final engine = await tester.openApp();
      await tester.click(find.text('Canto di esempio'));
      await key(tester, LogicalKeyboardKey.space);
      await tester.sendKeyDownEvent(LogicalKeyboardKey.arrowRight);
      for (var i = 0; i < 5; i++) {
        await tester.sendKeyRepeatEvent(LogicalKeyboardKey.arrowRight);
      }
      await tester.sendKeyUpEvent(LogicalKeyboardKey.arrowRight);
      await tester.pumpAndSettle();
      expect(engine.state.live!.index, 1);
    });

    testWidgets('lo spazio va avanti anche con un pulsante selezionato', (
      tester,
    ) async {
      final engine = await tester.openApp();
      await tester.click(find.text('Canto di esempio'));
      await key(tester, LogicalKeyboardKey.space);
      await tester.click(tester.button('Chiudi il canto'));
      // Con Tab si sceglie un pulsante, ma lo spazio resta della regia.
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.tab);
      await key(tester, LogicalKeyboardKey.space);
      expect(engine.commands, ['song 5 0', 'next']);
      expect(tester.container.read(openSongProvider), isNull);
    });

    testWidgets('dopo un clic i tasti funzionano ancora', (tester) async {
      final engine = await tester.openApp();
      await tester.goTo('Impostazioni');
      await tester.click(find.text('Rapide'));
      await tester.goTo('Canti');
      await tester.click(find.text('Canto di esempio'));
      await key(tester, LogicalKeyboardKey.space);
      expect(engine.commands, ['song 5 0']);
    });
  });

  testWidgets('l\'elenco segue ciò che è a schermo', (tester) async {
    await tester.openApp(size: const Size(1100, 600));
    await tester.click(find.text('Canto di esempio'));
    await key(tester, LogicalKeyboardKey.space);
    final view = tester.getRect(find.byType(MaterialApp));
    for (var i = 0; i < 4; i++) {
      await key(tester, LogicalKeyboardKey.space);
    }
    final live = tester.getRect(
      find.ancestor(
        of: find.text('In proiezione'),
        matching: find.byType(TextBlock),
      ),
    );
    expect(live.top, greaterThan(view.top));
    expect(live.bottom, lessThan(600 - 114));
  });

  testWidgets('un clic su un blocco in vista non sposta l\'elenco', (
    tester,
  ) async {
    await tester.openApp();
    await tester.click(find.text('Canto di esempio'));
    final before = tester.getTopLeft(tester.block('Strofa 1'));
    await tester.click(tester.block('Ritornello').first);
    expect(tester.getTopLeft(tester.block('Strofa 1')), before);
  });

  testWidgets('senza canti né Bibbie lo dice', (tester) async {
    final engine = FakeEngine(songs: [], bibles: []);
    await tester.openApp(engine: engine);
    expect(find.text('Ancora nessun canto'), findsOneWidget);
    await key(tester, LogicalKeyboardKey.space);
    await key(tester, LogicalKeyboardKey.keyN);
    expect(engine.commands, isEmpty);
    await tester.goTo('Bibbia');
    expect(find.text('Ancora nessuna Bibbia'), findsOneWidget);
  });
}
