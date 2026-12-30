import 'package:defpresenter_remote/src/link/link_page.dart';
import 'package:defpresenter_remote/src/platform/finder.dart';
import 'package:defpresenter_remote/src/state/link.dart';
import 'package:defpresenter_remote/src/state/navigation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'fake_pc.dart';
import 'support.dart';

void main() {
  Future<void> write(WidgetTester tester, String field, String text) async {
    await tester.enterText(
      find.descendant(
        of: find.byWidgetPredicate((w) => w is AppField && w.label == field),
        matching: find.byType(TextField),
      ),
      text,
    );
    await tester.settle();
  }

  testWidgets('la prima volta: PC trovato in rete, poi la modalità', (
    tester,
  ) async {
    final app = await tester.openApp();
    expect(find.text('Collegati al PC'), findsOneWidget);
    await tester.click(find.text('PC sala'));
    expect(app.pc.clients.single.address.toString(), contains('192.168.1.20'));
    expect(app.pc.clients.single.hello.name, 'Telefono di prova');
    expect(find.text('Cosa devi fare?').hitTestable(), findsOneWidget);
    await tester.click(find.text('Canto'));
    expect(find.text('In attesa del PC').hitTestable(), findsOneWidget);
    expect(app.phone.screenOn, isTrue);
    expect(app.store.pc!.name, 'PC sala');
  });

  testWidgets('con il QR', (tester) async {
    final app = await tester.openApp();
    await tester.click(tester.button('Inquadra il QR mostrato dal PC'));
    app.camera('https://example.com');
    await tester.settle();
    expect(find.text('Questo QR non è di DefPresenter'), findsOneWidget);
    // Lo stesso QR arriva molte volte: ci si collega una volta sola.
    for (var i = 0; i < 3; i++) {
      app.camera('defpresenter://pair?h=10.0.0.5&p=47471&id=sala');
    }
    await tester.settle();
    expect(app.pc.clients, hasLength(1));
    expect(app.pc.clients.single.address.port, 47471);
    expect(find.text('Cosa devi fare?').hitTestable(), findsOneWidget);
  });

  testWidgets('con l’indirizzo e il codice si comanda subito', (tester) async {
    final app = await tester.openApp();
    await tester.click(find.text('Scrivi l’indirizzo a mano'));
    expect(
      tester.widget<AppButton>(find.widgetWithText(AppButton, 'Collega')).onTap,
      isNull,
    );
    await write(tester, 'Indirizzo IP del PC', '192.168.1.20');
    await write(tester, 'Codice, solo se devi comandare', FakePc.code);
    await tester.click(find.widgetWithText(AppButton, 'Collega'));
    expect(app.store.token('sala'), FakePc.token);
    await tester.click(find.text('Comando'));
    expect(find.text('Canto di apertura').hitTestable(), findsOneWidget);
  });

  test('indirizzi scritti a mano', () {
    expect(parseAddress(' 192.168.1.20 ')!.port, 47470);
    expect(parseAddress('192,168,1,20')!.host, '192.168.1.20');
    expect(parseAddress('10.0.0.5:47471')!.port, 47471);
    for (final text in [
      '',
      '192.168.1',
      '192.168.1.300',
      '192.168.1.20:0',
      '192.168.1.20:99999',
      'pc-sala',
      '1.2.3.4:5:6',
    ]) {
      expect(parseAddress(text), isNull, reason: text);
    }
  });

  testWidgets('un PC che non risponde: si spiega e si può riprovare', (
    tester,
  ) async {
    final app = await tester.openApp(pc: FakePc()..on = false);
    await tester.click(find.text('PC sala'));
    expect(find.text('Collego…'), findsOneWidget);
    await tester.pump(LinkController.firstAnswer);
    await tester.settle();
    expect(find.text('PC sala non risponde'), findsOneWidget);
    app.pc.on = true;
    await tester.click(find.text('Riprova'));
    expect(find.text('Cosa devi fare?').hitTestable(), findsOneWidget);
  });

  group('codice', () {
    Future<App> ask(WidgetTester tester) async {
      final app = await tester.openApp(memory: known());
      await tester.goTo(Section.drive);
      expect(find.text('Serve il codice'), findsOneWidget);
      return app;
    }

    testWidgets('sbagliato, poi giusto', (tester) async {
      final app = await ask(tester);
      final field = find.byType(TextField).hitTestable();
      await tester.enterText(field, '111111');
      await tester.settle();
      expect(find.text('111 111'), findsOneWidget);
      await tester.click(find.text('Sblocca il comando'));
      expect(find.textContaining('ancora 4 volte'), findsOneWidget);
      await tester.enterText(field, FakePc.code);
      await tester.settle();
      expect(find.textContaining('Codice sbagliato'), findsNothing);
      await tester.click(find.text('Sblocca il comando'));
      expect(find.text('Serve il codice'), findsNothing);
      expect(find.text('Canto di apertura').hitTestable(), findsOneWidget);
      expect(app.store.token('sala'), FakePc.token);
      // In Comando lo schermo si spegne come al solito.
      expect(app.phone.screenOn, isFalse);
    });

    testWidgets('si può restare in Canto, anche con Indietro', (tester) async {
      await ask(tester);
      await tester.click(find.text('Resta in Canto'));
      expect(find.text('In attesa del PC').hitTestable(), findsOneWidget);
      await tester.goTo(Section.drive);
      expect(await tester.back(), isTrue);
      expect(find.text('Serve il codice'), findsNothing);
      expect(find.text('In attesa del PC').hitTestable(), findsOneWidget);
    });
  });

  testWidgets('la volta dopo si ricollega da solo e può comandare', (
    tester,
  ) async {
    final app = await tester.openApp(
      pc: FakePc()..allows = true,
      memory: known(mode: 'drive', token: true),
    );
    expect(app.pc.clients.single.hello.token, FakePc.token);
    expect(find.text('Canto di apertura').hitTestable(), findsOneWidget);
  });

  testWidgets('se cade restano le parole, poi riprende', (tester) async {
    final app = await tester.openApp(memory: known());
    app.pc.showSong(1, 0);
    await tester.settle();
    app.pc.turnOff();
    await tester.settle();
    expect(find.text('Connessione persa'), findsOneWidget);
    expect(find.text(lines.first), findsWidgets);
    app.pc.showSong(1, 1);
    app.pc.turnOn();
    await tester.settle();
    expect(find.text('Connessione persa'), findsNothing);
    expect(find.text('2 di 3'), findsOneWidget);
  });

  testWidgets('se il PC cambia indirizzo lo ritrova', (tester) async {
    final app = await tester.openApp(memory: known());
    app.finder.last = const [
      FoundPc(name: 'Altro', host: '10.0.0.9', port: 47470, serverId: 'x'),
      FoundPc(name: 'PC sala', host: '10.0.0.7', port: 47470, serverId: 'sala'),
    ];
    app.pc.turnOff();
    await tester.settle();
    expect(app.finder.searches, 0, reason: 'prima si aspetta un poco');
    app.pc.on = true;
    await tester.pump(LinkController.beforeSearch);
    await tester.settle();
    expect(app.pc.clients.last.address.host, '10.0.0.7');
    expect(find.text('Connessione persa'), findsNothing);
    expect(app.store.pc!.host, '10.0.0.7');
  });

  testWidgets('permesso tolto dal PC mentre si comanda', (tester) async {
    final app = await tester.openApp(
      pc: FakePc()..allows = true,
      memory: known(mode: 'drive', token: true),
    );
    app.pc.revoke();
    await tester.settle();
    expect(find.textContaining('ti hanno tolto il permesso'), findsOneWidget);
    expect(app.store.token('sala'), isNull);
    await tester.click(find.text('Resta in Canto'));
    expect(find.text('In attesa del PC').hitTestable(), findsOneWidget);
  });

  testWidgets('permesso tolto mentre il telefono era spento', (tester) async {
    final app = await tester.openApp(memory: known(mode: 'drive', token: true));
    expect(app.store.token('sala'), isNull);
    expect(find.text('Serve il codice'), findsOneWidget);
  });

  testWidgets('se il PC rifiuta si dice perché', (tester) async {
    for (final (reason, title) in [
      (ErrorCode.removed, 'Il PC ti ha scollegato'),
      (ErrorCode.version, 'Versioni diverse'),
      (ErrorCode.full, 'Troppi dispositivi collegati'),
    ]) {
      final app = await tester.openApp(
        pc: FakePc()..refuses = reason,
        memory: known(token: true),
      );
      expect(find.text(title), findsOneWidget);
      expect(app.store.pc, isNull);
      expect(app.store.token('sala') == null, reason == ErrorCode.removed);
    }
  });

  group('permesso di rete di Android 17', () {
    testWidgets('si spiega, si chiede e poi si collega', (tester) async {
      final app = await tester.openApp(phone: FakePhone(localNetwork: false));
      // Senza permesso Android aprirebbe una sua finestra: non si cerca da
      // soli.
      expect(app.finder.searches, 0);
      await tester.click(find.text('Cerca i PC in rete'));
      expect(find.text('Serve un permesso'), findsOneWidget);
      expect(app.phone.asked, 0);
      await tester.click(find.text('Continua'));
      expect(app.phone.asked, 1);
      await tester.click(find.text('PC sala'));
      expect(find.text('Cosa devi fare?').hitTestable(), findsOneWidget);
    });

    testWidgets('se si dice di no resta scritto cosa fare', (tester) async {
      final phone = FakePhone(localNetwork: false)..answer = false;
      final app = await tester.openApp(phone: phone);
      await tester.click(find.text('Cerca i PC in rete'));
      await tester.click(find.text('Non ora'));
      expect(phone.asked, 0);
      expect(find.text('Serve un permesso'), findsNothing);
      await tester.click(find.text('Cerca i PC in rete'));
      await tester.click(find.text('Continua'));
      expect(find.text('Manca il permesso per il Wi-Fi'), findsOneWidget);
      await tester.click(find.text('Apri le impostazioni'));
      expect(phone.settingsOpened, 1);
      expect(app.pc.clients, isEmpty);
    });
  });

  testWidgets('Indietro nella schermata del collegamento', (tester) async {
    await tester.openApp();
    await tester.click(find.text('Scrivi l’indirizzo a mano'));
    expect(await tester.back(), isTrue);
    expect(find.text('Scrivi l’indirizzo a mano'), findsOneWidget);
    await tester.click(tester.button('Inquadra il QR mostrato dal PC'));
    expect(await tester.back(), isTrue);
    expect(tester.button('Inquadra il QR mostrato dal PC'), findsOneWidget);
    expect(await tester.back(), isFalse, reason: 'qui esce dall’app');
  });

  testWidgets('si può cambiare PC dalle impostazioni', (tester) async {
    final app = await tester.openApp(memory: known());
    await tester.goTo(Section.options);
    expect(find.text('192.168.1.20, collegato'), findsOneWidget);
    await tester.click(find.text('Scollega'));
    expect(find.text('Collegati al PC').hitTestable(), findsOneWidget);
    expect(app.store.pc, isNull);
    // Con un altro PC la modalità si sceglie di nuovo.
    await tester.click(find.text('PC sala'));
    expect(find.text('Cosa devi fare?').hitTestable(), findsOneWidget);
  });

  testWidgets('quando si riapre l’app riprova subito', (tester) async {
    final app = await tester.openApp(memory: known());
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
      AppLifecycleState.resumed,
    ]) {
      tester.binding.handleAppLifecycleStateChanged(state);
    }
    await tester.settle();
    expect(app.pc.clients.single.retries, 1);
    // Il tasto volume in Canto regola il volume.
    await tester.key(LogicalKeyboardKey.audioVolumeDown);
    expect(app.pc.commands, isEmpty);
  });
}
