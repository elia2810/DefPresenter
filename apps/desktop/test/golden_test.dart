@Tags(['golden'])
library;

import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart' show Ground;

import 'fake_engine.dart';
import 'remote_test.dart' show away, phone, tablet;
import 'support.dart';

/// Per aggiornare le immagini, su Windows:
/// `flutter test --update-goldens --tags golden`
void main() {
  Future<void> check(WidgetTester tester, String name) => expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );

  AppSettings light([AppSettings settings = const AppSettings()]) => settings
      .copyWith(appearance: settings.appearance.copyWith(ground: Ground.light));

  Future<void> showSong(WidgetTester tester) async {
    await tester.openSong('Canto di esempio');
    await tester.click(tester.block('Ritornello').first);
  }

  Future<void> openJohn(WidgetTester tester) async {
    await tester.goTo('Bibbia');
    await tester.click(tester.button('Giovanni'));
    await tester.tap(tester.button('Versetto 2').first);
    await tester.pump(const Duration(milliseconds: 80));
    await tester.click(tester.button('Versetto 2').first);
  }

  testWidgets('canti', (tester) async {
    await tester.openApp();
    await check(tester, 'songs_list');
    for (final (name, settings) in [
      ('dark', const AppSettings()),
      ('light', light()),
    ]) {
      await tester.openApp(settings: settings);
      await showSong(tester);
      await check(tester, 'songs_$name');
    }
    await tester.openApp(settings: const AppSettings(blocksInGrid: true));
    await showSong(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyN);
    await tester.pumpAndSettle();
    await check(tester, 'songs_black');
    await tester.click(tester.button('Chiudi il canto'));
    await check(tester, 'songs_live');
  });

  testWidgets('Bibbia', (tester) async {
    await tester.openApp();
    await tester.goTo('Bibbia');
    await check(tester, 'bible_table');
    await tester.openApp(settings: light());
    await openJohn(tester);
    await check(tester, 'bible_table_light');
    await tester.openApp(size: const Size(900, 560));
    await tester.goTo('Bibbia');
    await tester.click(tester.button('Salmi'));
    await check(tester, 'bible_table_arrows');
    await tester.openApp(settings: const AppSettings(bibleAsList: true));
    await tester.goTo('Bibbia');
    await tester.click(find.text('Genesi'));
    await check(tester, 'bible_list');
  });

  testWidgets('impostazioni', (tester) async {
    await tester.openApp();
    await tester.goTo('Impostazioni');
    await check(tester, 'settings_appearance');
    await tester.click(find.text('Canti e Bibbia'));
    await check(tester, 'settings_reading');
  });

  testWidgets('temi e modalità', (tester) async {
    const size = Size(1440, 864);
    await tester.openApp(size: size, still: true);
    await tester.goTo('Impostazioni');
    await tester.click(find.text('Temi'));
    await check(tester, 'settings_themes');
    await tester.click(find.text('Chiaro').last);
    await check(tester, 'settings_themes_light');
    await tester.click(tester.named('Aspetto'));
    await tester.click(find.text('Passa a Completa').first);
    await check(tester, 'mode_dialog');
  });

  testWidgets('proiettore', (tester) async {
    const settings = AppSettings(
      projectorScreen: 'sala',
      projectorName: 'EPSON PJ',
    );
    final engine = await tester.openApp(settings: settings);
    await tester.goTo('Impostazioni');
    await tester.click(tester.named('Schermo'));
    await check(tester, 'settings_projector');
    await tester.goTo('Canti');
    await showSong(tester);
    engine.setProjector(
      ProjectorStatus.disconnected,
      screens: FakeEngine.twoScreens.sublist(0, 1),
    );
    await tester.pumpAndSettle();
    await check(tester, 'projector_unplugged');
    await tester.click(find.text('Scegli lo schermo'));
    await check(tester, 'settings_projector_unplugged');
  });

  testWidgets('telefoni', (tester) async {
    final engine = await tester.openApp(
      settings: const AppSettings(remoteOn: true),
    );
    await tester.goTo('Impostazioni');
    await tester.click(find.text('Telefoni'));
    engine.setRemoteState(
      fakeRemote(enabled: true, devices: [phone, tablet, away]),
    );
    await tester.pumpAndSettle();
    await check(tester, 'settings_remote');
    engine.setRemoteState(
      fakeRemote(enabled: true, blocked: BlockedReason.publicNetwork),
    );
    await tester.pumpAndSettle();
    await check(tester, 'settings_remote_blocked');
    tester.view.physicalSize = const Size(640, 600);
    engine.setRemoteState(fakeRemote(enabled: true, devices: [phone]));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Telefono regia'));
    await tester.pumpAndSettle();
    await check(tester, 'small_remote');
  });

  testWidgets('finestra piccola', (tester) async {
    const size = Size(640, 600);
    await tester.openApp(size: size);
    await showSong(tester);
    await check(tester, 'small_song');
    await tester.openApp(size: size);
    await openJohn(tester);
    await check(tester, 'small_bible');
    await tester.goTo('Canti');
    await tester.goTo('Impostazioni');
    await check(tester, 'small_settings');
  });
}
