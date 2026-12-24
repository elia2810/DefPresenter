import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

void main() {
  Finder cell(String name) =>
      find.byWidgetPredicate((w) => w is BookCell && w.name == name);

  testWidgets('dalla tavola al versetto', (tester) async {
    final engine = await tester.openApp();
    await tester.click(tester.button('Apri la Bibbia'));
    expect(find.text('66 libri'), findsOneWidget);
    await tester.click(cell('Giovanni'));
    expect(find.text('Giovanni 1'), findsOneWidget);
    expect(find.text('21 capitoli'), findsOneWidget);

    await tester.click(tester.button('Capitolo 3'));
    expect(find.text('Giovanni 3'), findsOneWidget);
    await tester.click(find.text('Versetto 2'));
    expect(engine.commands, ['chapter 1042 3 1']);
    expect(find.text('In proiezione'), findsOneWidget);

    await tester.click(find.text('Torna alla tavola'));
    expect(find.text('Scegli un libro'), findsOneWidget);
    expect(engine.state.live, isNotNull);
  });

  testWidgets('la ricerca spegne gli altri libri', (tester) async {
    await tester.openApp();
    await tester.click(tester.button('Apri la Bibbia'));
    await tester.enterText(find.byType(TextField).hitTestable(), 'giov');
    await tester.pumpAndSettle();
    bool dimmed(String name) => tester.widget<BookCell>(cell(name)).dimmed;
    expect(dimmed('Giovanni'), isFalse);
    expect(dimmed('Salmi'), isTrue);
  });

  testWidgets('vista a elenco', (tester) async {
    await tester.openApp(settings: const AppSettings(bibleAsList: true));
    await tester.click(tester.button('Apri la Bibbia'));
    await tester.enterText(find.byType(TextField).hitTestable(), 'giu');
    await tester.pumpAndSettle();
    expect(find.text('Genesi'), findsNothing);
    expect(find.text('1 capitolo'), findsOneWidget);
    await tester.click(find.text('Giuda'));
    expect(find.text('Giuda 1'), findsOneWidget);
    expect(tester.button('Capitolo 1'), findsOneWidget);
  });

  testWidgets('cambiando Bibbia il capitolo resta lo stesso', (tester) async {
    await tester.openApp();
    await tester.click(tester.button('Apri la Bibbia'));
    await tester.click(cell('Giovanni'));
    await tester.click(tester.button('Capitolo 3'));

    await tester.click(find.text('Bibbia di esempio').hitTestable());
    await tester.click(find.text('Nuovo Testamento di prova'));
    expect(find.text('Giovanni 3'), findsOneWidget);

    // Genesi nel Nuovo Testamento non c'è: si torna alla tavola.
    await tester.click(find.text('Nuovo Testamento di prova').hitTestable());
    await tester.click(find.text('Bibbia di esempio'));
    await tester.click(find.text('Torna alla tavola'));
    await tester.click(cell('Genesi'));
    await tester.click(find.text('Bibbia di esempio').hitTestable());
    await tester.click(find.text('Nuovo Testamento di prova'));
    expect(find.text('Scegli un libro'), findsOneWidget);
    expect(find.text('27 libri'), findsOneWidget);
    expect(cell('Genesi'), findsNothing);
  });

  testWidgets('dalla barra si torna anche a un\'altra Bibbia', (tester) async {
    final engine = await tester.openApp();
    await tester.click(tester.button('Apri la Bibbia'));
    await tester.click(cell('Genesi'));
    await tester.click(find.text('Versetto 1'));
    await tester.click(find.text('Bibbia di esempio').hitTestable());
    await tester.click(find.text('Nuovo Testamento di prova'));
    expect(engine.state.live!.title, 'Genesi 1');

    await tester.click(find.text('Genesi 1'));
    expect(find.text('Bibbia di esempio').hitTestable(), findsOneWidget);
    expect(find.text('In proiezione'), findsOneWidget);
  });

  testWidgets('una Bibbia sola non ha niente da scegliere', (tester) async {
    await tester.openApp(
      engine: FakeEngine(bibles: [FakeEngine.sampleBibles.first]),
    );
    await tester.click(tester.button('Apri la Bibbia'));
    expect(find.text('Bibbia di esempio'), findsOneWidget);
    expect(find.byType(MenuButton<int>), findsNothing);
  });
}
