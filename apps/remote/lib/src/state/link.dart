import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_protocol/presenter_protocol.dart';

import '../platform/finder.dart';
import '../platform/phone.dart';
import 'store.dart';

enum LinkPhase {
  /// Bisogna scegliere un PC.
  none,

  /// Il primo collegamento con un PC appena scelto.
  connecting,
  connected,

  /// Il PC è conosciuto ma ora non risponde. Si riprova da soli.
  lost,
}

/// Perché ci si trova a scegliere un PC.
enum LinkProblem {
  /// Il PC scelto non risponde.
  unreachable,

  /// Android non ha il permesso di parlare con il PC.
  permission,

  /// Scollegati da chi sta al PC.
  removed,

  /// Le due app hanno versioni diverse.
  version,

  /// Il PC ha già troppi telefoni.
  full,
}

@immutable
class LinkState {
  const LinkState({
    this.phase = LinkPhase.none,
    this.pc,
    this.role = Role.viewer,
    this.live,
    this.problem,
    this.session = 0,
    this.library = 0,
  });

  final LinkPhase phase;

  /// Il PC a cui si è collegati, o si prova a collegarsi.
  final KnownPc? pc;
  final Role role;

  /// Cosa è in proiezione. Resta anche se il collegamento cade.
  final LiveState? live;
  final LinkProblem? problem;

  /// Cresce a ogni collegamento.
  final int session;

  /// Cresce quando gli elenchi del PC vanno richiesti di nuovo.
  final int library;

  bool get connected => phase == LinkPhase.connected;
  bool get canCommand => role == Role.controller;

  LinkState copyWith({
    LinkPhase? phase,
    KnownPc? pc,
    Role? role,
    LiveState? live,
    int? session,
    int? library,
  }) => LinkState(
    phase: phase ?? this.phase,
    pc: pc ?? this.pc,
    role: role ?? this.role,
    live: live ?? this.live,
    problem: problem,
    session: session ?? this.session,
    library: library ?? this.library,
  );
}

/// Crea il client. I test ne usano uno collegato a un PC finto.
final clientFactoryProvider =
    Provider<PresenterClient Function(Uri address, Hello hello)>(
      (ref) =>
          (address, hello) => PresenterClient(address, hello: hello),
    );

final linkProvider = NotifierProvider<LinkController, LinkState>(
  LinkController.new,
);

/// Il collegamento con il PC: lo tiene, lo riprende e ricorda il permesso.
class LinkController extends Notifier<LinkState> {
  PresenterClient? _client;
  bool _mirroring = false;
  StreamSubscription<ClientEvent>? _events;
  StreamSubscription<List<FoundPc>>? _search;
  Timer? _patience;

  /// Cresce a ogni apertura e chiusura: chi si accorge di essere rimasto
  /// indietro si ferma.
  int _turn = 0;

  /// Quanto aspettare la prima risposta di un PC scelto a mano.
  static const firstAnswer = Duration(seconds: 8);

  /// Dopo quanto si cerca se il PC ha cambiato indirizzo.
  static const beforeSearch = Duration(seconds: 6);

  Store get _store => ref.read(storeProvider);

  @override
  LinkState build() {
    ref.onDispose(_stop);
    final pc = ref.watch(storeProvider).pc;
    if (pc == null) return const LinkState();
    // Il PC dell'ultima volta: si riprova finché non risponde.
    unawaited(Future.microtask(() => _resume(pc)));
    return LinkState(phase: LinkPhase.lost, pc: pc);
  }

  Future<void> _resume(KnownPc pc) async {
    if (!await ref.read(phoneProvider).hasLocalNetwork()) {
      state = const LinkState(problem: LinkProblem.permission);
      return;
    }
    await _open(pc);
  }

  /// Si collega a un PC scelto dall'utente. Con [code] chiede anche il permesso
  /// di comandare.
  Future<void> connect(KnownPc pc, {String code = ''}) async {
    state = LinkState(phase: LinkPhase.connecting, pc: pc);
    if (!await ref.read(phoneProvider).hasLocalNetwork()) {
      state = const LinkState(problem: LinkProblem.permission);
      return;
    }
    _patience = Timer(firstAnswer, () => _giveUp(LinkProblem.unreachable));
    await _open(pc, code: code);
  }

  /// Torna alla scelta del PC e dimentica questo.
  void forget() {
    _stop();
    _store.pc = null;
    state = const LinkState();
  }

  void permissionDenied() {
    _stop();
    state = LinkState(problem: LinkProblem.permission, pc: state.pc);
  }

  void clearProblem() {
    if (state.problem != null) state = const LinkState();
  }

  /// Dice al PC se qui si vede lo specchio: può esserci un aspetto scelto per
  /// questo dispositivo.
  set mirroring(bool on) {
    _mirroring = on;
    _client?.mirroring = on;
  }

  /// Riprova subito, per esempio quando si riapre l'app.
  void retryNow() => _client?.retryNow();

  /// Il client, se il PC risponde.
  PresenterClient? get client => state.connected ? _client : null;

  /// Chiede il permesso di comandare. Restituisce `null` se il codice è
  /// giusto.
  Future<RequestFailed?> claim(String code) async {
    final client = this.client;
    if (client == null) return const RequestFailed(ErrorCode.disconnected);
    try {
      await client.claimControl(code);
      return null;
    } on RequestFailed catch (failed) {
      return failed;
    }
  }

  Future<void> _open(KnownPc pc, {String code = ''}) async {
    final turn = ++_turn;
    _close();
    final token = _store.token(pc.serverId);
    final name = await ref.read(phoneProvider).name();
    if (!ref.mounted || turn != _turn) return;
    final client = _client = ref.read(clientFactoryProvider)(
      PresenterClient.addressOf(pc.host, pc.port),
      Hello(
        deviceId: _store.deviceId,
        name: name,
        form: ref.read(formProvider),
        token: token,
      ),
    )..mirroring = _mirroring;
    _events = client.events.listen((event) {
      switch (event) {
        case Connected(:final welcome):
          _welcome(pc, welcome, code: code, sent: token);
          // Il codice serve una volta sola, non a ogni ricollegamento.
          code = '';
        case StateReceived(:final state):
          this.state = this.state.copyWith(live: state);
        case RoleReceived(:final role, :final token):
          _store.setToken(state.pc!.serverId, token);
          state = state.copyWith(role: role);
        case LibraryRefreshed():
          state = state.copyWith(library: state.library + 1);
        case Disconnected():
          state = state.copyWith(phase: LinkPhase.lost);
          _searchLater();
        case ClientRefused(:final reason):
          _refused(reason);
      }
    });
    if (state.phase == LinkPhase.lost) _searchLater();
  }

  void _welcome(
    KnownPc pc,
    Welcome welcome, {
    required String code,
    required String? sent,
  }) {
    _patience?.cancel();
    unawaited(_search?.cancel());
    _search = null;
    final now = KnownPc(
      host: pc.host,
      port: pc.port,
      name: welcome.name,
      serverId: welcome.serverId,
    );
    _store.pc = now;

    final token = _store.token(welcome.serverId);
    if (welcome.role == Role.viewer && token != null) {
      if (token == sent) {
        // Il PC ha tolto il permesso mentre non c'eravamo.
        _store.setToken(welcome.serverId, null);
      } else {
        // Scrivendo solo l'indirizzo non si sapeva quale PC fosse: ora sì.
        state = state.copyWith(phase: LinkPhase.connecting, pc: now);
        unawaited(_open(now, code: code));
        return;
      }
    }
    state = LinkState(
      phase: LinkPhase.connected,
      pc: now,
      role: welcome.role,
      live: welcome.state,
      session: state.session + 1,
      library: state.library + 1,
    );
    if (code.isNotEmpty && welcome.role == Role.viewer) {
      // Se è sbagliato si resta a guardare: lo si può riscrivere dopo.
      unawaited(claim(code));
    }
  }

  void _refused(ErrorCode reason) {
    final pc = state.pc;
    if (reason == ErrorCode.removed && pc != null) {
      _store.setToken(pc.serverId, null);
    }
    _giveUp(switch (reason) {
      ErrorCode.removed => LinkProblem.removed,
      ErrorCode.version => LinkProblem.version,
      ErrorCode.full => LinkProblem.full,
      _ => LinkProblem.unreachable,
    });
  }

  void _giveUp(LinkProblem problem) {
    final pc = state.pc;
    _stop();
    _store.pc = null;
    state = LinkState(problem: problem, pc: pc);
  }

  /// Il PC può aver cambiato indirizzo: lo si riconosce dall'id.
  void _searchLater() {
    _patience?.cancel();
    _patience = Timer(beforeSearch, () {
      final pc = state.pc;
      if (state.phase != LinkPhase.lost || pc == null || pc.serverId.isEmpty) {
        return;
      }
      _search ??= ref.read(finderProvider).find().listen((found) {
        final pc = state.pc;
        if (state.phase != LinkPhase.lost || pc == null) return;
        for (final other in found) {
          if (other.serverId != pc.serverId) continue;
          if (other.host == pc.host && other.port == pc.port) {
            retryNow();
          } else {
            final moved = pc.at(other.host, other.port);
            state = state.copyWith(pc: moved);
            unawaited(_open(moved));
          }
          return;
        }
      });
    });
  }

  /// Non si aspetta che il collegamento vecchio si chiuda: se il Wi-Fi è
  /// caduto può volerci parecchio.
  void _close() {
    unawaited(_events?.cancel());
    unawaited(_client?.close());
    _events = null;
    _client = null;
  }

  void _stop() {
    _turn++;
    _patience?.cancel();
    unawaited(_search?.cancel());
    _search = null;
    _close();
  }
}

/// `phone` o `tablet`, secondo lo schermo. Si imposta in `main`.
final formProvider = Provider((ref) => 'phone');
