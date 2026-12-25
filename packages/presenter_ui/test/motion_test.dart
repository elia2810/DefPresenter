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
      RiseIn(index: 4, child: Text('quinta')),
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

  group('SectionSlider', () {
    Widget slider(int index) => themed(
      SectionSlider(
        index: index,
        center: 1,
        wallpaper: const ColoredBox(
          key: ValueKey('sfondo'),
          color: Color(0xFF000000),
        ),
        sections: [
          for (final name in ['Bibbia', 'Canti', 'Impostazioni'])
            Center(
              child: TextButton(onPressed: () {}, child: Text(name)),
            ),
        ],
      ),
    );

    testWidgets('lo sfondo si muove meno dell\'interfaccia', (tester) async {
      tester.setWindow(const Size(1000, 600));
      double wallpaper() =>
          tester.getCenter(find.byKey(const ValueKey('sfondo'))).dx;

      await tester.pumpWidget(slider(1));
      expect(wallpaper(), closeTo(500, 0.01));
      expect(tester.getCenter(find.text('Canti')).dx, closeTo(500, 0.01));
      expect(find.text('Bibbia'), findsNothing);

      await tester.pumpWidget(slider(2));
      await tester.pumpAndSettle();
      expect(wallpaper(), closeTo(500 - 65, 0.01));
      expect(
        tester.getCenter(find.text('Impostazioni')).dx,
        closeTo(500, 0.01),
      );
      expect(find.text('Canti'), findsNothing);
    });

    testWidgets('durante lo scorrimento si vedono due sezioni', (tester) async {
      await tester.pumpWidget(slider(1));
      await tester.pumpWidget(slider(0));
      await tester.pump(const Duration(milliseconds: 40));
      expect(find.text('Canti'), findsOneWidget);
      expect(find.text('Bibbia'), findsOneWidget);
      await tester.pumpAndSettle();
    });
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
      expect(size(tester, 'due'), closeTo(16, 0.01));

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
