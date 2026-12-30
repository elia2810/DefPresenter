import 'dart:io';

import 'package:defpresenter_remote/src/state/media.dart';
import 'package:defpresenter_remote/src/state/navigation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_pc.dart';
import 'support.dart';

const style = {
  'id': 'filmato',
  'name': 'Filmato',
  'background': 'image',
  'image': 'slide-1.jpg',
  'font': 'serif',
};

void main() {
  /// Un tablet lasciato a tutto schermo.
  final full = {...known(mode: 'mirror'), 'mirror': 'full'};

  SlideStage stage(WidgetTester tester) =>
      tester.widget(find.byType(SlideStage));

  LiveState styled(FakePc pc, {int index = 0}) => LiveState(
    rev: pc.state.rev + 1,
    black: false,
    live: LiveItem(
      songId: 1,
      title: 'Canto',
      subtitle: '',
      slides: pc.songs.first.slides,
      index: index,
    ),
    style: style,
    idle: const {'kind': 'stars', 'moving': false},
    media: const ['slide-1.jpg'],
  );

  testWidgets('si sceglie senza codice e mostra lo stesso schermo', (
    tester,
  ) async {
    final app = await tester.openApp(memory: {...known()}..remove('mode'));
    await tester.click(find.text('Specchio'));
    expect(stage(tester).content.text, isEmpty);
    expect(app.phone.screenOn, isTrue);

    app.pc.setState(styled(app.pc, index: 1));
    await tester.settle();
    expect(stage(tester).content.text, contains('poi una seconda riga'));
    expect(stage(tester).theme.words.font, SlideFont.serif);
    expect(app.pc.commands, isEmpty);

    app.pc.showSong(1, 1, black: true);
    await tester.settle();
    expect(find.byType(SlideElements), findsNothing);
    expect(app.store.read('mode'), 'mirror', reason: 'si ricorda');
  });

  testWidgets('un tocco mostra come uscire, poi sparisce', (tester) async {
    await tester.openApp(memory: full);
    expect(find.text('Esci'), findsNothing);
    await tester.click(find.byType(SlideStage));
    expect(find.text('Specchio di PC sala'), findsOneWidget);
    await tester.pump(const Duration(seconds: 6));
    await tester.pump();
    expect(find.text('Specchio di PC sala'), findsNothing);

    await tester.click(find.byType(SlideStage));
    await tester.click(find.text('Esci'));
    expect(find.text('Gira il telefono').hitTestable(), findsOneWidget);
    await tester.click(find.text('A tutto schermo'));
    expect(find.text('Gira il telefono'), findsNothing);
    // Con Indietro si esce allo stesso modo.
    expect(await tester.back(), isTrue);
    expect(find.text('Gira il telefono').hitTestable(), findsOneWidget);
    expect(await tester.back(), isFalse);
  });

  testWidgets('girando il telefono prende tutto lo schermo', (tester) async {
    final app = await tester.openApp(memory: known(mode: 'mirror'));
    app.pc.showSong(1, 0);
    await tester.settle();
    expect(find.text('Gira il telefono').hitTestable(), findsOneWidget);
    tester.view.physicalSize = const Size(844, 390);
    await tester.settle();
    expect(find.text('Gira il telefono'), findsNothing);
    expect(tester.getSize(find.byType(SlideStage)).height, 390);
    // Da qui, senza una pagina a cui tornare, si sceglie di nuovo.
    expect(await tester.back(), isTrue);
    expect(find.text('Cosa devi fare?').hitTestable(), findsOneWidget);
  });

  testWidgets('se il PC non risponde restano le parole', (tester) async {
    final app = await tester.openApp(memory: full);
    app.pc.showSong(1, 0);
    await tester.settle();
    app.pc.turnOff();
    await tester.settle();
    expect(stage(tester).content.text, isNotEmpty);
    expect(find.text('Connessione persa, riprovo'), findsOneWidget);
    app.pc.turnOn();
    await tester.settle();
    expect(find.text('Connessione persa, riprovo'), findsNothing);
  });

  testWidgets('sta su telefono, tablet e in verticale', (tester) async {
    for (final size in const [
      phoneSize,
      Size(844, 390),
      wideTablet,
      tallTablet,
    ]) {
      final app = await tester.openApp(memory: full, size: size);
      app.pc.showSong(1, 0);
      await tester.settle();
      final shown = tester.getSize(find.byType(SlideStage));
      expect(shown.aspectRatio, closeTo(16 / 9, 0.01), reason: '$size');
      expect(
        shown.width == size.width || shown.height == size.height,
        isTrue,
        reason: 'più grande possibile in $size',
      );
      expect(tester.takeException(), isNull);
    }
  });

  group('sfondi dal PC', () {
    testWidgets('si scaricano una volta, e solo nello specchio', (
      tester,
    ) async {
      final asked = <Uri>[];
      var fails = true;
      Future<void> fetch(Uri from, File to) async {
        asked.add(from);
        if (fails) throw const HttpException('404');
      }

      final app = await tester.openApp(memory: known(), fetch: fetch);
      app.pc.setState(styled(app.pc));
      await tester.settle();
      expect(asked, isEmpty, reason: 'in Canto non servono');

      final container = ProviderScope.containerOf(
        tester.element(find.byType(WidgetsApp)),
      );
      container.read(modeProvider.notifier).mirror();
      await tester.settle();
      expect(
        asked.first,
        Uri.parse('http://192.168.1.20:47470/media/slide-1.jpg'),
      );
      expect(container.read(mediaProvider).ready, isEmpty);

      // Non è arrivato: si riprova da soli.
      fails = false;
      await tester.pump(const Duration(seconds: 5));
      await tester.settle();
      expect(container.read(mediaProvider).ready, {'slide-1.jpg'});
      final count = asked.length;

      // Cambiando slide non si riscarica nulla.
      app.pc.setState(styled(app.pc, index: 1));
      await tester.settle();
      expect(asked.length, count);
    });
  });

  test('il file vero arriva intero, e uno a metà non si vede', () async {
    final folder = Directory.systemTemp.createTempSync('sfondi');
    addTearDown(() => folder.deleteSync(recursive: true));
    final content = List.generate(200000, (i) => i % 251);
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    addTearDown(() => server.close(force: true));
    server.listen((request) async {
      final response = request.response;
      if (request.uri.path != '/media/slide-1.mp4') {
        response.statusCode = 404;
      } else {
        response
          ..contentLength = content.length
          ..add(content);
      }
      await response.close();
    });
    await HttpOverrides.runWithHttpOverrides(() async {
      final container = ProviderContainer();
      addTearDown(container.dispose);
      final fetch = container.read(fetchProvider);
      Uri at(String name) =>
          Uri.parse('http://127.0.0.1:${server.port}/media/$name');
      final good = File('${folder.path}/sfondi/slide-1.mp4');
      await fetch(at('slide-1.mp4'), good);
      expect(good.readAsBytesSync(), content);
      final missing = File('${folder.path}/sfondi/slide-2.mp4');
      await expectLater(fetch(at('slide-2.mp4'), missing), throwsException);
      expect(missing.existsSync(), isFalse);
    }, _RealNetwork());
  });
}

/// Nei test Flutter blocca la rete: qui serve, ma solo verso questo computer.
class _RealNetwork extends HttpOverrides {}
