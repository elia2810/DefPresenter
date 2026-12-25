import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'home.dart';
import 'layout.dart';
import 'link/code_dialog.dart';
import 'link/link_page.dart';
import 'link/mode_page.dart';
import 'platform/phone.dart';
import 'settings/settings_page.dart';
import 'state/drive.dart';
import 'state/link.dart';
import 'state/navigation.dart';
import 'state/settings.dart';
import 'state/update.dart';
import 'update/update_dialog.dart';

/// Le schermate principali affiancate, e il tasto Indietro di Android.
class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});

  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(
      // Con l'app chiusa Android può aver fermato il collegamento.
      onResume: ref.read(linkProvider.notifier).retryNow,
    );
    HardwareKeyboard.instance.addHandler(_onKey);
    ref.listenManual(
      stageProvider.select((stage) => stage == Stage.app),
      (_, _) => _keepScreenOn(),
      fireImmediately: true,
    );
    ref.listenManual(modeProvider, (_, _) => _keepScreenOn());
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKey);
    _lifecycle.dispose();
    super.dispose();
  }

  /// Mentre si canta, o si rispecchia il proiettore, lo schermo non si spegne.
  void _keepScreenOn() {
    final watched =
        ref.read(stageProvider) == Stage.app &&
        const {Mode.sing, Mode.mirror}.contains(ref.read(modeProvider));
    unawaited(ref.read(phoneProvider).keepScreenOn(watched));
  }

  /// I tasti volume cambiano slide solo in modalità Comando, e solo se lo si è
  /// scelto. Altrimenti fanno il loro lavoro.
  bool _onKey(KeyEvent event) {
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.audioVolumeDown => 1,
      LogicalKeyboardKey.audioVolumeUp => -1,
      _ => 0,
    };
    if (step == 0 ||
        !ref.read(settingsProvider).volumeKeys ||
        !ref.read(volumeKeysActiveProvider)) {
      return false;
    }
    // Tenere premuto non fa correre le slide.
    if (event is KeyDownEvent) {
      final commands = ref.read(commandsProvider);
      unawaited(step > 0 ? commands.next() : commands.previous());
    }
    return true;
  }

  /// Cosa chiude il tasto Indietro. `null` se deve uscire dall'app.
  VoidCallback? _back(BuildContext context) {
    if (ref.watch(updateProvider) != null) {
      return ref.read(updateProvider.notifier).later;
    }
    if (ref.watch(codeRequestProvider) != CodeRequest.closed) {
      return ref.read(codeRequestProvider.notifier).close;
    }
    switch (ref.watch(stageProvider)) {
      case Stage.settings:
        return () => ref.read(settingsOpenProvider.notifier).set(false);
      case Stage.link:
        if (ref.watch(linkWayProvider) != LinkWay.start) {
          return () => ref.read(linkWayProvider.notifier).show(LinkWay.start);
        }
        return null;
      case Stage.app:
        if (ref.watch(modeProvider) == Mode.mirror) {
          return ref.read(modeProvider.notifier).choose;
        }
        // Sul tablet elenco e contenuto si vedono insieme.
        if (FormFactor.of(context).isPhone &&
            ref.watch(modeProvider) == Mode.drive &&
            ref.watch(openItemProvider) != null) {
          return ref.read(openItemProvider.notifier).close;
        }
        return null;
      case Stage.mode:
        return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final stage = ref.watch(stageProvider);
    final wallpaper = ref.watch(settingsProvider.select((s) => s.wallpaper));
    final back = _back(context);
    return PopScope(
      canPop: back == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) back?.call();
      },
      child: Scaffold(
        resizeToAvoidBottomInset: false,
        body: Stack(
          fit: StackFit.expand,
          children: [
            SectionSlider(
              index: stage.index,
              center: 1,
              wallpaper: Wallpaper(wallpaper),
              sections: const [
                LinkPage(),
                ModePage(),
                HomePage(),
                SettingsPage(),
              ],
            ),
            const CodeDialog(),
            const UpdateDialog(),
          ],
        ),
      ),
    );
  }
}
