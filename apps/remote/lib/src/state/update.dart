import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_update/presenter_update.dart';

import '../platform/phone.dart';
import 'link.dart';

/// Solo per lo sviluppo: una pagina delle versioni di prova. Si sceglie quando
/// si compila, quindi nella versione distribuita non c'è.
const _testSource = String.fromEnvironment('UPDATES');

/// Dove si cercano le versioni nuove. `null` mentre si sviluppa e nei test.
final updatesProvider = Provider<Updates?>((ref) {
  if (_testSource.isNotEmpty) {
    return Updates(
      installer: Installer.android,
      latest: Uri.parse(_testSource),
    );
  }
  return kReleaseMode ? Updates(installer: Installer.android) : null;
});

/// L'aggiornamento, se ce n'è uno. Si cerca all'avvio.
final updateProvider = NotifierProvider<UpdateController, UpdateStep?>(
  UpdateController.new,
);

class UpdateController extends Notifier<UpdateStep?> {
  UpdateFlow? _flow;

  @override
  UpdateStep? build() {
    final updates = ref.watch(updatesProvider);
    if (updates == null) return null;
    final phone = ref.watch(phoneProvider);
    final flow = _flow = UpdateFlow(
      updates: updates,
      folder: phone.updateFolder,
      install: phone.installUpdate,
      onStep: (step) {
        if (ref.mounted) state = step;
      },
    );
    // Se si sta già cantando le parole non si coprono.
    unawaited(flow.check(busy: () => ref.read(linkProvider).live != null));
    return null;
  }

  void start() => unawaited(_flow?.start());

  void later() => _flow?.later();
}
