import 'dart:convert';
import 'dart:io';

import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:defpresenter_desktop/src/widgets/live_preview.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

void main() {
  const full = AppSettings(appearance: Appearance(look: AppLook.desk));

  Future<void> openPage(WidgetTester tester, String page) async {
    await tester.click(
      find.ancestor(
        of: find.text('Impostazioni'),
        matching: find.byType(Pressable),
      ),
    );
    await tester.click(find.widgetWithText(NavItem, page));
  }

  Finder toggle(String label) =>
      find.byWidgetPredicate((w) => w is AppSwitch && w.semanticLabel == label);

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pumpAndSettle();
    await tester.click(finder);
  }

  testWidgets('schermo d’attesa', (tester) async {
    final engine = await tester.openApp(settings: full, still: true);
    String now() => tester.container.read(nowProvider).$2;
    expect(now(), 'Sul proiettore c’è lo sfondo');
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
    expect(now(), 'Lo schermo è nero');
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
      settings: full,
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
