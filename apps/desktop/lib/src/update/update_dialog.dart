import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';
import 'package:presenter_update/presenter_update.dart';

import '../state/update.dart';

/// "C'è una versione nuova", poi lo scaricamento.
class UpdateDialog extends ConsumerWidget {
  const UpdateDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(updateProvider);
    if (step == null) return const SizedBox();
    final update = ref.read(updateProvider.notifier);
    final version = step.release.version;
    return ModalLayer(
      label: 'Aggiornamento',
      maxWidth: 520,
      // Una volta partita l'installazione decide Windows.
      onDismiss: step is UpdateInstalling ? null : update.later,
      child: switch (step) {
        UpdateOffered() => UpdatePanel(
          title: 'C’è una versione nuova',
          detail: 'Hai la $appVersion, è uscita la $version.',
          notes: step.release.notes,
          keeps: 'Canti, Bibbie e impostazioni restano come sono.',
          action: 'Riavvia e aggiorna',
          onAction: update.start,
          dismiss: 'Più tardi',
          onDismiss: update.later,
        ),
        UpdateDownloading(:final done) => UpdatePanel(
          title: 'Scarico la versione $version',
          detail: '${(done * 100).floor()}%',
          progress: done,
          dismiss: 'Annulla',
          onDismiss: update.later,
        ),
        UpdateInstalling() => const UpdatePanel(
          title: 'Riavvio DefPresenter',
          detail:
              'Windows chiede il permesso: premi Sì. L’app si riapre da sola.',
          progress: 1,
        ),
        UpdateBroken(:final message) => UpdatePanel(
          title: 'L’aggiornamento non è partito',
          detail: '$message Puoi continuare a usare l’app così com’è.',
          action: 'Riprova',
          onAction: update.start,
          dismiss: 'Più tardi',
          onDismiss: update.later,
        ),
      },
    );
  }
}
