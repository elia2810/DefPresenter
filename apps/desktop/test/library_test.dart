import 'dart:async';

import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/importer.dart';
import 'package:defpresenter_desktop/src/text.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

ImportSong importSong(String title, ImportStatus status, {String? note}) =>
    ImportSong(
      file: '${title.toLowerCase()}.txt',
      title: title,
      format: '',
      slides: 4,
      status: status,
      notes: [?note],
    );

const importBible = ImportBible(
  file: 'bibbia.xml',
  format: 'Zefania',
  name: 'Bibbia nuova',
  abbreviation: 'NUO',
  books: 66,
  chapters: 1189,
  verses: 31102,
  problems: [
    ImportProblem(
      title: 'Un libro non riconosciuto: Prova',
      consequence: "Entra lo stesso, in fondo all'elenco",
    ),
  ],
);

void main() {
  Importer importer(WidgetTester tester) =>
      tester.container.read(importerProvider.notifier);

  Future<void> openLibrary(WidgetTester tester) async {
    await tester.goTo('Impostazioni', 'Canti e Bibbia');
  }

  testWidgets('canti: riepilogo, doppioni ed elenco di cosa non entra', (
    tester,
  ) async {
    final engine = FakeEngine();
    final import = engine.nextImport = FakeImport(
      songs: [
        importSong('Uno', ImportStatus.new_),
        importSong('Due', ImportStatus.different),
        importSong('Tre', ImportStatus.different),
        importSong('Quattro', ImportStatus.same),
        importSong('cinque.doc', ImportStatus.failed, note: 'Formato ignoto'),
      ],
    );
    await tester.openApp(engine: engine);
    await tester.click(tester.button('Aggiungi un canto'));
    await tester.click(find.text('Importa file'));
    expect(import.paths, [r'C:\canti\uno.txt']);
    expect(
      find.text(
        '5 file. 1 nuovo, 1 già presente, 2 da decidere, 1 non leggibile.',
      ),
      findsOneWidget,
    );
    expect(find.text('Importa 3 canti'), findsOneWidget);
    await tester.click(find.text('Salta').first);
    expect(find.text('Importa 2 canti'), findsOneWidget);
    await tester.click(tester.button('Stessa scelta per tutti i doppioni'));
    expect(find.text('Importa 1 canto'), findsOneWidget);
    await tester.click(find.text('Tieni entrambi').last);
    await tester.click(find.text('Importa 3 canti'));

    expect(import.choices![1], DuplicateChoice.keepBoth);
    expect(find.text('Importazione finita'), findsOneWidget);
    expect(find.text('3 canti aggiunti, 1 saltato.'), findsOneWidget);
    expect(find.text('cinque.doc'), findsOneWidget);
    expect(find.text('Formato ignoto'), findsOneWidget);
    await tester.click(find.text('Chiudi'));
    expect(find.textContaining('3 canti in più'), findsOneWidget);
    expect(await engine.songCount(), 11);
    await tester.enterText(find.byType(TextField).hitTestable(), 'uno');
    await tester.pumpAndSettle();
    expect(find.widgetWithText(ListRow, 'Uno'), findsOneWidget);

    // L'avviso se ne va da solo.
    await tester.pump(const Duration(seconds: 8));
    expect(find.text('Importazione finita'), findsNothing);
  });

  testWidgets('se non entra niente lo dice', (tester) async {
    final engine = FakeEngine()
      ..nextImport = FakeImport(
        songs: [
          importSong('uno.doc', ImportStatus.failed, note: 'Formato ignoto'),
        ],
      );
    await tester.openApp(engine: engine);
    unawaited(importer(tester).start([r'C:\uno.doc']));
    await tester.pumpAndSettle();
    expect(find.text('Niente da importare'), findsOneWidget);
    expect(find.text('Annulla'), findsNothing);
    await tester.click(find.text('Chiudi'));
    expect(find.byType(ModalLayer), findsNothing);
    expect(await engine.songCount(), 8);
  });

  testWidgets('annullare non salva nulla, anche con Esc', (tester) async {
    final engine = await tester.openApp();
    for (final cancel in [
      () => tester.click(find.text('Annulla')),
      () async {
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
      },
    ]) {
      engine.nextImport = FakeImport(
        songs: [importSong('Uno', ImportStatus.new_)],
        bibles: [importBible],
      );
      unawaited(importer(tester).start(['x']));
      await tester.pumpAndSettle();
      // Con la finestra aperta i tasti non arrivano alla regia.
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await cancel();
      expect(find.byType(ModalLayer), findsNothing);
      expect(engine.nextImport!.cancelled, isTrue);
    }
    expect(await engine.songCount(), 8);
    expect(engine.commands, isEmpty);
  });

  testWidgets('una lettura lunga mostra a che punto è e si può fermare', (
    tester,
  ) async {
    final reading = Completer<void>();
    final engine = await tester.openApp();
    final import = engine.nextImport = FakeImport(wait: reading.future);
    unawaited(importer(tester).start(['x']));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(ModalLayer), findsNothing);
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('Leggo i file, 12 di 340…'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.text('Annulla'));
    expect(import.cancelled, isTrue);
    reading.complete();
    await tester.pumpAndSettle();
    expect(find.byType(ModalLayer), findsNothing);
  });

  testWidgets('una Bibbia, con il nome cambiato', (tester) async {
    final engine = FakeEngine(bibles: [])
      ..nextImport = FakeImport(bibles: [importBible, importBible]);
    await tester.openApp(engine: engine);
    await tester.goTo('Bibbia');
    expect(find.text('Ancora nessuna Bibbia').hitTestable(), findsOneWidget);
    await tester.click(find.text('Importa una Bibbia').hitTestable());
    expect(find.text('bibbia.xml, formato Zefania'), findsOneWidget);
    expect(find.text('31.102'), findsOneWidget);
    expect(find.text('Un libro non riconosciuto: Prova'), findsOneWidget);
    await tester.enterText(tester.field('Nome'), 'La mia Bibbia');
    await tester.click(find.text('Importa la Bibbia'));

    // La seconda ha ancora il nome del file.
    await tester.enterText(tester.field('Nome'), 'la mia bibbia');
    await tester.pumpAndSettle();
    expect(find.text('Hai già una Bibbia con questo nome'), findsOneWidget);
    await tester.click(find.text('Annulla'));

    expect(tester.button('Genesi'), findsOneWidget);
    expect([for (final b in await engine.bibles()) b.name], ['La mia Bibbia']);
    expect(find.textContaining('La mia Bibbia. Tutto è già'), findsOneWidget);
  });

  testWidgets('trascinando i file sulla finestra', (tester) async {
    Future<void> drag(String method, List<Object> arguments) async {
      await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
        'desktop_drop',
        const StandardMethodCodec().encodeMethodCall(
          MethodCall(method, arguments),
        ),
        (_) {},
      );
      await tester.pumpAndSettle();
    }

    final engine = await tester.openApp();
    final import = engine.nextImport = FakeImport(
      songs: [importSong('Uno', ImportStatus.new_)],
    );
    await drag('entered', [400.0, 300.0]);
    expect(find.text('Lascia qui i file'), findsOneWidget);
    await drag('exited', []);
    expect(find.text('Lascia qui i file'), findsNothing);

    await drag('entered', [400.0, 300.0]);
    await drag('performOperation', [r'C:\canti', r'C:\altro.txt']);
    expect(find.text('Lascia qui i file'), findsNothing);
    expect(import.paths, [r'C:\canti', r'C:\altro.txt']);
    expect(find.text('Importa 1 canto'), findsOneWidget);

    // Con la finestra già aperta un altro trascinamento non fa nulla.
    await drag('entered', [400.0, 300.0]);
    expect(find.text('Lascia qui i file'), findsNothing);
  });

  testWidgets('un errore si vede e non blocca le prove successive', (
    tester,
  ) async {
    final engine = await tester.openApp();
    engine.failure = 'La cartella non si apre';
    unawaited(importer(tester).start(['x']));
    await tester.pumpAndSettle();
    expect(find.text('Importazione non riuscita'), findsOneWidget);
    expect(find.text('La cartella non si apre'), findsOneWidget);
    engine.nextImport = FakeImport();
    unawaited(importer(tester).start(['x']));
    await tester.pumpAndSettle();
    expect(find.text('Niente da importare'), findsOneWidget);
  });

  testWidgets('impostazioni: usa e rimuovi una Bibbia', (tester) async {
    final engine = await tester.openApp();
    await openLibrary(tester);
    expect(find.text('ESE, italiano, 66 libri'), findsOneWidget);
    expect(find.text('8 canti'), findsOneWidget);
    await tester.click(tester.button('Usa Nuovo Testamento di prova'));
    expect((await engine.activeBible())!.id, 2);

    await tester.click(tester.button('Rimuovi Nuovo Testamento di prova'));
    expect(find.text('Rimuovere Nuovo Testamento di prova?'), findsOneWidget);
    await tester.click(find.text('Rimuovi'));
    expect(await engine.bibles(), hasLength(1));
    expect(tester.button('Bibbia di esempio, in uso'), findsOneWidget);
  });

  testWidgets('copia di sicurezza e ripristino', (tester) async {
    final engine = await tester.openApp();
    await tester.click(find.text('Canto di esempio'));
    await tester.click(tester.button('Chiudi il canto'));
    await openLibrary(tester);
    await tester.click(find.text('Salva una copia'));
    expect(engine.commands.single, startsWith(r'export C:\20'));
    expect(find.text('Copia salvata'), findsOneWidget);

    await tester.ensureVisible(find.text('Ripristina'));
    await tester.pumpAndSettle();
    await tester.click(find.text('Ripristina'));
    expect(engine.commands, hasLength(1), reason: 'prima chiede conferma');
    await tester.click(find.text('Scegli la copia'));
    expect(engine.commands.last, r'restore C:\copia.defpresenter');
    expect(find.text('Libreria ripristinata'), findsOneWidget);
    expect(find.text('Ancora nessun canto').hitTestable(), findsOneWidget);
    // Anche le impostazioni sono quelle della copia.
    expect(
      tester.element(find.byType(Toast)).colors.brightness,
      Brightness.light,
    );
    await tester.goTo('Canti');
    expect(find.text('Scrivi un canto').hitTestable(), findsOneWidget);
  });

  test('numeri, file e lingue', () {
    expect(formatCount(999), '999');
    expect(formatCount(31102), '31.102');
    expect(formatCount(1234567), '1.234.567');
    expect(countOf(1, 'canto', 'canti'), '1 canto');
    expect(fileName(r'C:\canti\Natale\'), 'Natale');
    expect(languageName('it'), 'italiano');
    expect(languageName('xx'), 'xx');
  });
}
