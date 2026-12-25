import 'dart:convert';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

void main() {
  Object? again(Object json) => jsonDecode(jsonEncode(json));

  group('stile', () {
    test('si salva e si rilegge uguale', () {
      for (final style in [
        ...SlideStyle.samples,
        SlideStyle.classic.copyWith(
          id: 'x',
          background: SlideBackground.video,
          video: 'slide-12.mp4',
          image: 'slide-3.jpg',
          dim: 45,
        ),
      ]) {
        expect(SlideStyle.parse(again(style.toJson())), style);
      }
    });

    test('ciò che non si capisce vale come nel classico', () {
      final style = SlideStyle.parse({
        'id': 'nuovo',
        'background': 'ologramma',
        'color': 'rosso',
        'size': 9000,
        'dim': -3,
        'font': 7,
      })!;
      expect(style.background, SlideBackground.color);
      expect(style.color, SlideStyle.classic.color);
      expect((style.size, style.dim), (SlideStyle.mostSize, 0));
      expect(style.font, SlideFont.figtree);
      for (final wrong in [null, 7, 'x', <String, dynamic>{}, <Object>[]]) {
        expect(SlideStyle.parse(wrong), isNull);
      }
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

    test('grandezza, carattere e maiuscole cambiano la misura del testo', () {
      double size(SlideStyle style) =>
          SlideLayout.of('Una riga di esempio', style: style).fontSize;
      final usual = size(SlideStyle.classic);
      expect(size(SlideStyle.classic.copyWith(size: 60)), closeTo(72, 0.1));
      expect(size(SlideStyle.classic.copyWith(size: 120)), greaterThan(usual));
      const long = 'Una riga che occupa tanto spazio qui';
      expect(
        SlideLayout.of(
          long,
          style: SlideStyle.classic.copyWith(uppercase: true),
        ).fontSize,
        lessThan(SlideLayout.of(long).fontSize),
      );
    });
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
      String text = '',
      bool black = false,
      SlideStyle style = SlideStyle.classic,
      IdleScreen idle = const IdleScreen(moving: false),
    }) =>
        themed(SlideStage(text: text, black: black, style: style, idle: idle));
    Backdrop backdrop(WidgetTester tester) =>
        tester.widget<BackdropView>(find.byType(BackdropView)).backdrop;

    testWidgets('attesa, slide e nero', (tester) async {
      await tester.pumpWidget(stage());
      expect(backdrop(tester).kind, BackdropKind.drawing);
      await tester.pumpWidget(stage(text: 'parole'));
      await tester.pumpAndSettle();
      expect(backdrop(tester), Backdrop.black);
      expect(find.text('parole'), findsOneWidget);
      await tester.pumpWidget(stage(text: 'parole', black: true));
      await tester.pumpAndSettle();
      expect(find.text('parole'), findsNothing);
      expect(backdrop(tester), Backdrop.black);
    });

    testWidgets('cambiando slide lo sfondo non riparte', (tester) async {
      final style = SlideStyle.samples[1];
      await tester.pumpWidget(stage(text: 'uno', style: style));
      final before = tester.state(find.byType(LivingWallpaper));
      await tester.pump(const Duration(seconds: 1));
      await tester.pumpWidget(stage(text: 'due', style: style));
      await tester.pump(const Duration(seconds: 1));
      expect(tester.state(find.byType(LivingWallpaper)), same(before));
      expect(find.text('uno'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('senza il file lo sfondo è nero e il testo si vede', (
      tester,
    ) async {
      for (final kind in [SlideBackground.image, SlideBackground.video]) {
        await tester.pumpWidget(
          stage(
            text: 'parole',
            style: SlideStyle.classic.copyWith(
              background: kind,
              image: 'slide-0.jpg',
              video: 'slide-0.mp4',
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
