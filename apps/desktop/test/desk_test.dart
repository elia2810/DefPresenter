import 'package:defpresenter_desktop/src/state/mode.dart';
import 'package:defpresenter_desktop/src/state/navigation.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

/// La scelta dell'aspetto, e le stesse cose fatte da scrivania.
void main() {
  const desk = AppSettings(appearance: Appearance(look: AppLook.desk));

  AppLook look(WidgetTester tester) =>
      PresenterTheme.of(tester.element(find.byType(Scaffold))).shape.look;

  Finder tab(String label) => find.descendant(
    of: find.byType(DeskTabs<Section>),
    matching: find.text(label),
  );

  Finder splitter(String label) =>
      find.byWidgetPredicate((w) => w is Splitter && w.semanticLabel == label);

  Finder row(String title) =>
      find.byWidgetPredicate((w) => w is ListRow && w.title == title);

  Future<void> shortcut(WidgetTester tester, LogicalKeyboardKey key) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(key);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pumpAndSettle();
  }

  group('la scelta', () {
    testWidgets('al primo avvio la chiede, e si vede subito', (tester) async {
      final engine = await tester.openApp(settings: AppSettings.fromMap({}));
      expect(find.text('Come userai DefPresenter?'), findsOneWidget);
      expect(look(tester), AppLook.simple);

      await tester.click(find.text('Completa'));
      expect(look(tester), AppLook.desk);
      expect(engine.saved['look'], isNull, reason: 'non ha ancora confermato');

      await tester.click(find.text('Inizia con Completa'));
      expect(find.text('Come userai DefPresenter?'), findsNothing);
      expect(engine.saved['look'], 'desk');
      expect(AppSettings.fromMap(engine.saved).asksLook, isFalse);
    });

    testWidgets('finché è aperta i tasti non proiettano', (tester) async {
      final engine = await tester.openApp(settings: AppSettings.fromMap({}));
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(engine.commands, isEmpty);
      expect(find.text('Come userai DefPresenter?'), findsOneWidget);
    });

    testWidgets('poi si cambia nelle impostazioni', (tester) async {
      final engine = await tester.openApp();
      expect(find.text('Come userai DefPresenter?'), findsNothing);
      await tester.click(tester.button('Apri le impostazioni'));
      await tester.click(find.text('Passa a Completa'));
      expect(look(tester), AppLook.simple, reason: 'prima dice cosa cambia');
      await tester.click(
        find.widgetWithText(AppButton, 'Passa a Completa').last,
      );
      expect(look(tester), AppLook.desk);
      expect(engine.saved['look'], 'desk');
      expect(find.text('Ora sei in Completa'), findsOneWidget);
      // La sezione resta quella, e dall'avviso si torna indietro subito.
      await tester.click(find.text('Torna a Semplice'));
      expect(look(tester), AppLook.simple);
      expect(tester.button('Torna ai canti'), findsOneWidget);
    });

    testWidgets('cambiarlo non butta il canto che si sta scrivendo', (
      tester,
    ) async {
      await tester.openApp();
      await tester.click(row('Canto di esempio'));
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();
      await tester.click(find.text('Testo intero'));
      await tester.enterText(tester.field('Testo'), 'appena scritto');
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      final mode = tester.container.read(modeQuestionProvider.notifier);
      for (final other in [AppMode.full, AppMode.simple]) {
        mode
          ..ask(other)
          ..go();
        await tester.pumpAndSettle();
        expect(look(tester), other.look);
        expect(
          tester.widget<TextField>(tester.field('Testo')).controller!.text,
          'appena scritto',
          reason: other.label,
        );
      }
    });

    testWidgets('ci sta anche in una finestra piccola', (tester) async {
      await tester.openApp(
        settings: AppSettings.fromMap({}),
        size: const Size(640, 480),
      );
      await tester.ensureVisible(find.text('Inizia con Semplice'));
      await tester.pumpAndSettle();
      await tester.click(find.text('Inizia con Semplice'));
      expect(tester.takeException(), isNull);
    });
  });

  test('una copia di un altro PC non rifà la domanda', () {
    const here = AppSettings(
      appearance: Appearance(look: AppLook.desk),
      deskColumns: DeskColumns(250, 400),
    );
    final old = AppSettings.fromMap({'theme': 'light'}).withHardwareOf(here);
    expect(old.asksLook, isFalse);
    expect(old.appearance.look, AppLook.desk);
    expect(old.appearance.brightness, Brightness.light);
    expect(old.deskColumns, here.deskColumns);

    final recent = AppSettings.fromMap({'look': 'classic'});
    expect(recent.toMap()['look'], 'simple', reason: 'si chiamava così');
    expect(recent.withHardwareOf(here).appearance.look, AppLook.simple);
  });

  group('da scrivania', () {
    testWidgets('dal canto allo schermo', (tester) async {
      final engine = await tester.openApp(settings: desk);
      expect(find.byType(SideButton), findsNothing);
      await tester.click(row('Canto di esempio'));
      await tester.click(tester.block('Ritornello').first);
      expect(engine.commands, ['song 5 1']);
      // Nell'elenco, sul blocco. Nel riquadro c'è il nome della strofa.
      expect(find.widgetWithText(LiveTag, 'In proiezione'), findsNWidgets(2));
      expect(find.widgetWithText(LiveTag, 'Ritornello'), findsOneWidget);
      expect(
        find.text('In proiezione: Ritornello, Canto di esempio'),
        findsOneWidget,
      );

      await tester.click(tester.button('Avanti, Strofa 2'));
      expect(engine.state.live!.index, 2);
      await tester.click(find.text('Togli'));
      expect(engine.state.live, isNull);
      expect(row('Canto di esempio'), findsOneWidget);
    });

    testWidgets('le schede e Ctrl con un numero', (tester) async {
      await tester.openApp(settings: desk);
      await tester.click(tab('Bibbia'));
      expect(tester.container.read(sectionProvider), Section.bible);
      expect(find.byType(GridCell), findsWidgets);
      await shortcut(tester, LogicalKeyboardKey.digit3);
      expect(tester.container.read(sectionProvider), Section.themes);
      await shortcut(tester, LogicalKeyboardKey.digit4);
      expect(tester.container.read(sectionProvider), Section.settings);
      expect(find.text('Sfondo'), findsNothing, reason: 'qui non si vede');
      await shortcut(tester, LogicalKeyboardKey.digit1);
      expect(tester.container.read(sectionProvider), Section.songs);
    });

    testWidgets('clic destro su un canto che non è aperto', (tester) async {
      final engine = await tester.openApp(settings: desk);
      await tester.click(row('Canto di esempio'));
      await tester.tap(row('Canto di lode'), buttons: kSecondaryButton);
      await tester.pumpAndSettle();
      expect(engine.commands, isEmpty);
      expect(tester.widget<ListRow>(row('Canto di esempio')).selected, isTrue);

      await tester.click(find.text('Modifica'));
      expect(find.text('Modifica canto'), findsOneWidget);
      expect(
        tester.widget<TextField>(tester.field('Titolo')).controller!.text,
        'Canto di lode',
      );
      // Mentre si scrive l'elenco resta in vista ma non porta via.
      await tester.tap(row('Canto di Natale'), warnIfMissed: false);
      await tester.pumpAndSettle();
      expect(find.text('Modifica canto'), findsOneWidget);
      final focus = Focus.of(
        tester.element(
          find
              .descendant(
                of: row('Canto di Natale'),
                matching: find.byType(CustomPaint),
              )
              .first,
        ),
      );
      expect(focus.canRequestFocus, isFalse, reason: 'nemmeno con Tab');
    });

    testWidgets('F2 modifica il canto aperto', (tester) async {
      await tester.openApp(settings: desk);
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();
      expect(find.text('Modifica canto'), findsNothing);
      await tester.click(row('Canto di esempio'));
      await tester.sendKeyEvent(LogicalKeyboardKey.f2);
      await tester.pumpAndSettle();
      expect(find.text('Modifica canto'), findsOneWidget);
    });

    testWidgets('le larghezze si trascinano e si salvano una volta', (
      tester,
    ) async {
      final engine = await tester.openApp(settings: desk);
      final before = tester.getSize(row('Canto di esempio')).width;
      await tester.drag(splitter('Larghezza dell’elenco'), const Offset(40, 0));
      await tester.pumpAndSettle();
      final after = tester.getSize(row('Canto di esempio')).width;
      expect(after, greaterThan(before));
      expect(engine.saved['desk_columns'], '${after.round()},340,170');

      // Non si può nascondere un riquadro.
      await tester.drag(
        splitter('Larghezza dell’elenco'),
        const Offset(-900, 0),
      );
      await tester.pumpAndSettle();
      expect(engine.saved['desk_columns'], '200,340,170');
    });

    testWidgets('ogni sezione si apre a ogni misura di finestra', (
      tester,
    ) async {
      for (final size in const [
        Size(640, 480),
        Size(899, 560),
        Size(900, 520),
        Size(1280, 764),
        Size(2560, 1400),
      ]) {
        for (final list in [false, true]) {
          await tester.openApp(
            size: size,
            settings: desk.copyWith(bibleAsList: list),
            still: true,
          );
          await tester.click(row('Canto di esempio'));
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
          await tester.click(tab('Bibbia'));
          await tester.click(tab('Temi'));
          expect(tester.takeException(), isNull, reason: '$size temi');
          await tester.click(tab('Impostazioni'));
          for (final page in SettingsPage.of(AppMode.full)) {
            await tester.ensureVisible(find.text(page.label).first);
            await tester.pumpAndSettle();
            await tester.click(find.widgetWithText(NavItem, page.label));
            expect(
              tester.takeException(),
              isNull,
              reason: '$size ${page.name}',
            );
          }
        }
      }
    });

    testWidgets('senza canti né Bibbie lo dice', (tester) async {
      await tester.openApp(
        settings: desk,
        engine: FakeEngine(songs: [], bibles: []),
      );
      expect(find.text('Ancora nessun canto'), findsOneWidget);
      await tester.click(tab('Bibbia'));
      expect(find.text('Ancora nessuna Bibbia'), findsOneWidget);
    });
  });

  for (final look in AppLook.values) {
    testWidgets('testo o slide, ${look.mode.label}', (tester) async {
      final engine = await tester.openApp(
        settings: AppSettings(appearance: Appearance(look: look)),
      );
      await tester.click(row('Canto di esempio'));
      expect(find.byType(TextBlock), findsWidgets);

      await tester.click(find.text('Slide'));
      expect(engine.saved['song_view'], 'slides');
      expect(find.byType(TextBlock), findsNothing);
      final cards = find.byType(SlideCard);
      expect(cards, findsWidgets);
      await tester.click(cards.at(1));
      expect(engine.commands, ['song 5 1']);
      expect(tester.widget<SlideCard>(cards.at(1)).status, BlockStatus.live);
      await tester.click(cards.at(1));
      expect(engine.commands, ['song 5 1', 'clear']);
    });
  }
}
