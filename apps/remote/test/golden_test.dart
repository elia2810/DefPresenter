@Tags(['golden'])
library;

import 'package:defpresenter_remote/src/state/navigation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart' show MaterialApp, TextField;
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_pc.dart';
import 'support.dart';

/// Le schermate da confrontare con `docs/mockup`. Per aggiornarle, su Windows:
/// `flutter test --update-goldens --tags golden`
void main() {
  Future<void> check(WidgetTester tester, String name) => expectLater(
    find.byType(MaterialApp),
    matchesGoldenFile('goldens/$name.png'),
  );

  Map<String, String> driving([String theme = 'gray']) => {
    ...known(mode: 'drive', token: true),
    'theme': theme,
  };

  testWidgets('collegamento', (tester) async {
    await tester.openApp();
    await check(tester, 'phone_link');
    await tester.click(find.text('Scrivi l’indirizzo a mano'));
    await check(tester, 'phone_address');
    await tester.openApp();
    await tester.click(find.text('PC sala'));
    await check(tester, 'phone_mode');
    await tester.openApp(memory: known());
    await tester.goTo(Section.drive);
    await tester.enterText(find.byType(TextField).hitTestable(), '482931');
    await tester.settle();
    await tester.click(find.text('Sblocca il comando'));
    await check(tester, 'phone_code');
  });

  testWidgets('Specchio', (tester) async {
    for (final (name, size) in [('phone', phoneSize), ('wide', wideTablet)]) {
      final app = await tester.openApp(
        memory: {
          ...known(mode: 'mirror'),
          'mirror': 'full',
        },
        size: size,
      );
      app.pc.setState(
        LiveState(
          rev: 1,
          black: false,
          live: LiveItem(
            songId: 1,
            title: 'Canto',
            subtitle: '',
            slides: app.pc.songs.first.slides,
            index: 0,
          ),
          style: SlideTheme.samples[2].toJson(),
        ),
      );
      await tester.settle();
      await tester.click(find.byType(SlideStage));
      await check(tester, '${name}_mirror');
      if (size == phoneSize) {
        await tester.back();
        await check(tester, 'phone_mirror_page');
      }
    }
    await tester.openApp(size: wideTablet);
    await tester.click(find.text('PC sala'));
    await check(tester, 'wide_mode');
  });

  testWidgets('Canto', (tester) async {
    for (final (name, size, memory) in [
      ('phone_sing', phoneSize, known()),
      ('phone_sing_light', phoneSize, {...known(), 'theme': 'light'}),
      ('wide_sing', wideTablet, known()),
      ('tall_sing', tallTablet, known()),
    ]) {
      final app = await tester.openApp(memory: memory, size: size);
      if (name == 'phone_sing') await check(tester, 'phone_waiting');
      app.pc.showSong(1, 0);
      await tester.settle();
      await check(tester, name);
      if (name == 'phone_sing') {
        app.pc.turnOff();
        await tester.settle();
        await check(tester, 'phone_lost');
      }
    }
  });

  testWidgets('Comando', (tester) async {
    for (final (name, size, theme) in [
      ('phone', phoneSize, 'gray'),
      ('phone_light', phoneSize, 'light'),
      ('wide', wideTablet, 'gray'),
      ('tall', tallTablet, 'black'),
    ]) {
      final app = await tester.openApp(
        pc: FakePc()..allows = true,
        memory: driving(theme),
        size: size,
      );
      app.pc.showSong(1, 1);
      await tester.settle();
      if (size == phoneSize) await check(tester, '${name}_songs');
      await tester.click(find.text('Canto di esempio').first);
      await check(tester, '${name}_drive');
      if (size == phoneSize) await tester.back();
      await tester.click(find.text('Bibbia'));
      await check(tester, '${name}_bible');
      await tester.enterText(find.byType(TextField).hitTestable(), 'gio');
      await tester.settle();
      await tester.click(tester.button('Giovanni'));
      await tester.click(find.widgetWithText(TextBlock, 'Versetto 1'));
      await check(tester, '${name}_chapter');
    }
  });

  testWidgets('libreria vuota e impostazioni', (tester) async {
    await tester.openApp(
      pc: FakePc(empty: true)..allows = true,
      memory: driving(),
    );
    await check(tester, 'phone_empty');
    await tester.goTo(Section.options);
    await check(tester, 'phone_settings');
    await tester.openApp(memory: known(), size: wideTablet);
    await tester.goTo(Section.options);
    await check(tester, 'wide_settings');
  });
}
