import 'dart:async';

import 'package:defpresenter_desktop/src/songs/category_list.dart';
import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/categories.dart';
import 'package:defpresenter_desktop/src/state/importer.dart';
import 'package:defpresenter_desktop/src/state/navigation.dart';
import 'package:defpresenter_desktop/src/state/picks.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:defpresenter_desktop/src/state/songs.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind, kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'library_test.dart' show importSong;
import 'support.dart';

/// Categorie e scaletta, nei due aspetti.
void main() {
  Future<FakeEngine> full() async {
    final engine = FakeEngine();
    await engine.fillCategories();
    return engine;
  }

  AppSettings settings(AppLook look) =>
      AppSettings(appearance: Appearance(look: look));

  /// Una riga dell'elenco, non della scaletta: lì davanti c'è un numero.
  Finder row(String title) => find.byWidgetPredicate(
    (w) =>
        w is ListRow &&
        w.title == title &&
        (w.leading == null || w.leading is CheckMark),
  );
  Finder inSetlist(String title) => find.byWidgetPredicate(
    (w) => w is ListRow && w.title == title && w.leading is SizedBox,
  );

  /// Nella Semplice "Tutti i canti" è solo "Tutti".
  Finder category(String name) => find.byElementPredicate((element) {
    final w = element.widget;
    if (w is NavItem) return w.label == name;
    return w is CategoryChip &&
        w.label == (name == 'Tutti i canti' ? 'Tutti' : name) &&
        element.findAncestorWidgetOfExactType<CategoryChips>() != null;
  });

  Finder inModal(String category) => find.descendant(
    of: find.byType(ModalLayer),
    matching: find.widgetWithText(CategoryChip, category),
  );

  Future<List<int>> setlist(FakeEngine engine) async => [
    for (final song in await engine.setlist()) song.id,
  ];
  List<int> listed(WidgetTester tester) => [
    for (final song in tester.container.read(songsProvider).value!) song.id,
  ];

  /// Trascina a passi, come farebbe una mano.
  Future<void> drag(WidgetTester tester, Finder from, Offset to) async {
    final start = tester.getTopLeft(from) + const Offset(60, 14);
    final mouse = await tester.startGesture(
      start,
      kind: PointerDeviceKind.mouse,
    );
    for (var i = 1; i <= 10; i++) {
      await mouse.moveTo(Offset.lerp(start, to, i / 10)!);
      await tester.pump(const Duration(milliseconds: 16));
    }
    await mouse.up();
    await tester.pumpAndSettle();
  }

  Future<void> withKey(
    WidgetTester tester,
    LogicalKeyboardKey key,
    Future<void> Function() action,
  ) async {
    await tester.sendKeyDownEvent(key);
    await action();
    await tester.sendKeyUpEvent(key);
    await tester.pumpAndSettle();
  }

  for (final look in AppLook.values) {
    group('${look.mode.label}, ${look.label}', () {
      testWidgets('si crea una categoria e ci si mettono i canti', (
        tester,
      ) async {
        final engine = await tester.openApp(settings: settings(look));
        await tester.click(tester.button('Nuova categoria'));
        await tester.enterText(tester.field('Nome'), 'Natale');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(find.byType(ModalLayer), findsNothing);
        expect(listed(tester), isEmpty, reason: 'si apre, ed è vuota');

        await tester.click(find.text('Aggiungi canti').last);
        final modal = find.byType(ModalLayer);
        await tester.enterText(
          find.descendant(of: modal, matching: find.byType(TextField)),
          'canto di',
        );
        await tester.pumpAndSettle();
        await tester.click(
          find.descendant(of: modal, matching: row('Canto di Natale')),
        );
        await tester.click(
          find.descendant(of: modal, matching: row('Canto di lode')),
        );
        await tester.click(
          find.descendant(of: modal, matching: row('Canto di lode')),
        );
        // Mentre è aperta la barra spaziatrice non proietta.
        expect(engine.commands, isEmpty);
        await tester.click(find.text('Fatto'));
        expect(listed(tester), [7]);
        if (look != AppLook.simple) {
          expect(tester.widget<NavItem>(category('Natale')).trailing, '1');
        }
        await tester.click(category('Tutti i canti'));
        expect(listed(tester), hasLength(8));
      });

      testWidgets('un canto trascinato entra nella categoria', (tester) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
        );
        await drag(
          tester,
          row('Canto breve'),
          tester.getCenter(category('Natale')),
        );
        expect(engine.inCategory[3], {7, 1});
        expect(tester.container.read(openSongProvider), isNull);
        // Trascinato fuori non succede nulla.
        await drag(tester, row('Canto breve'), const Offset(3, 3));
        expect(engine.inCategory[3], {7, 1});
      });

      testWidgets('cambiare nome ed eliminare una categoria', (tester) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
        );
        Future<void> menu(String name, String action) async {
          await tester.tap(category(name), buttons: kSecondaryButton);
          await tester.pumpAndSettle();
          await tester.click(find.text(action));
        }

        await menu('Lode', 'Cambia nome…');
        await tester.enterText(tester.field('Nome'), 'Natale');
        await tester.click(find.text('Salva'));
        expect(find.textContaining('C’è già'), findsOneWidget);
        await tester.enterText(tester.field('Nome'), 'Inni');
        await tester.click(find.text('Salva'));
        expect(category('Inni'), findsOneWidget);

        await tester.click(category('Inni'));
        await menu('Inni', 'Elimina…');
        expect(find.text('I canti restano in libreria.'), findsOneWidget);
        await tester.click(find.text('Elimina'));
        expect(category('Inni'), findsNothing);
        expect(listed(tester), hasLength(8), reason: 'si torna a tutti');
        expect(await engine.songCount(), 8);
      });

      testWidgets('la scaletta si riempie, si riordina e si svuota', (
        tester,
      ) async {
        final engine = await tester.openApp(settings: settings(look));
        expect(find.textContaining('Trascina qui i canti'), findsOneWidget);
        await tester.click(
          tester.button('Aggiungi alla scaletta: Canto breve'),
        );
        await drag(
          tester,
          row('Canto di lode'),
          tester.getCenter(find.textContaining('Svuota')) +
              const Offset(-60, 200),
        );
        expect(await setlist(engine), [1, 6]);
        // Sopra la prima riga.
        await drag(
          tester,
          row('Canto di Natale'),
          tester.getCenter(inSetlist('Canto breve')),
        );
        expect(await setlist(engine), [7, 1, 6]);
        expect(engine.commands, isEmpty);

        // Il primo sull'ultimo prende il suo posto.
        await drag(
          tester,
          inSetlist('Canto di Natale'),
          tester.getCenter(inSetlist('Canto di lode')),
        );
        expect(await setlist(engine), [1, 6, 7]);

        // Con la tastiera, più volte di fila sullo stesso canto.
        await tester.click(inSetlist('Canto di Natale'));
        await withKey(tester, LogicalKeyboardKey.altLeft, () async {
          Focus.of(
            tester.element(
              find
                  .descendant(
                    of: inSetlist('Canto di Natale'),
                    matching: find.byType(CustomPaint),
                  )
                  .first,
            ),
          ).requestFocus();
          await tester.pump();
          for (var i = 0; i < 3; i++) {
            await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
            await tester.pumpAndSettle();
          }
        });
        expect(await setlist(engine), [7, 1, 6]);
        expect(engine.commands, isEmpty, reason: 'le frecce non proiettano');

        await tester.click(tester.button('Togli dalla scaletta: Canto breve'));
        expect(await setlist(engine), [7, 6]);
        await tester.click(find.text('Svuota'));
        expect(await setlist(engine), isEmpty);
        await tester.click(find.text('Annulla'));
        expect(await setlist(engine), [7, 6]);
      });

      testWidgets('alla fine Avanti apre il canto dopo senza proiettarlo', (
        tester,
      ) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
        );
        await engine.showSong(4, 3);
        await tester.pumpAndSettle();
        engine.commands.clear();
        Future<void> forward() async {
          await tester.sendKeyEvent(LogicalKeyboardKey.space);
          await tester.pumpAndSettle();
        }

        await forward();
        expect(engine.state.live!.index, 4);
        // Si è alla Bibbia: si torna ai canti, e lo schermo resta com'è.
        tester.container.read(sectionProvider.notifier).goTo(Section.bible);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NextButton>(find.byType(NextButton)).title,
          'Apri',
        );
        await forward();
        expect(engine.commands, ['next']);
        expect(engine.state.live!.songId, 4);
        expect(tester.container.read(openSongProvider), 5);
        expect(tester.container.read(sectionProvider), Section.songs);
        final next = tester.widget<NextButton>(find.byType(NextButton));
        expect((next.title, next.detail), ('Proietta', 'Canto di esempio'));

        await forward();
        expect(engine.commands, ['next', 'song 5 0']);
        expect(engine.state.live!.songId, 5);

        // Dopo l'ultimo non c'è altro.
        await engine.showSong(6, 4);
        await tester.pumpAndSettle();
        expect(
          tester.widget<NextButton>(find.byType(NextButton)).onTap,
          isNull,
        );
        await forward();
        expect(engine.state.live!.songId, 6);
      });

      testWidgets('un canto fuori dalla scaletta finisce e basta', (
        tester,
      ) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
        );
        await engine.showSong(1, 4);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.space);
        await tester.pumpAndSettle();
        expect(tester.container.read(openSongProvider), isNull);
        expect(engine.state.live!.songId, 1);
      });

      testWidgets('le categorie di un canto aperto', (tester) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
        );
        await tester.click(row('Canto di esempio'));
        await tester.click(find.text('Lode, Adorazione'));
        await tester.click(find.widgetWithText(CategoryChip, 'Lode'));
        await tester.enterText(tester.field('Nuova categoria'), 'Battesimi');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(engine.inCategory[1], isNot(contains(5)));
        expect(engine.inCategory[5], {5});
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(find.text('Adorazione, Battesimi'), findsOneWidget);
      });

      testWidgets('un canto nuovo entra nella categoria aperta', (
        tester,
      ) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
        );
        await tester.click(category('Santa Cena'));
        await tester.click(tester.button('Aggiungi un canto'));
        await tester.click(find.text('Scrivi un canto'));
        await tester.enterText(tester.field('Titolo'), 'Pane di esempio');
        await tester.pumpAndSettle();
        await tester.click(find.text('Salva'));
        expect(engine.inCategory[4], {9});
        expect(listed(tester), [9]);
      });

      testWidgets('importare direttamente in una categoria', (tester) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
        );
        final import = engine.nextImport = FakeImport(
          songs: [importSong('Uno', ImportStatus.new_)],
        );
        await tester.click(category('Natale'));
        await tester.click(tester.button('Aggiungi un canto'));
        expect(find.text('In «Natale»'), findsNWidgets(2));
        await tester.click(find.text('Importa file'));
        CategoryChip chip(String name) =>
            tester.widget<CategoryChip>(inModal(name));
        expect(chip('Natale').selected, isTrue);
        expect(chip('Lode').selected, isFalse);
        await tester.enterText(tester.field('Nuova categoria'), 'Dicembre');
        await tester.testTextInput.receiveAction(TextInputAction.done);
        await tester.pumpAndSettle();
        expect(chip('Dicembre').selected, isTrue);
        expect(await engine.categories(), hasLength(4), reason: 'non ancora');
        await tester.click(find.text('Importa 1 canto'));
        expect(import.categories, ['Natale', 'Dicembre']);
        expect(
          find.text('1 canto in più, canti messi in «Natale» e «Dicembre»'),
          findsOneWidget,
        );
        expect(listed(tester), [7, 9]);
      });

      testWidgets('quelli che ci sono già si possono mettere in categoria', (
        tester,
      ) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
        );
        final import = engine.nextImport = FakeImport(
          songs: [importSong('Canto breve', ImportStatus.same)],
        );
        unawaited(
          tester.container.read(importerProvider.notifier).start(['x']),
        );
        await tester.pumpAndSettle();
        expect(find.text('Li hai già tutti'), findsOneWidget);
        final button = find.widgetWithText(AppButton, 'Metti in categoria');
        expect(tester.widget<AppButton>(button).onTap, isNull);
        await tester.click(inModal('Natale'));
        await tester.click(button);
        expect(import.categories, ['Natale']);
        expect(
          find.text('Li avevi già tutti, canti messi in «Natale»'),
          findsOneWidget,
        );
      });

      testWidgets('più canti insieme, con Ctrl e Maiusc', (tester) async {
        final engine = await tester.openApp(
          settings: settings(look),
          engine: await full(),
        );
        List<int>? picks() => tester.container.read(songPicksProvider);
        await withKey(tester, LogicalKeyboardKey.controlLeft, () async {
          await tester.click(row('Canto breve'));
          await tester.click(row('Canto della sera'));
        });
        expect(picks(), [1, 3]);
        await withKey(tester, LogicalKeyboardKey.shiftLeft, () async {
          await tester.click(row('Canto di esempio'));
        });
        expect(picks(), [3, 4, 5]);

        // Trascinandone uno vanno tutti. Nella Semplice, mentre si sceglie, al
        // posto delle categorie c'è il pulsante in fondo.
        if (look != AppLook.simple) {
          await drag(
            tester,
            row('Canto di apertura'),
            tester.getCenter(category('Natale')),
          );
          expect(engine.inCategory[3], {7, 3, 4, 5});
        }

        // Il primo Esc smette di scegliere, lo schermo non cambia.
        await engine.showSong(1, 0);
        await tester.pumpAndSettle();
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(picks(), isNull);
        expect(engine.state.live, isNotNull);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pumpAndSettle();
        expect(engine.state.live, isNull);
      });
    });
  }

  testWidgets('Classico: si scelgono con le caselle', (tester) async {
    final engine = await tester.openApp(engine: await full());
    await tester.click(find.text('Seleziona'));
    await tester.click(row('Inno di esempio'));
    await tester.click(row('Canto breve'));
    expect(find.text('2 scelti'), findsOneWidget);
    expect(find.byType(CheckMark), findsNWidgets(8));
    await tester.click(find.text('Metti in categoria'));
    await tester.click(find.widgetWithText(CategoryChip, 'Santa Cena'));
    expect(engine.inCategory[4], {8, 1});
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    await tester.click(find.text('In scaletta'));
    expect(await setlist(engine), [4, 5, 6, 8, 1]);
    expect(find.byType(CheckMark), findsNothing);
  });

  testWidgets('da scrivania: i canti scelti stanno al posto di quello aperto', (
    tester,
  ) async {
    final engine = await tester.openApp(
      settings: settings(AppLook.desk),
      engine: await full(),
    );
    await tester.click(row('Canto breve'));
    await withKey(tester, LogicalKeyboardKey.controlLeft, () async {
      await tester.click(row('Canto di Natale'));
    });
    expect(find.text('2 canti scelti'), findsOneWidget);
    await tester.click(find.widgetWithText(CategoryChip, 'Santa Cena'));
    expect(engine.inCategory[4], {1, 7});
    // Il menu vale per tutti e due.
    await tester.tap(row('Canto breve'), buttons: kSecondaryButton);
    await tester.pumpAndSettle();
    expect(find.text('Modifica'), findsNothing);
    await tester.click(find.text('Elimina 2 canti…'));
    await tester.click(find.text('Elimina'));
    expect(await engine.songCount(), 6);
    expect(tester.container.read(songPicksProvider), isNull);

    // Un clic semplice apre, come sempre.
    await withKey(tester, LogicalKeyboardKey.controlLeft, () async {
      await tester.click(row('Canto di lode'));
      await tester.click(row('Canto di apertura'));
    });
    await tester.click(row('Canto della sera'));
    expect(tester.container.read(songPicksProvider), isNull);
    expect(tester.container.read(openSongProvider), 3);
  });

  testWidgets('senza posto per la scaletta la si trova nel menu', (
    tester,
  ) async {
    for (final look in AppLook.values) {
      final engine = await tester.openApp(
        settings: settings(look),
        engine: await full(),
        size: const Size(620, 600),
      );
      expect(find.byType(NavItem), findsNothing);
      final simple = look == AppLook.simple;
      if (!simple) {
        await tester.click(tester.button('Categoria: Tutti i canti'));
      }
      await tester.click(find.text('Natale'));
      expect(listed(tester), [7]);
      if (!simple) await tester.click(tester.button('Categoria: Natale'));
      await tester.click(find.text('Scaletta'));
      expect(inSetlist('Canto di lode'), findsOneWidget);
      await tester.click(
        tester.button('Togli dalla scaletta: Canto di apertura'),
      );
      expect(await setlist(engine), [5, 6]);
      await tester.click(inSetlist('Canto di lode'));
      expect(tester.container.read(openSongProvider), 6);
      expect(tester.takeException(), isNull);
      if (simple) await tester.click(tester.button('Chiudi il canto'));
      // Allargando la finestra torna l'elenco, con la scaletta di fianco.
      tester.view.physicalSize = const Size(1280, 764);
      await tester.pumpAndSettle();
      expect(row('Canto breve'), findsOneWidget);
      expect(
        tester.container.read(songGroupProvider),
        SongGroup.setlist,
        reason: 'tornando piccola si ritrova dov’era',
      );
    }
  });

  testWidgets('in una finestra media la scaletta sta tra le categorie', (
    tester,
  ) async {
    final engine = await tester.openApp(
      engine: await full(),
      size: const Size(760, 760),
    );
    await drag(
      tester,
      row('Canto breve'),
      tester.getCenter(category('Scaletta')),
    );
    expect(await setlist(engine), [4, 5, 6, 1]);
    await tester.click(category('Scaletta'));
    expect(inSetlist('Canto breve'), findsOneWidget);
    expect(row('Canto di Natale'), findsNothing);
    await tester.click(find.text('Svuota'));
    expect(await setlist(engine), isEmpty);
  });

  testWidgets('se la scaletta non si salva resta quella di prima', (
    tester,
  ) async {
    final engine = await tester.openApp(engine: await full());
    engine.failure = 'Disco pieno';
    await tester.click(tester.button('Aggiungi alla scaletta: Canto breve'));
    expect(find.text('Disco pieno'), findsOneWidget);
    expect(await setlist(engine), [4, 5, 6]);
    expect(inSetlist('Canto breve'), findsNothing);
  });
}
