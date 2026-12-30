import 'package:defpresenter_desktop/main.dart' as app;
import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/navigation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// L'app vera con il motore vero, sulla libreria di prova.
///
/// ```text
/// cargo run -p presenter_import --example libreria_di_prova -- prova.db
/// flutter test integration_test -d windows --dart-define=LIBRARY=<percorso di prova.db>
/// ```
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('dal canto al versetto, con la tastiera', (tester) async {
    await app.main([]);
    await tester.pumpAndSettle();
    final engine = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
    ).read(engineProvider);

    Future<void> click(Finder finder) async {
      await tester.tap(finder);
      await tester.pumpAndSettle();
      // Il motore risponde da un altro thread.
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
    }

    Future<void> key(LogicalKeyboardKey key) async {
      await tester.sendKeyEvent(key);
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
    }

    Future<ProjectionState> state() => engine.states().first;

    // Al primo avvio si sceglie la modalità. La scelta resta nel database.
    if (find.text('Inizia con Semplice').evaluate().isNotEmpty) {
      await click(find.text('Completa'));
      expect((await engine.settings())['look'], isNot('metro'));
      await click(find.text('Semplice'));
      await click(find.text('Inizia con Semplice'));
    }
    expect((await engine.settings())['look'], 'simple');

    /// Un nome in alto, o una scheda.
    Finder named(String name) => find.descendant(
      of: find.byWidgetPredicate((w) => w is TitleStrip || w is DeskTabs),
      matching: find.text(name),
    );

    // Cerca senza accento, apre e proietta con la barra spaziatrice.
    await tester.enterText(find.byType(TextField).hitTestable(), 'perche');
    await tester.pump(const Duration(milliseconds: 200));
    await tester.pumpAndSettle();
    await click(find.text('Perché così è già città'));
    await key(LogicalKeyboardKey.space);
    expect((await state()).live!.title, 'Perché così è già città');
    await key(LogicalKeyboardKey.arrowRight);
    await key(LogicalKeyboardKey.arrowRight);
    await key(LogicalKeyboardKey.arrowRight);
    final last = (await state()).live!;
    expect((last.index, last.slides.last.label), (2, 'Finale'));
    await key(LogicalKeyboardKey.keyN);
    expect((await state()).black, isTrue);

    // Un versetto dalla tavola.
    await click(find.bySemanticsLabel('Chiudi il canto'));
    await click(named('Bibbia'));
    Finder cell(String label) => find.byWidgetPredicate(
      (w) => w is GridCell && w.semanticLabel == label,
    );
    await click(cell('Giovanni'));
    await click(cell('Capitolo 3'));
    await click(cell('Versetto 2'));
    expect((await state()).live!.songId, isNotNull, reason: 'solo scelto');
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(cell('Versetto 2'));
    await tester.pump(const Duration(milliseconds: 50));
    await click(cell('Versetto 2'));
    final verse = (await state()).live!;
    expect(verse.slides[verse.index].reference, 'Giovanni 3:2');
    expect((await state()).black, isFalse);

    // Cambio di Bibbia: il capitolo resta, lo schermo non cambia.
    await click(find.text('NTP'));
    expect(find.text('GIOVANNI 3:2').hitTestable(), findsWidgets);
    expect(tester.widget<GridCell>(cell('Versetto 2')).live, isFalse);
    expect((await state()).live!.subtitle, 'Bibbia di esempio');

    // Le impostazioni finiscono nel database.
    await click(named('Impostazioni'));
    await click(find.text('Chiaro'));
    await click(find.text('Grigio scuro'));
    final settings = await engine.settings();
    expect(settings['theme'], 'gray');
    expect(settings['active_bible'], '2');

    // Le stesse cose nella Completa, senza riaprire l'app e con tutti e due gli
    // stili.
    // In una finestra piccola la riga in fondo è fuori vista.
    await click(find.text('Passa a Completa').hitTestable().first);
    await click(find.widgetWithText(AppButton, 'Passa a Completa').last);
    expect((await engine.settings())['look'], 'metro');
    expect((await state()).live, isNotNull, reason: 'resta a schermo');
    await click(named('Aspetto'));
    await tester.ensureVisible(find.text('Da scrivania'));
    await tester.pumpAndSettle();
    await click(find.text('Da scrivania'));
    expect((await engine.settings())['look'], 'desk');
    expect(find.byType(DeskTabs<Section>), findsOneWidget);
    await click(named('Canti'));
    await click(find.text('Perché così è già città'));
    await click(find.text('Slide'));
    expect(find.byType(SlideCard), findsWidgets);
    await click(find.byType(SlideCard).first);
    expect((await state()).live!.songId, isNotNull);

    await key(LogicalKeyboardKey.escape);
    expect((await state()).live, isNull);
    expect(tester.takeException(), isNull);
  });
}
