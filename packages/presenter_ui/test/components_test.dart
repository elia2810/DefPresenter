import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/gallery.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

void main() {
  testWidgets('blocco: stato, tocco e nome per i lettori di schermo', (
    tester,
  ) async {
    var taps = 0;
    Widget block(BlockStatus status) => themed(
      Center(
        child: TextBlock(
          label: 'Strofa 1',
          text: 'Testo',
          status: status,
          onTap: () => taps++,
        ),
      ),
    );

    await tester.pumpWidget(block(BlockStatus.idle));
    expect(find.text('In proiezione'), findsNothing);
    await tester.tap(find.text('Testo'));
    expect(taps, 1);

    await tester.pumpWidget(block(BlockStatus.live));
    await tester.pumpAndSettle();
    expect(find.text('In proiezione'), findsOneWidget);
    expect(
      tester.getSemantics(find.byType(TextBlock)),
      isSemantics(isButton: true, isSelected: true),
    );

    await tester.pumpWidget(block(BlockStatus.black));
    expect(find.text('Schermo nero'), findsOneWidget);
  });

  testWidgets('doppio clic: il primo risponde subito', (tester) async {
    final log = <String>[];
    await tester.pumpWidget(
      themed(
        Center(
          child: VerseRow(
            number: '16',
            text: 'Testo',
            onTap: () => log.add('uno'),
            onDoubleTap: () => log.add('due'),
          ),
        ),
      ),
    );
    final row = find.text('Testo');
    await tester.tap(row);
    expect(log, ['uno']);
    // Un secondo clic lontano nel tempo ricomincia da capo.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(row);
    expect(log, ['uno', 'uno']);
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tap(row);
    expect(log, ['uno', 'uno', 'uno', 'due']);
    // Tre clic di fila non proiettano due volte.
    await tester.tap(row);
    expect(log.where((l) => l == 'due'), hasLength(1));
  });

  testWidgets('le schede cambiano versione, il menu ne mette una nuova', (
    tester,
  ) async {
    int? chosen;
    (int, int)? replaced;
    await tester.pumpWidget(
      themed(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: 330,
            child: SourceTabs(
              tabs: const [(1, 'UNO'), (2, 'DUE')],
              value: 1,
              options: const [
                MenuOption(value: 1, label: 'Prima'),
                MenuOption(value: 2, label: 'Seconda'),
                MenuOption(value: 3, label: 'Terza'),
              ],
              onChanged: (v) => chosen = v,
              onReplace: (tab, v) => replaced = (tab, v),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('DUE'));
    expect(chosen, 2);
    await tester.tap(find.bySemanticsLabel('Cambia DUE'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Terza'));
    await tester.pumpAndSettle();
    expect(replaced, (1, 3));
    expect(find.text('Terza'), findsNothing);
  });

  testWidgets('i pulsanti funzionano da tastiera', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      themed(
        Center(
          child: AppButton(label: 'Importa', onTap: () => taps++),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(taps, 1);
  });

  testWidgets('un pulsante disattivato non fa nulla', (tester) async {
    await tester.pumpWidget(
      themed(const Center(child: AppButton(label: 'Avanti', onTap: null))),
    );
    await tester.tap(find.text('Avanti'), warnIfMissed: false);
    expect(
      tester.getSemantics(find.byType(AppButton)),
      isSemantics(isButton: true, hasEnabledState: true, isEnabled: false),
    );
  });

  testWidgets('selettore e interruttore comunicano la scelta', (tester) async {
    String? choice;
    bool? on;
    await tester.pumpWidget(
      themed(
        Column(
          children: [
            SegmentedSelector(
              options: const {'a': 'Scuro', 'b': 'Chiaro'},
              value: 'a',
              onChanged: (v) => choice = v,
            ),
            AppSwitch(
              value: false,
              semanticLabel: 'Collegamento',
              onChanged: (v) => on = v,
            ),
          ],
        ),
      ),
    );
    await tester.tap(find.text('Chiaro'));
    await tester.tap(find.byType(AppSwitch));
    expect(choice, 'b');
    expect(on, isTrue);
    expect(
      tester.getSemantics(find.byType(AppSwitch)),
      isSemantics(
        label: 'Collegamento',
        hasToggledState: true,
        isToggled: false,
      ),
    );
  });

  testWidgets('il campo di ricerca riceve il testo', (tester) async {
    final values = <String>[];
    await tester.pumpWidget(
      themed(SearchField(hint: 'Titolo o parole', onChanged: values.add)),
    );
    expect(find.text('Titolo o parole'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'stelle');
    expect(values, ['stelle']);
  });

  testWidgets('il menu si usa da tastiera e si chiude da solo', (tester) async {
    int choice = 1;
    final outside = <LogicalKeyboardKey>[];
    await tester.pumpWidget(
      themed(
        StatefulBuilder(
          builder: (context, setState) => Focus(
            onKeyEvent: (_, event) {
              outside.add(event.logicalKey);
              return KeyEventResult.ignored;
            },
            child: Center(
              child: MenuButton(
                label: 'Apri',
                value: choice,
                onSelected: (v) => setState(() => choice = v),
                options: const [
                  MenuOption(value: 1, label: 'Uno'),
                  MenuOption(value: 2, label: 'Due'),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Apri'));
    await tester.pumpAndSettle();
    expect(find.text('Due'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(choice, 2);
    expect(find.text('Due'), findsNothing);
    expect(outside, isEmpty, reason: 'i tasti del menu non escono dal menu');

    for (final close in [
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
      () => tester.tapAt(const Offset(5, 5)),
    ]) {
      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();
      expect(find.text('Uno'), findsOneWidget);
      await close();
      await tester.pumpAndSettle();
      expect(find.text('Uno'), findsNothing);
      expect(choice, 2);
    }
  });

  testWidgets('la pagina di prova si apre in ogni sezione e misura', (
    tester,
  ) async {
    for (final size in const [
      Size(1280, 764),
      Size(1000, 640),
      Size(760, 700),
      Size(411, 860),
    ]) {
      tester.setWindow(size);
      for (final section in [0, 1, 2]) {
        await tester.pumpWidget(
          GalleryApp(key: ValueKey((size, section)), section: section),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: '$size, $section');
      }
    }
  });
}
