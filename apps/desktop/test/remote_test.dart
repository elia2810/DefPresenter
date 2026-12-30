import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/remote.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_engine.dart';
import 'support.dart';

const phone = DeviceItem(
  id: 'a',
  name: 'Telefono regia',
  tablet: false,
  canCommand: true,
  connected: true,
  mirroring: false,
);
const tablet = DeviceItem(
  id: 'b',
  name: 'Tablet palco',
  tablet: true,
  canCommand: false,
  connected: true,
  mirroring: false,
);
const away = DeviceItem(
  id: 'c',
  name: 'Telefono di riserva',
  tablet: false,
  canCommand: true,
  connected: false,
  mirroring: false,
);

const allowed = AppSettings(remoteOn: true);

void main() {
  Future<void> openPage(WidgetTester tester) async {
    await tester.click(tester.button('Apri le impostazioni'));
    await tester.click(find.widgetWithText(NavItem, 'Telefoni'));
  }

  testWidgets('all’inizio è spento, poi mostra QR e codice', (tester) async {
    final engine = await tester.openApp();
    expect(engine.remoteCommands, ['set false null']);
    await openPage(tester);
    expect(find.byType(QrView), findsNothing);
    expect(find.text('Dispositivi collegati'), findsNothing);

    await tester.click(tester.button('Consenti il collegamento a questo PC'));
    expect(engine.remoteCommands.last, 'set true null');
    expect(engine.saved['remote_on'], 'yes');
    expect(find.byType(QrView), findsOneWidget);
    expect(find.text('482 913'), findsOneWidget);
    expect(find.text('Nessun dispositivo collegato.'), findsOneWidget);
    await tester.click(find.text('Nuovo codice'));
    expect(engine.remoteCommands.last, 'code');

    // L'altra rete.
    await tester.click(find.text('Wi-Fi, 192.168.1.20'));
    await tester.click(find.text('10.0.0.5'));
    expect(engine.remoteCommands.last, 'set true cavo');
    expect(engine.saved['remote_network'], 'cavo');
  });

  testWidgets('dispositivi: permesso, scollega e titolo della finestra', (
    tester,
  ) async {
    final engine = await tester.openApp(settings: allowed);
    await openPage(tester);
    expect(engine.windowTitle, 'DefPresenter');
    engine.setRemoteState(fakeRemote(enabled: true, devices: [phone]));
    await tester.pumpAndSettle();
    expect(engine.windowTitle, 'DefPresenter, 1 dispositivo collegato');
    engine.setRemoteState(
      fakeRemote(enabled: true, devices: [phone, tablet, away]),
    );
    await tester.pumpAndSettle();
    expect(engine.windowTitle, 'DefPresenter, 2 dispositivi collegati');

    await tester.click(tester.button('Telefono regia: può comandare, cambia'));
    await tester.click(tester.button('Tablet palco: solo lettura, cambia'));
    await tester.click(tester.button('Scollega Tablet palco'));
    await tester.ensureVisible(tester.button('Dimentica Telefono di riserva'));
    await tester.pumpAndSettle();
    await tester.click(tester.button('Dimentica Telefono di riserva'));
    expect(engine.remoteCommands.skip(1), [
      'permission a false',
      'permission b true',
      'remove b',
      'remove c',
    ]);

    engine.failure = 'Non trovato';
    await tester.click(tester.button('Tablet palco: solo lettura, cambia'));
    expect(find.text('Il permesso non è cambiato'), findsOneWidget);
  });

  testWidgets('se Windows blocca i telefoni spiega cosa fare', (tester) async {
    final opened = <SystemPage>[];
    final engine = await tester.openApp(
      settings: allowed,
      openSystemPage: (page) async => opened.add(page),
    );
    await openPage(tester);
    for (final (reason, button, page) in [
      (
        BlockedReason.publicNetwork,
        'Apri le impostazioni di rete',
        SystemPage.wifi,
      ),
      (BlockedReason.firewall, 'Apri le app consentite', SystemPage.firewall),
    ]) {
      engine.setRemoteState(fakeRemote(enabled: true, blocked: reason));
      await tester.pumpAndSettle();
      expect(find.byType(Notice), findsOneWidget);
      // Il QR resta: magari è solo un telefono già collegato.
      expect(find.byType(QrView), findsOneWidget);
      await tester.click(find.text(button));
      expect(opened.last, page);
    }
    await tester.click(find.text('Riprova'));
    expect(engine.remoteCommands.last, 'check');
    engine.setRemoteState(fakeRemote(enabled: true));
    await tester.pumpAndSettle();
    expect(find.byType(Notice), findsNothing);
  });

  testWidgets('senza rete o senza porte lo dice', (tester) async {
    final engine = await tester.openApp(settings: allowed);
    await openPage(tester);
    engine.setRemoteState(fakeRemote(enabled: true, online: false));
    await tester.pumpAndSettle();
    expect(find.text('Questo PC non è in rete'), findsOneWidget);
    engine.setRemoteState(
      fakeRemote(enabled: true, problem: 'Nessuna porta libera'),
    );
    await tester.pumpAndSettle();
    expect(find.text('Il collegamento non parte'), findsOneWidget);
    expect(find.byType(QrView), findsNothing);
  });
}
