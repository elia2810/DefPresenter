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
    await tester.click(find.widgetWithText(NavItem, 'Schermo'));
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

    await tester.click(tester.button('Mostra le slide'));
    expect(engine.projectorTargets.last, isNull);
    expect(engine.saved['projector_on'], 'no');
    await tester.click(tester.button('Mostra le slide'));
    expect(engine.projectorTargets.last, 'sala');

    await tester.ensureVisible(find.text('Mostra i numeri sugli schermi'));
    await tester.pumpAndSettle();
    await tester.click(find.text('Mostra i numeri sugli schermi'));
    expect(engine.numbersShown, 1);
  });

  testWidgets('schermo libero quando non si presenta', (tester) async {
    final engine = await tester.openApp(settings: chosen, still: true);
    await openPage(tester);
    await tester.ensureVisible(find.text('Schermo libero'));
    await tester.pumpAndSettle();
    await tester.click(find.text('Schermo libero'));
    expect(
      AppSettings.fromMap(engine.saved).idle,
      isA<IdleScreen>()
          .having((i) => i.free, 'libero', isTrue)
          .having((i) => i.kind, 'sfondo', IdleKind.hills),
    );
    expect(find.text('Sul proiettore c’è Windows'), findsOneWidget);
    expect(engine.projectorTargets, ['sala'], reason: 'resta acceso');

    // Scegliendo uno sfondo si torna indietro.
    await tester.ensureVisible(find.text('Colline'));
    await tester.pumpAndSettle();
    await tester.click(find.text('Colline'));
    expect(AppSettings.fromMap(engine.saved).idle.free, isFalse);
    expect(find.text('Sul proiettore c’è lo sfondo'), findsOneWidget);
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
    await tester.click(find.text('Canti e Bibbia'));
    await tester.click(find.text('Ripristina'));
    await tester.click(find.text('Scegli la copia'));
    expect(engine.saved['theme'], 'light');
    expect(engine.saved['projector_screen'], 'sala');
    expect(engine.projectorTargets, ['sala'], reason: 'non lampeggia');
  });

  group('finestra del proiettore', () {
    LiveState state({
      int index = 0,
      bool black = false,
      Map<String, Object>? idle,
    }) => LiveState(
      rev: 1,
      black: black,
      idle: idle,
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

    Future<StreamController<LiveState>> open(
      WidgetTester tester, {
      void Function(bool covering)? cover,
    }) async {
      final states = StreamController<LiveState>();
      addTearDown(states.close);
      await tester.pumpWidget(
        ProjectorApp(
          states: states.stream,
          cover: (covering) async => cover?.call(covering),
        ),
      );
      return states;
    }

    testWidgets('mostra la slide, il nero e l’ultima se cade il collegamento', (
      tester,
    ) async {
      final states = await open(tester);
      expect(find.byType(SlideElements), findsNothing);
      states.add(state());
      await tester.pumpAndSettle();
      expect(find.text('prima'), findsOneWidget);

      states.add(state(index: 1));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      expect(find.text('prima'), findsOneWidget, reason: 'dissolvenza');
      expect(find.text('dopo'), findsOneWidget);
      expect(find.byType(SlideElements), findsOneWidget);
      await tester.pumpAndSettle();
      expect(find.text('dopo'), findsOneWidget);
      expect(find.text('Gv 1:2'), findsOneWidget);
      expect(find.text('prima'), findsNothing);

      states.add(state(index: 1, black: true));
      await tester.pumpAndSettle();
      expect(find.byType(SlideElements), findsNothing);

      states
        ..add(state())
        ..addError('collegamento caduto');
      await tester.pumpAndSettle();
      expect(find.text('prima'), findsOneWidget);
    });

    testWidgets('schermo libero: copre solo mentre si presenta', (
      tester,
    ) async {
      const free = {'free': true, 'kind': 'hills', 'moving': false};
      final covers = <bool>[];
      final states = await open(
        tester,
        cover: (covering) {
          covers.add(covering);
          // La slide è già disegnata quando la finestra compare.
          if (covering) expect(find.byType(SlideStage), findsOneWidget);
        },
      );
      Future<void> send(LiveState state) async {
        states.add(state);
        await tester.pumpAndSettle();
      }

      const nothing = LiveState(rev: 1, black: false, idle: free);
      await send(nothing);
      expect(covers, isEmpty, reason: 'nasce invisibile');
      expect(find.byType(SlideStage), findsNothing);

      await send(state(idle: free));
      expect(covers, [true]);
      await send(state(index: 1, idle: free));
      expect(covers, [true], reason: 'è già lì');
      await send(nothing);
      expect(covers, [true, false]);
      await send(state(idle: free, black: true));
      expect(covers.last, isTrue, reason: 'il nero copre');

      // Tolto subito, prima di comparire: resta invisibile.
      await send(nothing);
      covers.clear();
      states
        ..add(state(idle: free))
        ..add(nothing);
      await tester.pumpAndSettle();
      expect(covers, isNot(contains(true)));
    });

    testWidgets('con lo schermo d’attesa copre sempre', (tester) async {
      final covers = <bool>[];
      final states = await open(tester, cover: covers.add);
      states.add(
        const LiveState(
          rev: 1,
          black: false,
          idle: {'kind': 'hills', 'moving': false},
        ),
      );
      await tester.pumpAndSettle();
      expect(covers, [true]);
      // Scelto lo schermo libero mentre non si presenta, se ne va subito.
      states.add(const LiveState(rev: 2, black: false, idle: {'free': true}));
      await tester.pumpAndSettle();
      expect(covers, [true, false]);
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
      expect(find.byType(SlideElements), findsOneWidget);
      final region = tester.widget<MouseRegion>(find.byType(MouseRegion));
      expect(region.cursor, SystemMouseCursors.none);
    });

    test('si riconosce dagli argomenti', () {
      expect(ProjectorApp.handles(['--projector', '--port=1']), isTrue);
      expect(ProjectorApp.handles([]), isFalse);
    });
  });
}
