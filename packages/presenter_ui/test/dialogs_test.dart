import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

void main() {
  testWidgets('un’azione delicata chiede conferma nello stesso riquadro', (
    tester,
  ) async {
    final done = <String>[];
    await tester.pumpWidget(
      themed(
        Align(
          alignment: Alignment.bottomRight,
          child: ActionMenu(
            anchor: (context, open) => AppButton(label: 'Apri', onTap: open),
            actions: [
              MenuAction(
                label: 'Duplica',
                onSelected: () => done.add('duplica'),
              ),
              MenuAction(
                label: 'Elimina…',
                confirmation: const Confirmation(
                  title: 'Eliminare?',
                  action: 'Elimina',
                ),
                onSelected: () => done.add('elimina'),
              ),
            ],
          ),
        ),
      ),
    );
    Future<void> tap(String text) async {
      await tester.tap(find.text(text));
      await tester.pumpAndSettle();
    }

    await tap('Apri');
    // In fondo alla finestra si apre verso l'alto, tutto visibile.
    final menu = tester.getRect(find.text('Elimina…'));
    expect(menu.bottom, lessThan(tester.getRect(find.text('Apri')).top));
    await tap('Duplica');
    expect(done, ['duplica']);
    expect(find.text('Duplica'), findsNothing);

    await tap('Apri');
    await tap('Elimina…');
    await tap('Annulla');
    expect(done, ['duplica']);
    await tap('Apri');
    await tap('Elimina…');
    await tap('Elimina');
    expect(done, ['duplica', 'elimina']);
    expect(find.text('Eliminare?'), findsNothing);
  });

  testWidgets('una finestra tiene per sé clic e tastiera', (tester) async {
    var (behind, dismissed, pressed) = (0, 0, 0);
    await tester.pumpWidget(
      themed(
        Stack(
          children: [
            Align(
              alignment: Alignment.topLeft,
              child: AppButton(label: 'Dietro', onTap: () => behind++),
            ),
            ModalLayer(
              label: 'Prova',
              onDismiss: () => dismissed++,
              child: AppButton(label: 'Dentro', onTap: () => pressed++),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tapAt(tester.getCenter(find.text('Dietro')));
    expect(behind, 0);
    for (var i = 0; i < 3; i++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    }
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect((behind, pressed), (0, 1));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(dismissed, 1);
  });

  testWidgets('un avviso si legge separato dal suo pulsante', (tester) async {
    await tester.pumpWidget(
      themed(
        Center(
          child: Toast(title: 'Fatto', detail: 'Tutto bene', onClose: () {}),
        ),
      ),
    );
    expect(
      tester.getSemantics(find.text('Fatto')),
      isSemantics(label: 'Fatto\nTutto bene', isLiveRegion: true),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Chiudi l’avviso')),
      isSemantics(isButton: true),
    );
  });

  testWidgets('un campo si trova con il suo nome', (tester) async {
    final text = TextEditingController();
    addTearDown(text.dispose);
    await tester.pumpWidget(
      themed(
        Panel(
          child: SizedBox(
            height: 200,
            child: AppField(label: 'Testo', controller: text, expands: true),
          ),
        ),
      ),
    );
    await tester.enterText(find.bySemanticsLabel('Testo'), 'uno\ndue');
    expect(text.text, 'uno\ndue');
  });

  testWidgets('senza spazio i pulsanti di una riga vanno a capo', (
    tester,
  ) async {
    for (final (width, below) in [(600.0, false), (300.0, true)]) {
      await tester.pumpWidget(
        themed(
          Center(
            child: SizedBox(
              width: width,
              child: InfoRow(
                title: 'Titolo',
                stackBelow: 400,
                trailing: [
                  NumberButton(label: 'Fai', raised: true, onTap: () {}),
                ],
              ),
            ),
          ),
        ),
      );
      final title = tester.getRect(find.text('Titolo'));
      final button = tester.getRect(find.byType(NumberButton));
      expect(button.top >= title.bottom, below);
    }
  });
}
