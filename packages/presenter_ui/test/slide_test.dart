import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

SlideLayout _of(String text) => SlideLayout.of(SlideContent(text: text));

void main() {
  const verse =
      'Qui comparirà il testo di un versetto molto lungo, che va a capo da '
      'solo quando serve, perché chi lo ha scritto non ha messo nessun a capo '
      'e la riga da sola sarebbe troppo piccola per essere letta in sala.';

  group('SlideLayout', () {
    test('un testo corto usa la misura massima', () {
      final layout = _of('Due parole');
      expect(layout.fontSize, 120);
      expect(layout.isSmall, isFalse);
    });

    test('più righe, testo più piccolo', () {
      String lines(int n) => List.filled(n, 'Una riga di esempio').join('\n');
      final sizes = [4, 8, 12, 20].map((n) => _of(lines(n)).fontSize);
      expect(
        sizes.toList(),
        orderedEquals(sizes.toList()..sort((a, b) => b.compareTo(a))),
      );
      expect(_of(lines(4)).isSmall, isFalse);
      expect(_of(lines(20)).isSmall, isTrue);
    });

    test('un versetto lungo va a capo invece di rimpicciolire', () {
      expect(_of(verse).isSmall, isFalse);
    });

    test('il riferimento toglie spazio al testo', () {
      final text = List.filled(9, 'Una riga di esempio').join('\n');
      expect(
        SlideLayout.of(SlideContent(text: text, reference: 'Giovanni 3:16'))
            .fontSize,
        lessThan(_of(text).fontSize),
      );
    });
  });

  group('SlideView', () {
    List<double> lineWidths(WidgetTester tester, String text) => tester
        .renderObject<RenderParagraph>(
          find.descendant(of: find.text(text), matching: find.byType(RichText)),
        )
        .getBoxesForSelection(
          TextSelection(baseOffset: 0, extentOffset: text.length),
        )
        .map((b) => b.toRect().width)
        .toList();

    testWidgets('stessi a capo a ogni misura e scala di testo', (tester) async {
      Future<List<double>> render(double width, double scale) async {
        await tester.pumpWidget(
          themed(
            Center(
              child: MediaQuery(
                data: MediaQueryData(textScaler: TextScaler.linear(scale)),
                child: SizedBox(
                  width: width,
                  height: width * 9 / 16,
                  child: const SlideView(
                    SlideContent(text: verse, reference: 'Prova 1:1'),
                  ),
                ),
              ),
            ),
          ),
        );
        return lineWidths(tester, verse);
      }

      final projector = await render(800, 1);
      expect(projector.length, greaterThan(1));
      expect(await render(106, 1), projector);
      expect(await render(400, 2), projector);
    });

    testWidgets('lo schermo nero non mostra testo', (tester) async {
      await tester.pumpWidget(
        themed(const SlideView(SlideContent(text: 'Testo'), black: true)),
      );
      expect(find.text('Testo'), findsNothing);
    });
  });
}
