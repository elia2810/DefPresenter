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

/// Le schermate principali, nell'ordine in cui si incontrano.
enum Stage { link, mode, app }

/// I nomi in alto: le modalità, e le scelte di questo telefono.
enum Section {
  sing('Canto'),
  drive('Comando'),
  mirror('Specchio'),
  options('Opzioni');

  const Section(this.label);

  final String label;
}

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
        ref.read(optionsOpenProvider.notifier).set(false);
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

  void sing() => _show(Mode.sing);

  void mirror() => _show(Mode.mirror);

  /// Torna alla scelta della modalità.
  void choose() => _show(null);

  /// Per comandare serve il permesso: se manca si chiede il codice.
  void drive() {
    if (ref.read(linkProvider).role == Role.controller) {
      _show(Mode.drive);
    } else {
      ref.read(codeRequestProvider.notifier).open();
    }
  }

  /// Scelta da chi usa il telefono: si esce anche dalle opzioni.
  void _show(Mode? mode) {
    ref.read(optionsOpenProvider.notifier).set(false);
    _set(mode);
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

/// Si guardano le opzioni: la modalità sotto resta quella.
final optionsOpenProvider = NotifierProvider<Toggle, bool>(Toggle.new);

/// Lo Specchio a tutto schermo anche con il telefono in verticale. Si ricorda:
/// un tablet sul palco che si riavvia torna com'era.
final mirrorFullProvider = NotifierProvider<MirrorFull, bool>(MirrorFull.new);

class MirrorFull extends Notifier<bool> {
  @override
  bool build() => ref.watch(storeProvider).read('mirror') == 'full';

  void set(bool value) {
    state = value;
    ref.read(storeProvider).write('mirror', value ? 'full' : null);
  }
}

final sectionProvider = Provider<Section>((ref) {
  if (ref.watch(optionsOpenProvider)) return Section.options;
  return switch (ref.watch(modeProvider)) {
    Mode.drive => Section.drive,
    Mode.mirror => Section.mirror,
    Mode.sing || null => Section.sing,
  };
});

final navigationProvider = Provider(Navigation.new);

class Navigation {
  Navigation(this._ref);

  final Ref _ref;

  void goTo(Section section) {
    final mode = _ref.read(modeProvider.notifier);
    switch (section) {
      case Section.sing:
        mode.sing();
      case Section.drive:
        mode.drive();
      case Section.mirror:
        mode.mirror();
      case Section.options:
        _ref.read(optionsOpenProvider.notifier).set(true);
    }
  }
}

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
  return ref.watch(modeProvider) == null ? Stage.mode : Stage.app;
});
