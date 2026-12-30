import 'dart:io';

import 'package:defpresenter_desktop/main.dart' as app;
import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/categories.dart';
import 'package:defpresenter_desktop/src/state/importer.dart';
import 'package:defpresenter_desktop/src/state/library.dart';
import 'package:defpresenter_desktop/src/state/look.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Una Bibbia intera da usare al posto di quella piccola di prova.
const _bible = String.fromEnvironment('BIBLE');

/// Dalla libreria vuota al canto a schermo, con il motore vero.
///
/// I file si passano direttamente all'importazione: le finestre di Windows per
/// sceglierli non si possono comandare da qui.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('da un’app vuota a una libreria pronta', (tester) async {
    final folder = Directory.systemTemp.createTempSync('defpresenter');
    final songs = Directory('${folder.path}\\Canti di prova')..createSync();
    for (var i = 1; i <= 300; i++) {
      File('${songs.path}\\Prova $i.txt').writeAsStringSync(
        'Autore: Autore di esempio\r\n\r\n[Strofa 1]\r\nperché la riga $i\r\n'
        '\r\n[Ritornello]\r\nuguale per tutti',
      );
    }
    File('${songs.path}\\rovinato.xml').writeAsStringSync('<song><lyrics>');
    final bible = _bible.isNotEmpty ? _bible : '${folder.path}\\bibbia.xml';
    if (_bible.isEmpty) {
      File(bible).writeAsStringSync(
        '<XMLBIBLE biblename="Bibbia di prova">'
        '<BIBLEBOOK bnumber="43" bname="Giovanni"><CHAPTER cnumber="1">'
        '<VERS vnumber="1">Primo versetto.</VERS>'
        '<VERS vnumber="2">Secondo versetto.</VERS>'
        '</CHAPTER></BIBLEBOOK></XMLBIBLE>',
      );
    }

    await app.openLibrary('${folder.path}\\libreria.db');
    await tester.pumpAndSettle();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
    );
    final engine = container.read(engineProvider);
    final importer = container.read(importerProvider.notifier);

    Future<void> settle() async {
      // Il motore risponde da un altro thread.
      await tester.pump(const Duration(milliseconds: 250));
      await tester.pumpAndSettle();
    }

    Future<void> click(Finder finder) async {
      await tester.tap(finder.hitTestable());
      await settle();
    }

    // La libreria è nuova: prima si sceglie la modalità.
    await click(find.text('Inizia con Semplice'));

    Finder field(String label) => find.descendant(
      of: find.byWidgetPredicate((w) => w is AppField && w.label == label),
      matching: find.byType(TextField),
    );

    expect(find.text('Ancora nessun canto').hitTestable(), findsOneWidget);

    // Una cartella intera, con un file rovinato.
    await importer.start([songs.path]);
    await settle();
    expect(
      find.text(
        'Cartella «Canti di prova», 301 file. 300 nuovi, 1 non leggibile.',
      ),
      findsOneWidget,
    );
    await click(find.text('Importa 300 canti'));
    expect(find.text('Importazione finita'), findsOneWidget);
    expect(find.text('rovinato.xml'), findsOneWidget);
    await click(find.text('Chiudi'));
    expect(await engine.songCount(), 300);

    // Un canto incollato, subito cercabile e pronto.
    await click(find.bySemanticsLabel('Aggiungi un canto'));
    await click(find.text('Scrivi un canto'));
    await tester.enterText(field('Titolo'), 'Città nuova');
    // Come lo incolla Windows, nella prima strofa.
    await tester.enterText(
      find.descendant(
        of: find.byWidgetPredicate((w) => w is AppField && w.grows),
        matching: find.byType(TextField),
      ),
      '[Strofa 1]\r\nprima riga\r\n\r\n\r\nseconda slide',
    );
    await settle();
    expect(find.text('2 slide'), findsOneWidget);
    expect(find.byType(VerseTag), findsNWidgets(2));
    await click(find.text('Salva'));
    // Il canto appena salvato è aperto, al posto dell'elenco.
    await click(find.text('Strofa 2'));
    var state = await engine.states().first;
    expect(state.live!.slides[state.live!.index].text, 'seconda slide');

    // Una categoria dalla cartella già importata, e la scaletta.
    await click(find.bySemanticsLabel('Chiudi il canto'));
    await tester.enterText(find.byType(TextField).hitTestable(), 'citta');
    await settle();
    expect(find.byType(ListRow).hitTestable(), findsOneWidget);
    await tester.enterText(find.byType(TextField).hitTestable(), '');
    await settle();
    await importer.start([songs.path]);
    await settle();
    expect(find.text('Li hai già tutti'), findsOneWidget);
    await tester.enterText(field('Nuova categoria'), 'Natale');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await settle();
    await click(find.text('Metti in categoria'));
    await click(find.text('Chiudi'));
    var categories = await engine.categories();
    expect(
      (categories.single.name, categories.single.songCount),
      ('Natale', 300),
    );
    // In una finestra piccola la colonna delle categorie non c'è.
    container
        .read(songGroupProvider.notifier)
        .show(SongGroup.category(categories.single.id));
    await settle();
    await tester.enterText(find.byType(TextField).hitTestable(), 'prova 12');
    await settle();
    final hundreds = await engine.searchSongs(
      'prova 12',
      category: categories.single.id,
    );
    await click(
      find.bySemanticsLabel('Aggiungi alla scaletta: ${hundreds.first.title}'),
    );
    await click(
      find.bySemanticsLabel('Aggiungi alla scaletta: ${hundreds[1].title}'),
    );
    expect(
      [for (final song in await engine.setlist()) song.id],
      [hundreds.first.id, hundreds[1].id],
    );
    // Dall'ultima slide del primo, Avanti apre il secondo senza proiettarlo.
    await engine.showSong(hundreds.first.id, 1);
    await settle();
    await click(find.byType(NextButton));
    expect(find.text(hundreds[1].title).hitTestable(), findsWidgets);
    state = await engine.states().first;
    expect(state.live!.songId, hundreds.first.id);
    await click(find.byType(NextButton));
    state = await engine.states().first;
    expect((state.live!.songId, state.live!.index), (hundreds[1].id, 0));
    // Il tema della categoria arriva a schermo da solo.
    expect(state.live!.theme, isNull);
    await container
        .read(lookProvider)
        .useForCategory(categories.single.id, 'stelle');
    await settle();
    state = await engine.states().first;
    expect(state.live!.theme, 'stelle');
    expect(
      (await engine.settings())['slide_styles'],
      contains('"elements"'),
      reason: 'il proiettore li legge da qui',
    );
    // Un QR vero: un quadrato, con il primo angolo scuro.
    final qr = engine.qrCode('https://example.org')!;
    expect(qr, hasLength(25 * 25));
    expect(qr.first, isTrue);
    expect(engine.qrCode('x' * 4000), isNull);
    await engine.deleteSong(hundreds.first.id);
    expect(await engine.setlist(), hasLength(1));

    // Una Bibbia, mentre il canto resta a schermo.
    await click(find.bySemanticsLabel('Chiudi il canto'));
    await click(
      find.descendant(
        of: find.byWidgetPredicate((w) => w is TitleStrip),
        matching: find.text('Bibbia'),
      ),
    );
    expect(find.text('Ancora nessuna Bibbia').hitTestable(), findsOneWidget);
    await importer.start([bible]);
    await settle();
    expect(find.text('Controlla prima di importare'), findsOneWidget);
    await click(find.text('Importa la Bibbia'));
    for (var i = 0; i < 100 && (await engine.bibles()).isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
    await settle();
    final john = (await engine.books((await engine.bibles()).single.id))
        .firstWhere((b) => b.code == 'JHN')
        .name;
    Finder cell(String label) => find.byWidgetPredicate(
      (w) => w is GridCell && w.semanticLabel == label,
    );
    await click(cell(john));
    await tester.tap(cell('Versetto 2'));
    await tester.pump(const Duration(milliseconds: 50));
    await click(cell('Versetto 2'));
    state = await engine.states().first;
    expect(state.live!.slides[1].reference, '$john 1:2');

    // Copia, libreria svuotata, ripristino: torna tutto e lo schermo resta.
    final copy = '${folder.path}\\copia.defpresenter';
    await engine.exportLibrary(copy);
    final library = container.read(libraryProvider);
    await library.deleteBible((await engine.bibles()).single.id);
    await settle();
    state = await engine.states().first;
    expect(state.live!.bookId, isNull);
    expect(state.live!.title, '$john 1');
    await engine.restoreLibrary(copy);
    expect(await engine.bibles(), hasLength(1));
    expect(await engine.songCount(), 300);
    categories = await engine.categories();
    expect(categories.single.songCount, 299);
    expect((await engine.setlist()).single.id, hundreds[1].id);
    expect((await engine.states().first).live!.title, '$john 1');
    expect(tester.takeException(), isNull);
  });
}
