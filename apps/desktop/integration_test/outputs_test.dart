import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:defpresenter_desktop/main.dart' as app;
import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/output.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:defpresenter_desktop/src/state/web_output.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// La pagina web con il motore vero, sulla libreria di prova. Non apre finestre
/// sugli altri schermi.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('la pagina web riceve le slide già disegnate', (tester) async {
    await app.main([]);
    await tester.pump(const Duration(seconds: 1));
    final container = ProviderScope.containerOf(
      tester.element(find.byType(Scaffold)),
    );
    final engine = container.read(engineProvider);
    final key = Output.newKey();
    container
        .read(settingsProvider.notifier)
        .change(
          (s) => s.copyWith(
            projectorOn: false,
            slideThemes: [
              for (final theme in s.slideThemes)
                theme.id == 'fascia'
                    ? theme.copyWith(background: SlideBackground.none)
                    : theme,
            ],
            moreOutputs: [
              Output(
                id: 'prova',
                name: 'Diretta',
                kind: OutputKind.web,
                key: key,
                songs: 'fascia',
                bible: 'fascia',
                rest: OutputRest.transparent,
              ),
            ],
          ),
        );
    await tester.pump(const Duration(seconds: 1));
    container.listen(webProvider, (_, _) {});
    await container.read(webProvider.future);
    final address = container.read(webAddressProvider(key))!;

    final client = HttpClient();
    addTearDown(client.close);
    final page = await (await client.getUrl(Uri.parse(address))).close();
    expect(page.statusCode, 200);
    await page.drain<void>();

    final song = (await engine.searchSongs('')).first;
    await engine.showSong(song.id, 0);
    await tester.pump(const Duration(seconds: 1));
    final socket = await WebSocket.connect(
      '${address.replaceFirst('http', 'ws')}/ws',
    );
    final frames = socket.where((m) => m is List<int>).cast<List<int>>();
    final first = await frames.first.timeout(const Duration(seconds: 10));
    final codec = await ui.instantiateImageCodec(Uint8List.fromList(first));
    final image = (await codec.getNextFrame()).image;
    expect((image.width, image.height), (1920, 1080));
    final pixels = (await image.toByteData())!;
    expect(pixels.getUint8(3), 0, reason: 'in alto è trasparente');
    expect(pixels.getUint8((960 * 1920 + 1700) * 4 + 3), greaterThan(100));
    await engine.clear();
    container
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(moreOutputs: const []));
    await tester.pump(const Duration(milliseconds: 500));
  });
}
