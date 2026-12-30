import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'navigation.dart';
import 'output.dart';
import 'projection.dart';
import 'settings.dart';
import 'toast.dart';

/// Gli schermi collegati e le finestre del proiettore.
final projectorProvider = StreamProvider<ProjectorState>(
  (ref) => ref.watch(engineProvider).projectorStates(),
);

extension OutputWindows on ProjectorState? {
  /// La finestra di un output. Senza, è spento.
  OutputState windowOf(String output) =>
      this?.outputs.where((o) => o.id == output).firstOrNull ??
      OutputState(id: output, status: ProjectorStatus.off);
}

/// Lo schermo di ogni output acceso. Due output non possono stare sullo stesso
/// schermo: vale il primo.
Map<String, String> outputScreens(AppSettings settings) {
  final used = <String>{};
  return {
    for (final output in settings.outputs)
      if (output.kind == OutputKind.screen && output.on)
        if (output.screen case final screen? when used.add(screen))
          output.id: screen,
  };
}

/// Tiene la finestra di ogni output sullo schermo scelto nelle impostazioni.
final projectorTargetProvider = Provider<void>((ref) {
  final screens = ref.watch(
    settingsProvider.select((s) => _Screens(outputScreens(s))),
  );
  unawaited(
    ref
        .read(toastProvider.notifier)
        .guard(
          'Il proiettore non si apre',
          () => ref.read(engineProvider).showOutputs(screens.byOutput),
        ),
  );
});

/// Una mappa uguale a un'altra con le stesse cose: cambiare un colore non deve
/// far riaprire le finestre.
@immutable
class _Screens {
  const _Screens(this.byOutput);

  final Map<String, String> byOutput;

  @override
  bool operator ==(Object other) =>
      other is _Screens && mapEquals(other.byOutput, byOutput);

  @override
  int get hashCode => Object.hashAll(byOutput.values);
}

/// Avvisa quando le slide non arrivano su uno schermo, senza interrompere la
/// regia.
final projectorAlertsProvider = Provider<void>(_ProjectorAlerts.new);

class _ProjectorAlerts {
  _ProjectorAlerts(this._ref) {
    _ref
      ..listen(projectorProvider, (before, now) {
        final windows = now.value?.outputs ?? const [];
        final old = before?.value;
        final changed =
            before?.hasValue != now.hasValue ||
            old?.outputs.length != windows.length ||
            windows.any((w) => old.windowOf(w.id).status != w.status);
        if (!changed) return;
        final wasShowing =
            old?.outputs.any((w) => w.status == ProjectorStatus.showing) ??
            false;
        if (wasShowing || _ref.read(liveProvider) != null) {
          _check();
        } else {
          _toast.closeTagged(_tag);
        }
      })
      ..listen(liveProvider, (before, now) {
        if (before == null && now != null) _check();
      });
  }

  final Ref _ref;
  bool _suggested = false;

  static const _tag = 'proiettore';

  ToastController get _toast => _ref.read(toastProvider.notifier);

  void _check() {
    final projector = _ref.read(projectorProvider).value;
    if (projector == null) return;
    final settings = _ref.read(settingsProvider);
    final several = outputScreens(settings).length > 1;
    for (final output in settings.outputs) {
      final window = projector.windowOf(output.id);
      final name = several ? output.name : 'Proiettore';
      switch (window.status) {
        case ProjectorStatus.disconnected:
          return _warn(
            several ? '$name: schermo scollegato' : 'Proiettore scollegato',
            'La regia continua. La slide torna appena lo ricolleghi.',
          );
        case ProjectorStatus.onControlScreen:
          return _warn(
            several
                ? '$name: su quello schermo c’è la regia'
                : 'Sullo schermo scelto c’è la regia',
            'Sposta questa finestra, oppure scegli un altro schermo.',
          );
        case ProjectorStatus.failed:
          return _warn(
            several ? '$name non si apre' : 'Il proiettore non si apre',
            window.problem ?? '',
          );
        case ProjectorStatus.off ||
            ProjectorStatus.opening ||
            ProjectorStatus.showing:
          break;
      }
    }
    _suggest(projector, settings);
  }

  /// Una volta sola, se lo schermo non è mai stato scelto.
  void _suggest(ProjectorState projector, AppSettings settings) {
    if (projector.outputs.isNotEmpty ||
        settings.projectorScreen != null ||
        !settings.projectorOn ||
        settings.moreOutputs.any((o) => o.on && o.kind != OutputKind.mirror)) {
      return _toast.closeTagged(_tag);
    }
    if (_suggested) return;
    _suggested = true;
    if (projector.screens.length > 1) {
      _warn(
        'Scegli dove proiettare',
        'Le slide non sono ancora su nessuno schermo.',
      );
    } else {
      _warn(
        'Nessun proiettore collegato',
        'Collegalo al PC, poi scegli lo schermo.',
      );
    }
  }

  void _warn(String title, String detail) => _toast.display(
    ToastMessage(
      title,
      detail,
      tag: _tag,
      stays: true,
      action: 'Scegli lo schermo',
      onAction: () {
        _toast.close();
        _ref
            .read(settingsPageProvider.notifier)
            .open(SettingsPage.whereToProject(_ref.read(settingsProvider)));
        _ref.read(sectionProvider.notifier).goTo(Section.settings);
      },
    ),
  );
}
