import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_update/presenter_update.dart';

import '../engine/engine.dart';
import '../platform/installer.dart';
import 'projection.dart';
import 'toast.dart';

/// Solo per lo sviluppo: una pagina delle versioni di prova. Si sceglie quando
/// si compila, quindi nella versione distribuita non c'è.
const _testSource = String.fromEnvironment('UPDATES');

/// Dove si cercano le versioni nuove. `null` mentre si sviluppa e nei test.
final updatesProvider = Provider<Updates?>((ref) {
  if (_testSource.isNotEmpty) {
    return Updates(
      installer: Installer.windows,
      latest: Uri.parse(_testSource),
    );
  }
  return kReleaseMode ? Updates(installer: Installer.windows) : null;
});

final installProvider = Provider<Future<void> Function(File file)>(
  (ref) => installOnWindows,
);

/// L'aggiornamento, se ce n'è uno. Si cerca all'avvio.
final updateProvider = NotifierProvider<UpdateController, UpdateStep?>(
  UpdateController.new,
);

class UpdateController extends Notifier<UpdateStep?> {
  UpdateFlow? _flow;

  static const _seenKey = 'app_version';

  @override
  UpdateStep? build() {
    unawaited(_greet());
    final updates = ref.watch(updatesProvider);
    if (updates == null) return null;
    final flow = _flow = UpdateFlow(
      updates: updates,
      folder: () async => Directory(
        '${Directory.systemTemp.path}${Platform.pathSeparator}'
        'DefPresenter-aggiornamento',
      ),
      install: ref.watch(installProvider),
      onStep: (step) {
        if (ref.mounted) state = step;
      },
    );
    unawaited(flow.check(busy: () => ref.read(liveProvider) != null));
    return null;
  }

  void start() => unawaited(_flow?.start());

  void later() => _flow?.later();

  /// Al primo avvio dopo un aggiornamento lo dice.
  Future<void> _greet() async {
    final engine = ref.read(engineProvider);
    final seen = (await engine.settings())[_seenKey];
    if (seen == appVersion || !ref.mounted) return;
    await engine.setSetting(_seenKey, appVersion);
    if (seen != null && isNewer(appVersion, than: seen) && ref.mounted) {
      ref
          .read(toastProvider.notifier)
          .show('DefPresenter è alla versione $appVersion');
    }
  }
}
