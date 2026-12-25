import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'navigation.dart';
import 'projection.dart';
import 'settings.dart';
import 'toast.dart';

/// Gli schermi collegati e la finestra del proiettore.
final projectorProvider = StreamProvider<ProjectorState>(
  (ref) => ref.watch(engineProvider).projectorStates(),
);

/// Tiene la finestra del proiettore sullo schermo scelto nelle impostazioni.
final projectorTargetProvider = Provider<void>((ref) {
  final screen = ref.watch(
    settingsProvider.select((s) => s.projectorOn ? s.projectorScreen : null),
  );
  unawaited(
    ref
        .read(toastProvider.notifier)
        .guard(
          'Il proiettore non si apre',
          () => ref.read(engineProvider).showProjectorOn(screen),
        ),
  );
});

/// Avvisa quando le slide non arrivano sul proiettore, senza interrompere la
/// regia.
final projectorAlertsProvider = Provider<void>(_ProjectorAlerts.new);

class _ProjectorAlerts {
  _ProjectorAlerts(this._ref) {
    _ref
      ..listen(projectorProvider, (before, now) {
        final status = now.value?.status;
        if (status == before?.value?.status) return;
        final wasShowing = before?.value?.status == ProjectorStatus.showing;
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
    switch (projector.status) {
      case ProjectorStatus.disconnected:
        _warn(
          'Proiettore scollegato',
          'La regia continua. La slide torna appena lo ricolleghi.',
        );
      case ProjectorStatus.onControlScreen:
        _warn(
          'Sullo schermo scelto c’è la regia',
          'Sposta questa finestra, oppure scegli un altro schermo.',
        );
      case ProjectorStatus.failed:
        _warn('Il proiettore non si apre', projector.problem ?? '');
      case ProjectorStatus.off:
        _suggest(projector);
      case ProjectorStatus.opening || ProjectorStatus.showing:
        _toast.closeTagged(_tag);
    }
  }

  /// Una volta sola, se lo schermo non è mai stato scelto.
  void _suggest(ProjectorState projector) {
    final settings = _ref.read(settingsProvider);
    if (settings.projectorScreen != null || !settings.projectorOn) {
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
        _ref.read(settingsPageProvider.notifier).open(SettingsPage.projector);
        _ref.read(sectionProvider.notifier).goTo(Section.settings);
      },
    ),
  );
}
