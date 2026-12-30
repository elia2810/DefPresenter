import 'package:defpresenter_remote/src/app.dart';
import 'package:defpresenter_remote/src/link/qr_box.dart';
import 'package:defpresenter_remote/src/platform/finder.dart';
import 'package:defpresenter_remote/src/platform/phone.dart';
import 'package:defpresenter_remote/src/state/link.dart';
import 'package:defpresenter_remote/src/state/media.dart';
import 'package:defpresenter_remote/src/state/navigation.dart';
import 'package:defpresenter_remote/src/state/store.dart';
import 'package:defpresenter_remote/src/state/update.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';
import 'package:presenter_update/presenter_update.dart';

import 'fake_pc.dart';

const phoneSize = Size(390, 844);
const wideTablet = Size(1194, 834);
const tallTablet = Size(834, 1194);

/// Ciò che ricorda un telefono già usato con il PC di prova.
Map<String, String> known({String mode = 'sing', bool token = false}) => {
  'pc':
      '{"host":"192.168.1.20","port":47470,"name":"PC sala",'
      '"server_id":"sala"}',
  'mode': mode,
  if (token) 'token_sala': FakePc.token,
};

class App {
  App(this.pc, this.phone, this.finder, this.store);

  final FakePc pc;
  final FakePhone phone;
  final FakeFinder finder;
  final Store store;

  /// Il testo che la fotocamera finta manda all'app.
  late ValueChanged<String> camera;
}

extension RemoteTester on WidgetTester {
  Future<App> openApp({
    FakePc? pc,
    FakePhone? phone,
    Map<String, String> memory = const {},
    Size size = phoneSize,
    Updates? updates,
    Fetch? fetch,
  }) async {
    final app = App(
      pc ?? FakePc(),
      phone ?? FakePhone(),
      FakeFinder(),
      Store(memory),
    );
    view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
    await pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides: [
          storeProvider.overrideWithValue(app.store),
          phoneProvider.overrideWithValue(app.phone),
          finderProvider.overrideWithValue(app.finder),
          updatesProvider.overrideWithValue(updates),
          // Gli sfondi arrivano subito, senza rete.
          fetchProvider.overrideWithValue(fetch ?? (_, _) async {}),
          clientFactoryProvider.overrideWithValue(app.pc.connect),
          cameraProvider.overrideWithValue((onText) {
            app.camera = onText;
            return const SizedBox.expand();
          }),
        ],
        child: const RemoteApp(),
      ),
    );
    await settle();
    return app;
  }

  /// Il QR e il puntino della ricerca si muovono sempre: non si può aspettare
  /// che tutto sia fermo.
  Future<void> settle() async {
    for (var i = 0; i < 24; i++) {
      await pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> click(Finder finder) async {
    await tap(finder.hitTestable());
    await settle();
  }

  /// Tocca un nome in alto. Sul telefono la fila si ripete: vale quello in vista.
  Future<void> goTo(Section section) async {
    final name = find
        .descendant(
          of: find.byType(TitleStrip<Section>),
          matching: find.text(section.label),
        )
        .hitTestable();
    // Sul telefono i nomi che non ci stanno si trascinano in vista.
    for (var i = 0; i < 6 && name.evaluate().isEmpty; i++) {
      await drag(find.byType(TitleStrip<Section>), const Offset(-160, 0));
      await settle();
    }
    await click(name.first);
  }

  /// Il tasto Indietro di Android. Falso se l'app si chiude.
  Future<bool> back() async {
    final handled = await binding.handlePopRoute();
    await settle();
    return handled;
  }

  Future<void> key(LogicalKeyboardKey key) async {
    await sendKeyEvent(key, platform: 'android');
    await settle();
  }

  Finder button(String label) => find.bySemanticsLabel(label);
}
