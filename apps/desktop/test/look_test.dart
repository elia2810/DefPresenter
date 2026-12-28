import 'dart:convert';
import 'dart:io';

import 'package:defpresenter_desktop/src/state/look.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

void main() {
  Future<void> openPage(WidgetTester tester, String page) async {
    await tester.click(tester.button('Apri le impostazioni'));
    await tester.click(find.text(page));
  }

  Finder toggle(String label) =>
      find.byWidgetPredicate((w) => w is AppSwitch && w.semanticLabel == label);

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.click(finder);
  }

  testWidgets('uno stile nuovo, modificato e usato per i canti', (
    tester,
  ) async {
    final engine = await tester.openApp(still: true);
    await openPage(tester, 'Stile delle slide');
    expect(find.text('Canti e Bibbia'), findsNWidgets(2), reason: 'e il menu');

    await tester.click(find.text('Nuovo stile'));
    expect(find.text('Il mio stile'), findsNWidgets(2), reason: 'e il campo');
    await tester.enterText(tester.field('Nome'), 'Domenica');
    await tester.pumpAndSettle();
    await tapVisible(tester, find.text('Stretto'));
    await tapVisible(tester, tester.button('Giallo'));
    await tapVisible(tester, toggle('Tutto maiuscolo'));
    await tapVisible(tester, toggle('Usalo per i canti'));

    final styles = (jsonDecode(engine.saved['slide_styles']!) as List)
        .map(SlideStyle.parse)
        .toList();
    expect(styles, hasLength(5));
    final mine = styles.last!;
    expect(
      (mine.name, mine.font, mine.uppercase, mine.ink),
      ('Domenica', SlideFont.condensed, true, const Color(0xFFFFE08A)),
    );
    expect(engine.saved['slide_style_songs'], mine.id);
    expect(engine.saved.containsKey('slide_style_bible'), isFalse);

    // Le impostazioni si rileggono uguali.
    final again = AppSettings.fromMap(engine.saved);
    expect(styleOf(again, bible: false), mine);
    expect(styleOf(again, bible: true), SlideStyle.classic);
  });

  testWidgets('scegliere uno stile di partenza lo salva per il proiettore', (
    tester,
  ) async {
    final engine = await tester.openApp(still: true);
    await openPage(tester, 'Stile delle slide');
    await tester.click(find.text('Carta'));
    expect(engine.saved, isNot(contains('slide_styles')));
    await tapVisible(tester, toggle('Usalo per la Bibbia'));
    expect(engine.saved['slide_style_bible'], 'carta');
    expect(engine.saved['slide_styles'], contains('"carta"'));

    // Togliendolo torna il primo.
    await tapVisible(tester, toggle('Usalo per la Bibbia'));
    expect(engine.saved['slide_style_bible'], 'classico');
  });

  testWidgets('eliminando uno stile in uso si passa a un altro', (
    tester,
  ) async {
    final engine = await tester.openApp(still: true);
    await openPage(tester, 'Stile delle slide');
    await tester.click(find.text('Colline'));
    await tapVisible(tester, toggle('Usalo per i canti'));
    await tapVisible(tester, find.text('Elimina questo stile'));
    await tester.click(find.text('Elimina'));
    expect(engine.saved['slide_style_songs'], 'classico');
    expect(engine.saved['slide_styles'], isNot(contains('"colline"')));
  });

  testWidgets('trascinando un cursore si salva una volta sola', (tester) async {
    final engine = await tester.openApp(still: true);
    await openPage(tester, 'Stile delle slide');
    final slider = find.byWidgetPredicate(
      (w) => w is AppSlider && w.semanticLabel == 'Grandezza massima',
    );
    await tester.ensureVisible(slider);
    await tester.pumpAndSettle();
    final gesture = await tester.startGesture(tester.getCenter(slider));
    await gesture.moveBy(const Offset(40, 0));
    await tester.pump();
    await gesture.moveBy(const Offset(200, 0));
    await tester.pump();
    expect(engine.saved, isNot(contains('slide_styles')));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(engine.saved['slide_styles'], contains('"size":120'));
  });

  testWidgets('schermo d’attesa', (tester) async {
    final engine = await tester.openApp(still: true);
    expect(find.text('Sul proiettore c’è lo sfondo'), findsOneWidget);
    await openPage(tester, 'Schermo d’attesa');
    await tester.click(find.text('Stelle'));
    await tapVisible(tester, tester.button('Prugna'));
    await tapVisible(tester, toggle('Sfondo animato'));
    expect(jsonDecode(engine.saved['idle_screen']!), {
      'kind': 'stars',
      'tint': 'plum',
      'moving': false,
    });
    await tapVisible(tester, find.text('Nero').first);
    expect(find.text('Lo schermo è nero'), findsOneWidget);
  });

  testWidgets('un’immagine si copia, e quella di prima si toglie', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('defpresenter');
    addTearDown(() {
      try {
        folder.deleteSync(recursive: true);
      } on FileSystemException {
        // Un'anteprima può avere ancora il file aperto: è una cartella
        // temporanea, la toglierà il sistema.
      }
    });
    final photo = File('${folder.path}/Foto.PNG')
      ..writeAsBytesSync(
        base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGA'
          'WjR9awAAAABJRU5ErkJggg==',
        ),
      );
    String? answer = photo.path;
    final engine = await tester.openApp(
      still: true,
      folder: folder.path,
      pickImage: () async => answer,
    );
    await openPage(tester, 'Schermo d’attesa');

    String? current() {
      final saved = engine.saved['idle_screen'];
      return saved == null
          ? null
          : (jsonDecode(saved) as Map<String, dynamic>)['image'] as String?;
    }

    Future<String?> pick() async {
      final before = current();
      await tester.runAsync(() async {
        await tester.tap(find.text('La tua immagine'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
        // La copia dura quanto vuole il disco: si aspetta che sia finita e che
        // quella di prima non ci sia più.
        for (var i = 0; i < 100 && answer != null; i++) {
          final old = before == null ? null : File('${folder.path}/$before');
          if (current() != before && !(old?.existsSync() ?? false)) break;
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pumpAndSettle();
      return current();
    }

    List<String> copies() => [
      for (final f in folder.listSync())
        if (f.uri.pathSegments.last.startsWith('slide-'))
          f.uri.pathSegments.last,
    ];

    final first = await pick();
    expect(first, matches(r'^slide-\d+\.png$'));
    expect(copies(), [first]);
    final second = await pick();
    expect(second, isNot(first));
    expect(copies(), [second]);

    answer = null;
    expect(await pick(), second, reason: 'scelta annullata');
    expect(photo.existsSync(), isTrue);
  });
}
