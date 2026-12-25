import 'dart:async';
import 'dart:io';

import 'package:meta/meta.dart';

import 'release.dart';
import 'updates.dart';

/// A che punto è l'aggiornamento.
@immutable
sealed class UpdateStep {
  const UpdateStep(this.release);

  final Release release;
}

/// C'è una versione nuova: si chiede cosa fare.
class UpdateOffered extends UpdateStep {
  const UpdateOffered(super.release);
}

class UpdateDownloading extends UpdateStep {
  const UpdateDownloading(super.release, this.done);

  /// Da 0 a 1.
  final double done;
}

/// Il file è pronto e se ne occupa il sistema, che può chiedere una conferma.
class UpdateInstalling extends UpdateStep {
  const UpdateInstalling(super.release);
}

class UpdateBroken extends UpdateStep {
  const UpdateBroken(super.release, this.message);

  final String message;
}

/// L'aggiornamento dall'inizio alla fine, uguale per PC e Android.
class UpdateFlow {
  UpdateFlow({
    required this.updates,
    required this.folder,
    required this.install,
    required this.onStep,
  });

  final Updates updates;

  /// Dove scaricare.
  final Future<Directory> Function() folder;

  /// Consegna il file al sistema.
  final Future<void> Function(File file) install;

  /// `null` quando non c'è niente da mostrare.
  final void Function(UpdateStep? step) onStep;

  Release? _release;
  File? _file;
  Completer<void>? _cancel;

  /// Si fa una volta sola, all'avvio. Se nel frattempo si è [busy], per esempio
  /// perché si sta proiettando, non disturba: se ne riparla al prossimo avvio.
  Future<void> check({required bool Function() busy}) async {
    final release = await updates.find();
    if (release == null || busy()) return;
    _release = release;
    onStep(UpdateOffered(release));
  }

  /// Scarica e installa. Se il file c'è già si riparte da lì.
  Future<void> start() async {
    final release = _release;
    if (release == null || _cancel != null) return;
    final cancel = _cancel = Completer<void>();
    try {
      var file = _file;
      if (file == null) {
        onStep(UpdateDownloading(release, 0));
        var shown = 0;
        file = _file = await updates.download(
          release,
          await folder(),
          cancelled: cancel.future,
          onProgress: (done) {
            // Un passo alla volta: i pezzi che arrivano sono migliaia.
            final percent = (done * 100).floor();
            if (percent == shown || cancel.isCompleted) return;
            shown = percent;
            onStep(UpdateDownloading(release, done));
          },
        );
      }
      if (cancel.isCompleted) return;
      onStep(UpdateInstalling(release));
      await install(file);
    } on Object catch (error) {
      if (!cancel.isCompleted) {
        onStep(
          UpdateBroken(
            release,
            error is UpdateFailed ? error.message : 'Qualcosa è andato storto.',
          ),
        );
      }
    } finally {
      _cancel = null;
    }
  }

  /// Non adesso: se ne riparla al prossimo avvio.
  void later() {
    if (_cancel case final cancel? when !cancel.isCompleted) cancel.complete();
    onStep(null);
  }
}
