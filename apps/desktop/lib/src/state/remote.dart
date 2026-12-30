import 'dart:async';
import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import '../text.dart';
import 'settings.dart';
import 'toast.dart';

/// Il collegamento dei telefoni.
final remoteProvider = StreamProvider<RemoteState>(
  (ref) => ref.watch(engineProvider).remoteStates(),
);

/// Apre o chiude il collegamento secondo le impostazioni.
final remoteTargetProvider = Provider<void>((ref) {
  final (on, network) = ref.watch(
    settingsProvider.select((s) => (s.remoteOn, s.remoteNetwork)),
  );
  unawaited(
    ref
        .read(toastProvider.notifier)
        .guard(
          'Il collegamento dei telefoni non parte',
          () => ref.read(engineProvider).setRemote(on, network),
        ),
  );
});

/// Nel titolo della finestra si vede sempre quanti telefoni sono collegati.
final windowTitleProvider = Provider<void>((ref) {
  final count = ref.watch(
    remoteProvider.select(
      (r) => r.value?.devices.where((d) => d.connected).length ?? 0,
    ),
  );
  ref
      .read(engineProvider)
      .setWindowTitle(
        count == 0
            ? 'DefPresenter'
            : 'DefPresenter, ${countOf(count, 'dispositivo collegato', 'dispositivi collegati')}',
      );
});

/// Ciò che si apre fuori dall'app.
enum SystemPage {
  /// Dove si imposta la rete come privata.
  wifi('explorer.exe', ['ms-settings:network-wifi']),
  ethernet('explorer.exe', ['ms-settings:network-ethernet']),

  /// L'elenco delle app che il firewall lascia passare.
  firewall('control.exe', [
    '/name',
    'Microsoft.WindowsFirewall',
    '/page',
    'pageConfigureApps',
  ]),

  /// Il programma gratuito che serve per NDI, dal sito di chi lo fa. Li apre il
  /// browser: l'app non scarica nulla.
  ndiRuntime('explorer.exe', ['https://ndi.link/NDIRedistV6']),
  ndiSite('explorer.exe', ['https://ndi.video/']);

  const SystemPage(this.program, this.arguments);

  final String program;
  final List<String> arguments;
}

final openSystemPageProvider = Provider<Future<void> Function(SystemPage page)>(
  (ref) =>
      (page) => Process.start(page.program, page.arguments),
);
