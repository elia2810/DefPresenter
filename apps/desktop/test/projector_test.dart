import 'dart:async';

import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/projector/projector_app.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

const chosen = AppSettings(projectorScreen: 'sala', projectorName: 'EPSON PJ');

void main() {
  Future<void> openPage(WidgetTester tester) async {
    await tester.click(tester.button('Apri le impostazioni'));
    await tester.click(find.text('Proiettore'));
  }

  Future<void> project(WidgetTester tester) async {
    await tester.click(find.text('Canto di esempio').first);
    await tester.click(tester.block('Strofa 1'));
  }

  testWidgets('si sceglie lo schermo e la scelta resta', (tester) async {
    final engine = FakeEngine()..setProjector(ProjectorStatus.off);
    await tester.openApp(engine: engine);
    expect(engine.projectorTargets, [null], reason: 'mai di sua iniziativa');
    await openPage(tester);
    expect(find.text('Qui c’è la regia'), findsOneWidget);
    expect(find.text('EPSON PJ, 1920 × 1080'), findsOneWidget);

    // Lo schermo della regia non si può scegliere.
    await tester.tap(find.text('Schermo 1'), warnIfMissed: false);
    await tester.pumpAndSettle();
    expect(engine.projectorTargets, [null]);

    await tester.click(find.text('Schermo 2'));
    expect(engine.projectorTargets.last, 'sala');
    expect(engine.saved['projector_screen'], 'sala');
    expect(
      AppSettings.fromMap(engine.saved).projectorScreen,
      'sala',
      reason: 'al prossimo avvio',
    );

    await tester.click(tester.button('Mostra le slide sul proiettore'));
    expect(engine.projectorTargets.last, isNull);
    expect(engine.saved['projector_on'], 'no');
    await tester.click(tester.button('Mostra le slide sul proiettore'));
    expect(engine.projectorTargets.last, 'sala');

    await tester.click(find.text('Mostra i numeri sugli schermi'));
    expect(engine.numbersShown, 1);
  });

  testWidgets('se si scollega avvisa, e smette quando torna', (tester) async {
    final engine = await tester.openApp(settings: chosen);
    expect(engine.projectorTargets, ['sala']);
    engine.setProjector(ProjectorStatus.disconnected);
    await tester.pumpAndSettle();
    expect(find.text('Proiettore scollegato'), findsOneWidget);
    await tester.pump(const Duration(seconds: 30));
    expect(find.text('Proiettore scollegato'), findsOneWidget);

    engine.setProjector(ProjectorStatus.showing);
    await tester.pumpAndSettle();
    expect(find.text('Proiettore scollegato'), findsNothing);

    engine.setProjector(ProjectorStatus.disconnected);
    await tester.pumpAndSettle();
    await tester.click(find.text('Scegli lo schermo'));
    expect(find.text('Proiettore scollegato'), findsNothing);
    expect(find.text('EPSON PJ non è collegato'), findsOneWidget);
  });

  testWidgets('chi apre l’app senza proiettore non viene disturbato', (
    tester,
  ) async {
    final engine = FakeEngine()..setProjector(ProjectorStatus.disconnected);
    await tester.openApp(engine: engine, settings: chosen);
    expect(find.byType(Toast), findsNothing);
    await project(tester);
    expect(find.text('Proiettore scollegato'), findsOneWidget);
  });

  testWidgets('la prima volta che si proietta suggerisce di scegliere', (
    tester,
  ) async {
    final engine = FakeEngine()..setProjector(ProjectorStatus.off);
    await tester.openApp(engine: engine);
    await project(tester);
    expect(find.text('Scegli dove proiettare'), findsOneWidget);
    await tester.click(tester.button('Chiudi l’avviso'));
    // Una volta sola.
    await tester.click(find.text('Togli'));
    await tester.click(tester.block('Strofa 1'));
    expect(find.byType(Toast), findsNothing);
  });

  testWidgets('proiettore spento apposta: nessun avviso', (tester) async {
    final engine = FakeEngine()..setProjector(ProjectorStatus.off);
    await tester.openApp(
      engine: engine,
      settings: chosen.copyWith(projectorOn: false),
    );
    await project(tester);
    expect(find.byType(Toast), findsNothing);
  });

  testWidgets('un solo schermo, regia sullo schermo scelto, errore', (
    tester,
  ) async {
    final engine = FakeEngine()
      ..setProjector(
        ProjectorStatus.off,
        screens: FakeEngine.twoScreens.sublist(0, 1),
      );
    await tester.openApp(engine: engine);
    await openPage(tester);
    expect(find.text('C’è un solo schermo'), findsOneWidget);
    engine.setProjector(ProjectorStatus.onControlScreen);
    await tester.pumpAndSettle();
    expect(find.text('Sullo schermo scelto c’è la regia'), findsOneWidget);
    engine.setProjector(ProjectorStatus.failed, problem: 'File mancante');
    await tester.pumpAndSettle();
    expect(find.text('File mancante'), findsOneWidget);
  });

  testWidgets('il ripristino di una copia non cambia il proiettore', (
    tester,
  ) async {
    final engine = await tester.openApp(settings: chosen);
    await tester.click(tester.button('Apri le impostazioni'));
    await tester.click(find.text('Libreria'));
    await tester.click(find.text('Ripristina'));
    await tester.click(find.text('Scegli la copia'));
    expect(engine.saved['theme'], 'light');
    expect(engine.saved['projector_screen'], 'sala');
    expect(engine.projectorTargets, ['sala'], reason: 'non lampeggia');
  });

  group('finestra del proiettore', () {
    LiveState state({int index = 0, bool black = false}) => LiveState(
      rev: 1,
      black: black,
      live: LiveItem(
        title: 'Canto',
        subtitle: '',
        index: index,
        slides: const [
          LiveSlide(label: 'Strofa 1', text: 'prima'),
          LiveSlide(label: 'Versetto 2', text: 'dopo', reference: 'Gv 1:2'),
        ],
      ),
    );

    Future<StreamController<LiveState>> open(WidgetTester tester) async {
      final states = StreamController<LiveState>();
      addTearDown(states.close);
      await tester.pumpWidget(ProjectorApp(states: states.stream));
      return states;
    }

    testWidgets('mostra la slide, il nero e l’ultima se cade il collegamento', (
      tester,
    ) async {
      final states = await open(tester);
      expect(find.byType(SlideWords), findsNothing);
      states.add(state());
      await tester.pumpAndSettle();
      expect(find.text('prima'), findsOneWidget);

      states.add(state(index: 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.byType(SlideWords), findsNWidgets(2), reason: 'dissolvenza');
      await tester.pumpAndSettle();
      expect(find.text('dopo'), findsOneWidget);
      expect(find.text('Gv 1:2'), findsOneWidget);
      expect(find.text('prima'), findsNothing);

      states.add(state(index: 1, black: true));
      await tester.pumpAndSettle();
      expect(find.byType(SlideWords), findsNothing);

      states
        ..add(state())
        ..addError('collegamento caduto');
      await tester.pumpAndSettle();
      expect(find.text('prima'), findsOneWidget);
    });

    testWidgets('niente cursore e niente dissolvenza se il sistema le evita', (
      tester,
    ) async {
      tester.platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(
        tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
      );
      final states = await open(tester);
      states.add(state());
      await tester.pump();
      states.add(state(index: 1));
      await tester.pump();
      await tester.pump();
      expect(find.byType(SlideWords), findsOneWidget);
      final region = tester.widget<MouseRegion>(find.byType(MouseRegion));
      expect(region.cursor, SystemMouseCursors.none);
    });

    test('si riconosce dagli argomenti', () {
      expect(ProjectorApp.handles(['--projector', '--port=1']), isTrue);
      expect(ProjectorApp.handles([]), isFalse);
    });
  });
}
