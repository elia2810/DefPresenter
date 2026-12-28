import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

void main() {
  Object? again(Object json) => jsonDecode(jsonEncode(json));
  SlideTheme read(Map<String, dynamic> json) => SlideTheme.parse(json)!;

  group('tema', () {
    test('si salva e si rilegge uguale', () {
      for (final theme in [
        ...SlideTheme.samples,
        SlideTheme.classic.copyWith(
          id: 'x',
          background: SlideBackground.video,
          video: 'slide-12.mp4',
          dim: 45,
          elements: [
            for (final kind in ElementKind.values)
              SlideElement.fresh(kind, kind.name).copyWith(
                image: 'slide-3.png',
                box: kind.isText ? 40 : null,
                opacity: 55,
                locked: true,
                hidden: kind != ElementKind.words,
                shape: ElementShape.cross,
                vertical: kind.isText ? VerticalPlace.bottom : null,
              ),
          ],
        ),
      ]) {
        expect(SlideTheme.parse(again(theme.toJson())), theme);
      }
    });

    test('ciò che non si capisce vale come al solito', () {
      final theme = read({
        'id': 'nuovo',
        'background': 'ologramma',
        'color': 'rosso',
        'dim': -3,
        'elements': [
          7,
          {'id': 'a', 'kind': 'ologramma'},
          {'id': 'b', 'kind': 'title', 'x': 'boh', 'size': 900, 'font': 7},
          {'id': 'b', 'kind': 'author'},
          {'id': 'c', 'kind': 'image', 'image': '../segreto.db'},
          {'id': 'd', 'kind': 'words', 'hidden': true, 'w': 0},
          {'id': 'e', 'kind': 'words'},
        ],
      });
      expect(theme.background, SlideBackground.color);
      expect((theme.color, theme.dim), (SlideTheme.classic.color, 0));
      expect([for (final e in theme.elements) e.id], ['b', 'c', 'd']);
      final [title, image, words] = theme.elements;
      expect((title.x, title.size), (10, SlideElement.mostSize));
      expect(title.font, SlideFont.figtree);
      expect(image.image, isNull);
      expect(words.hidden, isFalse, reason: 'le parole ci sono sempre');
      expect(words.w, SlideElement.leastWidth);
      for (final wrong in [null, 7, 'x', <String, dynamic>{}, <Object>[]]) {
        expect(SlideTheme.parse(wrong), isNull);
      }
      expect(
        read({'id': 'x', 'elements': <Object>[]}).words,
        SlideTheme.classic.words,
      );
    });

    test('uno stile della 0.3 diventa un tema che si vede uguale', () {
      // Com'erano salvati "Classico" e "Stelle".
      final classic = read({
        'id': 'classico',
        'name': 'Classico',
        'background': 'color',
        'color': '#000000',
        'font': 'figtree',
        'ink': '#ffffff',
        'size': 100,
        'left': false,
        'bottom': false,
        'shadow': false,
        'uppercase': false,
      });
      expect(classic, SlideTheme.classic);
      final stars = read({
        'id': 'stelle',
        'background': 'drawing',
        'drawing': 'stars',
        'font': 'condensed',
        'size': 110,
        'left': true,
        'bottom': true,
        'shadow': true,
        'uppercase': true,
      });
      final words = stars.words;
      expect(words.size, closeTo(6.875, 0.001));
      expect(words.align, HorizontalAlign.left);
      expect(words.vertical, VerticalPlace.bottom);
      expect(words.font, SlideFont.condensed);
      expect((words.shadow, words.uppercase), (true, true));
      final reference = stars.elements.last;
      expect(reference.versesOnly, isTrue);
      expect(reference.uppercase, isFalse);
    });

    test('un file è solo un nome, mai un percorso', () {
      expect(mediaName('slide-12.mp4'), 'slide-12.mp4');
      for (final wrong in [
        r'..\segreto.db',
        '../x.mp4',
        'c:x.mp4',
        '/x.mp4',
        'x',
        '',
        7,
      ]) {
        expect(mediaName(wrong), isNull, reason: '$wrong');
      }
    });

    test('grandezza, riquadro e maiuscole cambiano la misura del testo', () {
      double size(SlideElement words, [String text = 'Una riga di esempio']) =>
          SlideLayout.of(
            SlideContent(text: text),
            SlideTheme.classic.withElement(words),
          ).fontSize;
      final words = SlideTheme.classic.words;
      expect(size(words.copyWith(size: 3.75)), closeTo(72, 0.1));
      expect(size(words.copyWith(size: 7.5)), greaterThan(size(words)));
      expect(size(words.copyWith(w: 20)), lessThan(size(words)));
      const long = 'Una riga che occupa tanto spazio qui';
      expect(
        size(words.copyWith(uppercase: true), long),
        lessThan(size(words, long)),
      );
    });

    test('se il tema vuole parole piccole, dividere non serve', () {
      final small = SlideTheme.classic.withElement(
        SlideTheme.classic.words.copyWith(size: 2),
      );
      const content = SlideContent(text: 'Due parole');
      expect(SlideLayout.of(content, small).fontSize, lessThan(64));
      expect(SlideLayout.of(content, small).isSmall, isFalse);
    });

    test(
      'il riferimento solo per la Bibbia lascia intere le parole dei canti',
      () {
        final words = SlideTheme.classic.words;
        Rect box(SlideContent content) =>
            SlideLayout.boxOf(words, content, SlideTheme.classic);
        expect(box(SlideContent.sample).bottom, closeTo(1008, 0.5));
        expect(box(SlideContent.verseSample).bottom, closeTo(920, 0.5));
      },
    );
  });

  test('ora, data e conto alla rovescia', () {
    final now = DateTime(2026, 12, 27, 9, 5, 30);
    expect(SlideClock.time(now), '09:05');
    expect(SlideClock.date(now), 'domenica 27 dicembre');
    expect(SlideClock.left('09:10', now), '04:30');
    expect(SlideClock.left('10:30', now), '1:24:30');
    expect(SlideClock.left('9.05', now), isNull, reason: 'è già passata');
    expect(SlideClock.left('09:00', now), isNull);
    expect(SlideClock.left('mai', now), isNull);
    expect(SlideClock.left('00:10', DateTime(2026, 12, 31, 23, 50)), '20:00');
  });

  test('un QR si scrive in poco spazio e si rilegge', () {
    final dark = [for (var i = 0; i < 29 * 29; i++) i % 3 == 0 || i % 7 == 2];
    final code = QrCode.pack(29, dark);
    expect(code.length, lessThan(220));
    expect(QrCode.unpack(code), dark);
    for (final wrong in ['', '29', '29:', '29:zz', '0:', '-1:ff', '999:ff']) {
      expect(QrCode.unpack(wrong), isEmpty, reason: wrong);
    }
  });

  test('lo schermo d’attesa si rilegge, e senza scelte sono le colline', () {
    const chosen = IdleScreen(
      kind: IdleKind.video,
      tint: Tint.plum,
      moving: false,
      video: 'slide-1.mp4',
    );
    expect(IdleScreen.parse(again(chosen.toJson())).toJson(), chosen.toJson());
    for (final wrong in [
      null,
      7,
      {'kind': 'boh'},
    ]) {
      expect(IdleScreen.parse(wrong).kind, IdleKind.hills);
    }
    expect(const IdleScreen(kind: IdleKind.video).isBlack, isTrue);
    expect(chosen.isBlack, isFalse);
  });

  group('SlideStage', () {
    Widget stage({
      SlideContent content = SlideContent.empty,
      bool black = false,
      SlideTheme theme = SlideTheme.classic,
      IdleScreen idle = const IdleScreen(moving: false),
    }) => themed(SlideStage(content, black: black, theme: theme, idle: idle));
    SlideContent words(String text) =>
        SlideContent(text: text, title: 'Titolo', index: 1, total: 3);
    Backdrop backdrop(WidgetTester tester) =>
        tester.widget<BackdropView>(find.byType(BackdropView)).backdrop;

    testWidgets('attesa, slide e nero', (tester) async {
      await tester.pumpWidget(stage());
      expect(backdrop(tester).kind, BackdropKind.drawing);
      await tester.pumpWidget(stage(content: words('parole')));
      await tester.pumpAndSettle();
      expect(backdrop(tester), Backdrop.black);
      expect(find.text('parole'), findsOneWidget);
      await tester.pumpWidget(stage(content: words('parole'), black: true));
      await tester.pumpAndSettle();
      expect(find.text('parole'), findsNothing);
      expect(backdrop(tester), Backdrop.black);
    });

    testWidgets('cambiando slide si muovono solo le parole', (tester) async {
      // Animato, così si può vedere se riparte.
      const theme = SlideTheme(
        id: 'x',
        name: 'x',
        background: SlideBackground.drawing,
        elements: [
          SlideElement(
            id: 'a',
            kind: ElementKind.words,
            x: 5,
            y: 5,
            w: 90,
            h: 60,
          ),
          SlideElement(
            id: 'b',
            kind: ElementKind.title,
            x: 5,
            y: 80,
            w: 90,
            h: 10,
          ),
          SlideElement(
            id: 'c',
            kind: ElementKind.clock,
            x: 5,
            y: 90,
            w: 90,
            h: 10,
          ),
        ],
      );
      await tester.pumpWidget(stage(content: words('uno'), theme: theme));
      final before = tester.state(find.byType(LivingWallpaper));
      await tester.pump(const Duration(seconds: 1));
      final title = tester.element(find.text('Titolo'));
      await tester.pumpWidget(stage(content: words('due'), theme: theme));
      await tester.pump(const Duration(milliseconds: 60));
      expect(find.text('uno'), findsOneWidget, reason: 'sta sfumando');
      expect(find.text('Titolo'), findsOneWidget, reason: 'non sfuma');
      await tester.pump(const Duration(seconds: 1));
      expect(tester.state(find.byType(LivingWallpaper)), same(before));
      expect(tester.element(find.text('Titolo')), same(title));
      expect(find.text('uno'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('l’orologio va avanti da solo', (tester) async {
      var now = DateTime(2026, 12, 27, 9, 59, 58);
      SlideClock.now = () => now;
      addTearDown(() => SlideClock.now = DateTime.now);
      final theme = SlideTheme.classic.copyWith(
        elements: [
          ...SlideTheme.classic.elements,
          SlideElement.fresh(ElementKind.clock, 'ora'),
          SlideElement.fresh(
            ElementKind.count,
            'conto',
          ).copyWith(text: '10:01'),
        ],
      );
      await tester.pumpWidget(stage(content: words('uno'), theme: theme));
      expect(find.text('09:59'), findsOneWidget);
      expect(find.text('01:02'), findsOneWidget);
      now = DateTime(2026, 12, 27, 10);
      await tester.pump(const Duration(seconds: 2));
      expect(find.text('10:00'), findsOneWidget);
      expect(find.text('01:00'), findsOneWidget);
      now = DateTime(2026, 12, 27, 10, 1);
      await tester.pump(const Duration(seconds: 1));
      expect(find.text('00:00'), findsNothing, reason: 'a zero sparisce');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('senza il file lo sfondo è nero e il testo si vede', (
      tester,
    ) async {
      for (final kind in [SlideBackground.image, SlideBackground.video]) {
        await tester.pumpWidget(
          stage(
            content: words('parole'),
            theme: SlideTheme.classic.copyWith(
              background: kind,
              image: 'slide-0.jpg',
              video: 'slide-0.mp4',
              elements: [
                ...SlideTheme.classic.elements,
                SlideElement.fresh(
                  ElementKind.image,
                  'logo',
                ).copyWith(image: 'slide-1.png'),
                SlideElement.fresh(ElementKind.qr, 'qr'),
              ],
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('parole'), findsOneWidget);
        expect(tester.takeException(), isNull);
      }
    });
  });
}
