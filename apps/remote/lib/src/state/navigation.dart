import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_protocol/presenter_protocol.dart';

import 'link.dart';
import 'store.dart';

/// Cosa fa chi tiene in mano il telefono.
enum Mode {
  /// Legge le parole mentre canta.
  sing,

  /// Sceglie canti e versetti e cambia le slide.
  drive,

  /// Mostra lo stesso schermo del proiettore.
  mirror,
}

/// Le schermate principali, nell'ordine in cui stanno affiancate.
enum Stage { link, mode, app, settings }

/// La modalità scelta. `null` se con questo PC non si è ancora scelto.
final modeProvider = NotifierProvider<ModeController, Mode?>(
  ModeController.new,
);

class ModeController extends Notifier<Mode?> {
  @override
  Mode? build() {
    // Un PC nuovo, o il permesso tolto: si riparte da una scelta valida.
    ref.listen(linkProvider, (before, now) {
      if (now.phase == LinkPhase.none) {
        _set(null);
      } else if (state == Mode.drive && now.connected && !now.canCommand) {
        _set(Mode.sing);
        ref.read(codeRequestProvider.notifier).permissionTaken();
      }
    });
    final store = ref.watch(storeProvider);
    final mode = store.pc == null
        ? null
        : Mode.values.asNameMap()[store.read('mode')];
    ref.read(linkProvider.notifier).mirroring = mode == Mode.mirror;
    return mode;
  }

  void sing() => _set(Mode.sing);

  void mirror() => _set(Mode.mirror);

  /// Torna alla scelta della modalità.
  void choose() => _set(null);

  /// Per comandare serve il permesso: se manca si chiede il codice.
  void drive() {
    if (ref.read(linkProvider).role == Role.controller) {
      _set(Mode.drive);
    } else {
      ref.read(codeRequestProvider.notifier).open();
    }
  }

  void _set(Mode? mode) {
    state = mode;
    ref.read(linkProvider.notifier).mirroring = mode == Mode.mirror;
    ref.read(storeProvider).write('mode', mode?.name);
  }
}

/// La richiesta del codice, quando è aperta.
enum CodeRequest {
  closed,
  open,

  /// Il PC ha appena tolto il permesso.
  taken,
}

final codeRequestProvider =
    NotifierProvider<CodeRequestController, CodeRequest>(
      CodeRequestController.new,
    );

class CodeRequestController extends Notifier<CodeRequest> {
  @override
  CodeRequest build() => CodeRequest.closed;

  void open() => state = CodeRequest.open;
  void permissionTaken() => state = CodeRequest.taken;
  void close() => state = CodeRequest.closed;
}

final settingsOpenProvider = NotifierProvider<Toggle, bool>(Toggle.new);

class Toggle extends Notifier<bool> {
  @override
  bool build() => false;

  void set(bool value) => state = value;
}

final stageProvider = Provider<Stage>((ref) {
  final phase = ref.watch(linkProvider.select((l) => l.phase));
  if (phase == LinkPhase.none || phase == LinkPhase.connecting) {
    return Stage.link;
  }
  if (ref.watch(modeProvider) == null) return Stage.mode;
  return ref.watch(settingsOpenProvider) ? Stage.settings : Stage.app;
});
