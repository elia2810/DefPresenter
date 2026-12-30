import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

double opacityOf(WidgetTester tester, String text) => tester
    .widget<Opacity>(
      find.ancestor(of: find.text(text), matching: find.byType(Opacity)).first,
    )
    .opacity;

void main() {
  const rows = Column(
    children: [
      RiseIn(child: Text('prima')),
      RiseIn(
        index: 4,
        delay: Duration(milliseconds: 200),
        child: Text('quinta'),
      ),
    ],
  );

  testWidgets('le righe entrano una dopo l\'altra', (tester) async {
    await tester.pumpWidget(themed(rows));
    expect(opacityOf(tester, 'prima'), 0);

    await tester.pump(const Duration(milliseconds: 150));
    expect(opacityOf(tester, 'prima'), greaterThan(0));
    expect(opacityOf(tester, 'quinta'), 0);

    await tester.pumpAndSettle();
    expect(opacityOf(tester, 'quinta'), 1);
  });

  testWidgets('di due pagine si usa solo quella attiva', (tester) async {
    Future<void> show(int index) => tester.pumpWidget(
      themed(
        PageSlide(index: index, pages: const [Text('elenco'), Text('canto')]),
      ),
    );
    await show(0);
    await tester.pumpAndSettle();
    expect(find.text('elenco').hitTestable(), findsOneWidget);
    expect(find.text('canto'), findsNothing);

    await show(1);
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('elenco'), findsOneWidget);
    expect(find.text('elenco').hitTestable(), findsNothing);
    await tester.pumpAndSettle();
    expect(find.text('canto').hitTestable(), findsOneWidget);
  });

  testWidgets('la velocità cambia la durata', (tester) async {
    Future<int> frames(MotionSpeed speed) async {
      await tester.pumpWidget(
        themed(
          const RiseIn(child: Text('riga')),
          key: ValueKey(speed),
          appearance: Appearance(speed: speed),
        ),
      );
      return tester.pumpAndSettle(const Duration(milliseconds: 10));
    }

    final slow = await frames(MotionSpeed.slow);
    final normal = await frames(MotionSpeed.normal);
    final fast = await frames(MotionSpeed.fast);
    expect(slow, greaterThan(normal));
    expect(normal, greaterThan(fast));
  });

  testWidgets('un elemento senza entrata è già al suo posto', (tester) async {
    await tester.pumpWidget(
      themed(const RiseIn(animate: false, child: Text('riga'))),
    );
    expect(opacityOf(tester, 'riga'), 1);
  });

  testWidgets('con "riduci animazioni" si vede subito tutto', (tester) async {
    await tester.pumpWidget(themed(rows, reduceMotion: true));
    expect(opacityOf(tester, 'prima'), 1);
    expect(opacityOf(tester, 'quinta'), 1);
    expect(tester.hasRunningAnimations, isFalse);
  });

  testWidgets('la sezione nuova entra da destra, le altre restano vive', (
    tester,
  ) async {
    Widget stack(int index) => themed(
      SectionStack(
        index: index,
        sections: [
          for (final name in ['Canti', 'Bibbia'])
            Align(
              alignment: Alignment.topLeft,
              child: SizedBox(
                width: 200,
                child: AppField(label: name, showLabel: false),
              ),
            ),
        ],
      ),
    );
    await tester.pumpWidget(stack(0));
    await tester.enterText(find.byType(TextField), 'a metà');
    await tester.pumpWidget(stack(1));
    await tester.pump(const Duration(milliseconds: 30));
    final field = find.byType(TextField);
    expect(tester.getTopLeft(field).dx, greaterThan(5));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(field).dx, 0);
    await tester.pumpWidget(stack(0));
    await tester.pumpAndSettle();
    expect(find.text('a metà'), findsOneWidget);
  });

  testWidgets('sul telefono il nome scelto va a sinistra', (tester) async {
    tester.setWindow(const Size(360, 600));
    var chosen = 0;
    Widget strip() => themed(
      Align(
        alignment: Alignment.topLeft,
        child: TitleStrip<int>(
          titles: const {0: 'Canto', 1: 'Comando', 2: 'Specchio'},
          value: chosen,
          slides: true,
          onChanged: (value) => chosen = value,
        ),
      ),
    );
    await tester.pumpWidget(strip());
    expect(tester.getTopLeft(find.text('Canto').first).dx, 0);
    await tester.tapAt(
      tester.getTopLeft(find.text('Comando').first) + const Offset(20, 20),
    );
    await tester.pumpWidget(strip());
    await tester.pumpAndSettle();
    expect(chosen, 1);
    expect(tester.getTopLeft(find.text('Comando').first).dx, closeTo(0, 1));
    // Dopo l'ultimo la fila ricomincia, e si può trascinare.
    await tester.drag(find.byType(TitleStrip<int>), const Offset(-300, 0));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Canto').last);
    await tester.pumpWidget(strip());
    await tester.pumpAndSettle();
    expect(chosen, 0);
    expect(tester.getTopLeft(find.text('Canto').first).dx, closeTo(0, 1));
  });

  testWidgets('un pannello nascosto non riceve tocchi', (tester) async {
    var taps = 0;
    Widget panel(bool visible) => themed(
      Stack(
        children: [
          MovingPanel(
            rect: const Rect.fromLTWH(0, 0, 200, 200),
            visible: visible,
            child: GestureDetector(
              onTap: () => taps++,
              child: const ColoredBox(color: Color(0xFFFFFFFF)),
            ),
          ),
        ],
      ),
    );

    await tester.pumpWidget(panel(true));
    await tester.tapAt(const Offset(100, 100));
    expect(taps, 1);

    await tester.pumpWidget(panel(false));
    await tester.tapAt(const Offset(100, 100));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(100, 100));
    expect(taps, 1);
  });

  group('VerseStage', () {
    const verses = [
      Verse(label: 'Strofa 1', lines: ['uno']),
      Verse(label: 'Strofa 2', lines: ['due']),
    ];
    Widget stage(int index) =>
        themed(VerseStage(verses: verses, index: index, fontSize: 20));
    double size(WidgetTester tester, String text) =>
        tester.widget<Text>(find.text(text)).style!.fontSize!;

    testWidgets('la strofa dopo sale e si ingrandisce', (tester) async {
      await tester.pumpWidget(stage(0));
      final below = tester.getTopLeft(find.text('due')).dy;
      expect(size(tester, 'uno'), 20);
      expect(size(tester, 'due'), closeTo(13.6, 0.01));

      await tester.pumpWidget(stage(1));
      await tester.pumpAndSettle();
      expect(tester.getTopLeft(find.text('due')).dy, lessThan(below));
      expect(size(tester, 'due'), closeTo(20, 0.01));
      expect(find.text('Fine del canto'), findsOneWidget);
    });

    testWidgets('un verso lungo rientra quando va a capo', (tester) async {
      await tester.pumpWidget(
        themed(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 240,
              child: HangingLine(
                'poi una seconda riga un poco più lunga',
                style: TextStyles.strong.copyWith(fontSize: 20),
              ),
            ),
          ),
        ),
      );
      final rows = find.descendant(
        of: find.byType(HangingLine),
        matching: find.byType(Text),
      );
      expect(rows, findsNWidgets(2));
      expect(
        tester.getTopLeft(rows.last).dx - tester.getTopLeft(rows.first).dx,
        closeTo(18, 0.01),
      );
    });
  });
}
