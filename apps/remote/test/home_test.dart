import 'package:defpresenter_remote/src/state/navigation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_pc.dart';
import 'support.dart';

void main() {
  Future<App> drive(
    WidgetTester tester, {
    FakePc? pc,
    Size size = phoneSize,
    Map<String, String> memory = const {},
  }) => tester.openApp(
    pc: (pc ?? FakePc())..allows = true,
    memory: {
      ...known(mode: 'drive', token: true),
      ...memory,
    },
    size: size,
  );

  NextButton next(WidgetTester tester) =>
      tester.widget(find.byType(NextButton));

  group('Canto', () {
    testWidgets('strofa di adesso, dopo e fine', (tester) async {
      final app = await tester.openApp(memory: known());
      app.pc.showSong(1, 0);
      await tester.settle();
      expect(find.text('Canto di esempio'), findsOneWidget);
      expect(find.text('1 di 3'), findsOneWidget);
      app.pc.showSong(1, 2);
      await tester.settle();
      expect(find.text('3 di 3'), findsOneWidget);
      expect(find.text('Fine del canto').hitTestable(), findsOneWidget);
      // Un altro canto ricomincia dalla sua prima strofa.
      app.pc.showSong(2, 0);
      await tester.settle();
      expect(find.text('Canto di apertura'), findsOneWidget);
      expect(find.text('1 di 3'), findsOneWidget);
      // Con lo schermo nero chi canta continua a leggere.
      app.pc.showSong(2, 0, black: true);
      await tester.settle();
      expect(find.text('1 di 3'), findsOneWidget);
    });

    testWidgets('misura del testo, ricordata', (tester) async {
      final app = await tester.openApp(memory: known());
      app.pc.showSong(1, 0);
      await tester.settle();
      double size() =>
          tester.widget<VerseStage>(find.byType(VerseStage)).fontSize;
      expect(size(), 21);
      await tester.click(tester.button('Testo più grande'));
      await tester.click(tester.button('Testo più grande'));
      expect(size(), closeTo(21 * 1.45, 0.01));
      await tester.tap(tester.button('Testo più grande'), warnIfMissed: false);
      await tester.settle();
      expect(app.store.read('text_size'), '3');
      expect(tester.takeException(), isNull);
    });

    testWidgets('una strofa sola, se si preferisce', (tester) async {
      final app = await tester.openApp(memory: {...known(), 'verses': 'one'});
      app.pc.showSong(1, 0);
      await tester.settle();
      expect(
        tester.widget<VerseStage>(find.byType(VerseStage)).showNext,
        isFalse,
      );
    });
  });

  group('Comando', () {
    testWidgets('dal canto allo schermo, avanti, nero e via', (tester) async {
      final app = await drive(tester);
      expect(find.text('Niente in proiezione'), findsOneWidget);
      expect(next(tester).onTap, isNull);
      await tester.click(find.text('Canto di apertura'));
      // Aprire non proietta.
      expect(app.pc.state.live, isNull);
      expect(next(tester).title, 'Inizia');
      await tester.click(find.byType(NextButton));
      expect(app.pc.state.live!.title, 'Canto di apertura');
      expect(find.text('In proiezione'), findsOneWidget);
      expect(next(tester).detail, 'Strofa 2');

      await tester.click(find.byType(NextButton));
      await tester.click(find.byType(NextButton));
      expect(app.pc.state.live!.index, 2);
      expect((next(tester).title, next(tester).onTap), ('Non c’è altro', null));
      await tester.click(tester.button('Precedente'));
      expect(app.pc.state.live!.index, 1);
      await tester.click(find.text('Nero'));
      expect(app.pc.state.black, isTrue);
      expect(find.text('Schermo nero'), findsWidgets);
      await tester.click(find.text('Nero'));

      // Toccare ciò che è a schermo lo toglie.
      await tester.click(find.text('In proiezione'));
      expect(app.pc.state.live, isNull);
    });

    testWidgets('guardare altro non cambia lo schermo', (tester) async {
      final app = await drive(tester);
      app.pc.showSong(1, 1);
      await tester.settle();
      expect(await tester.back(), isFalse, reason: 'niente è aperto');
      await tester.click(find.text('Canto di lode'));
      expect(app.pc.state.live!.title, 'Canto di esempio');
      expect(find.text('In proiezione'), findsNothing);
      expect(await tester.back(), isTrue);
      expect(find.text('Canto di lode').hitTestable(), findsOneWidget);
    });

    testWidgets('ricerca e libreria che cambia sul PC', (tester) async {
      final app = await drive(tester, pc: FakePc(empty: true));
      expect(find.text('Sul PC non ci sono ancora canti'), findsOneWidget);
      app.pc.songs.addAll(FakePc().songs);
      app.pc.changeLibrary();
      await tester.settle();
      expect(find.text('Canto di lode').hitTestable(), findsOneWidget);
      await tester.enterText(find.byType(TextField).hitTestable(), 'sera');
      await tester.settle();
      expect(find.byType(ListRow).hitTestable(), findsOneWidget);
      await tester.enterText(find.byType(TextField).hitTestable(), 'xyz');
      await tester.settle();
      expect(find.text('Nessun canto trovato.'), findsOneWidget);
    });

    testWidgets('la Bibbia: tavola, capitolo e versetto', (tester) async {
      final app = await drive(tester);
      await tester.click(find.text('Bibbia'));
      expect(find.text('Pentateuco'), findsOneWidget);
      await tester.enterText(find.byType(TextField).hitTestable(), 'giosue');
      await tester.settle();
      expect(find.byType(BookCell), findsOneWidget);
      await tester.enterText(find.byType(TextField).hitTestable(), 'gv');
      await tester.settle();
      await tester.click(tester.button('Giovanni'));
      expect(find.text('Giovanni 1'), findsOneWidget);
      expect(find.text('Bibbia di esempio'), findsOneWidget);
      await tester.click(tester.button('Capitolo 3'));
      await tester.click(find.text('Versetto 2'));
      expect(app.pc.state.live!.slide.reference, 'Giovanni 3:2');
      expect(next(tester).detail, 'Versetto 3');
    });

    testWidgets('la Bibbia come elenco, con i libri sconosciuti', (
      tester,
    ) async {
      await drive(tester, memory: {'bible_view': 'list'});
      await tester.click(find.text('Bibbia'));
      expect(find.text('50 capitoli'), findsNothing);
      expect(find.text('5 capitoli'), findsWidgets);
      await tester.enterText(find.byType(TextField).hitTestable(), 'xyz');
      await tester.settle();
      await tester.click(find.text('Libro Xyz'));
      expect(find.text('Libro Xyz 1'), findsOneWidget);
    });

    testWidgets('un canto modificato sul PC mentre è a schermo', (
      tester,
    ) async {
      final app = await drive(tester);
      await tester.click(find.text('Canto di esempio'));
      await tester.click(find.widgetWithText(TextBlock, 'Strofa 1'));
      app.pc.songs[0] = SongText(
        id: 1,
        title: 'Canto di esempio',
        author: '',
        slides: const [LiveSlide(label: 'Strofa 1', text: 'testo nuovo')],
      );
      app.pc.changeLibrary();
      await tester.settle();
      expect(find.text('testo nuovo'), findsOneWidget);
      expect(find.text('In proiezione'), findsNothing);
      // Eliminato: lo dice.
      app.pc.songs.removeAt(0);
      app.pc.changeLibrary();
      await tester.settle();
      expect(find.text('Sul PC non c’è più.'), findsOneWidget);
    });

    testWidgets('senza PC i pulsanti si fermano, gli elenchi restano', (
      tester,
    ) async {
      final app = await drive(tester);
      app.pc.showSong(1, 0);
      await tester.settle();
      app.pc.turnOff();
      await tester.settle();
      expect(find.text('Connessione persa'), findsOneWidget);
      expect(find.text('Canto di lode').hitTestable(), findsOneWidget);
      expect(next(tester).onTap, isNull);
      app.pc.turnOn();
      await tester.settle();
      expect(next(tester).onTap, isNotNull);
    });

    testWidgets('i tasti volume cambiano slide solo se lo si vuole', (
      tester,
    ) async {
      const down = LogicalKeyboardKey.audioVolumeDown;
      const up = LogicalKeyboardKey.audioVolumeUp;
      final app = await drive(tester);
      app.pc.showSong(1, 0);
      await tester.settle();
      await tester.key(down);
      await tester.key(down);
      await tester.key(up);
      expect(app.pc.state.live!.index, 1);

      // Nelle impostazioni e in Canto regolano il volume.
      await tester.click(tester.button('Impostazioni'));
      await tester.key(down);
      expect(app.pc.state.live!.index, 1);
      await tester.click(
        find.descendant(
          of: find.ancestor(
            of: find.text('Cambia con i tasti volume'),
            matching: find.byType(Wrap),
          ),
          matching: find.text('No'),
        ),
      );
      expect(await tester.back(), isTrue);
      await tester.key(down);
      expect(app.pc.state.live!.index, 1);
      expect(app.store.read('volume_keys'), 'no');
    });
  });

  testWidgets('le scelte si ricordano', (tester) async {
    final app = await tester.openApp(memory: known());
    await tester.click(tester.button('Impostazioni'));
    await tester.click(find.text('Chiaro'));
    await tester.click(tester.button('Menta'));
    await tester.ensureVisible(find.text('Stelle'));
    await tester.settle();
    await tester.click(find.text('Stelle'));
    expect(app.store.read('theme'), 'light');
    expect(app.store.read('accent'), 'mint');
    expect(app.store.read('wallpaper'), 'stars');
    expect(await tester.back(), isTrue);
    expect(find.text('In attesa del PC').hitTestable(), findsOneWidget);
    expect(await tester.back(), isFalse);
  });

  testWidgets('tablet: elenco e canto insieme, Indietro esce', (tester) async {
    for (final size in [wideTablet, tallTablet]) {
      final app = await drive(tester, size: size);
      expect(find.text('Collegato a PC sala'), findsOneWidget);
      expect(find.text('Scegli un canto o un libro.'), findsOneWidget);
      await tester.click(find.text('Canto di apertura'));
      expect(find.text('Canto di lode').hitTestable(), findsOneWidget);
      await tester.click(find.text('Strofa 2'));
      expect(app.pc.state.live!.index, 1);
      expect(await tester.back(), isFalse);
      await tester.click(find.text('Canto'));
      expect(
        tester.widget<VerseStage>(find.byType(VerseStage)).sideBySide,
        size == wideTablet,
      );
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('scritte grandi e telefoni piccoli non rompono nulla', (
    tester,
  ) async {
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    const small = Size(320, 568);
    await tester.openApp(size: small);
    await tester.ensureVisible(find.text('Scrivi l’indirizzo a mano'));
    await tester.click(find.text('Scrivi l’indirizzo a mano'));
    final app = await drive(tester, size: small);
    await tester.click(find.text('Canto di esempio'));
    await tester.click(find.byType(NextButton));
    await tester.click(find.text('Canto'));
    await tester.click(tester.button('Impostazioni'));
    app.pc.revoke();
    await tester.settle();
    expect(tester.takeException(), isNull);
  });

  test('i passi sono nell’ordine delle schermate', () {
    expect(
      [for (final s in Stage.values) s.name],
      ['link', 'mode', 'app', 'settings'],
    );
  });
}
