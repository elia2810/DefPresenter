import 'dart:async';

import 'package:web_socket_channel/io.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import 'messages.dart';

/// Il collegamento con il PC. Si ricollega da solo.
///
/// Se cade, chi ascolta lascia a schermo l'ultimo stato: quando torna arriva
/// quello attuale con un nuovo [Welcome].
class PresenterClient {
  PresenterClient(
    this.address, {
    required this._hello,
    this.firstWait = const Duration(milliseconds: 200),
    this.longestWait = const Duration(seconds: 5),
    this.answerTimeout = const Duration(seconds: 5),
  });

  /// L'indirizzo di un PC nella rete locale.
  static Uri addressOf(String host, int port) =>
      Uri(scheme: 'ws', host: host, port: port, path: '/ws');

  final Uri address;
  Hello _hello;

  /// Quanto aspettare prima di riprovare. Raddoppia a ogni tentativo fallito,
  /// fino a [longestWait].
  final Duration firstWait;
  final Duration longestWait;
  final Duration answerTimeout;

  final _events = StreamController<ClientEvent>();
  final _waiting = <int, Completer<Object?>>{};
  WebSocketChannel? _channel;
  Completer<void>? _pause;
  int _lastId = 0;
  bool _mirroring = false;
  bool _started = false;
  bool _closed = false;

  /// Tutto ciò che succede. Si può ascoltare una volta sola: il collegamento
  /// comincia da lì e finisce con [close] o con [ConnectionRefused].
  Stream<ClientEvent> get events {
    if (!_started) {
      _started = true;
      _events.onListen = () => unawaited(_run());
      _events.onCancel = close;
    }
    return _events.stream;
  }

  /// Solo lo stato in proiezione, per chi deve soltanto mostrarlo.
  Stream<LiveState> get states => events.expand(
    (event) => switch (event) {
      Connected(:final welcome) => [welcome.state],
      StateReceived(:final state) => [state],
      _ => const [],
    },
  );

  /// Dice al PC se questo dispositivo sta facendo da specchio. Vale anche dopo una
  /// caduta.
  set mirroring(bool on) {
    if (_mirroring == on) return;
    _mirroring = on;
    _channel?.sink.add(Hello.mirroring(on: on));
  }

  /// Manda una richiesta e aspetta la risposta. Se non ha effetto lancia
  /// [RequestFailed].
  Future<Object?> send(Request request) {
    final channel = _channel;
    if (channel == null) {
      return Future.error(const RequestFailed(ErrorCode.disconnected));
    }
    final id = ++_lastId;
    final answer = _waiting[id] = Completer();
    channel.sink.add(request.toJson(id));
    return answer.future.timeout(
      answerTimeout,
      onTimeout: () {
        _waiting.remove(id);
        throw const RequestFailed(ErrorCode.disconnected);
      },
    );
  }

  /// Chiede il permesso di comandare. Il token arriva con [RoleReceived].
  Future<void> claimControl(String code) => send(Request.claimControl(code));

  Future<List<SongInfo>> songs(String text) async =>
      SongInfo.list(await send(Request.songs(text)));

  Future<SongText> song(int id) async =>
      SongText.parse(await send(Request.song(id)));

  Future<List<BibleInfo>> bibles() async =>
      BibleInfo.list(await send(Request.bibles()));

  Future<List<BookInfo>> books([int? bibleId]) async =>
      BookInfo.list(await send(Request.books(bibleId)));

  Future<ChapterText> chapter(int bookId, int chapter) async =>
      ChapterText.parse(await send(Request.chapter(bookId, chapter)));

  /// Riprova subito, per esempio quando torna il Wi-Fi o si riapre l'app.
  void retryNow() {
    final pause = _pause;
    if (pause != null && !pause.isCompleted) pause.complete();
  }

  Future<void> close() async {
    if (_closed) return;
    _closed = true;
    retryNow();
    await _channel?.sink.close();
    if (!_events.isClosed) unawaited(_events.close());
  }

  Future<void> _run() async {
    var wait = firstWait;
    while (!_closed) {
      try {
        if (await _connect()) wait = firstWait;
      } on ConnectionRefused catch (refused) {
        _events.add(ClientRefused(refused.reason));
        return close();
      }
      if (_closed) return;
      _pause = Completer();
      await _pause!.future.timeout(wait, onTimeout: () {});
      wait = wait * 2 < longestWait ? wait * 2 : longestWait;
    }
  }

  /// Un collegamento, dall'inizio alla fine. Vero se il PC ha risposto.
  Future<bool> _connect() async {
    var welcomed = false;
    WebSocketChannel? channel;
    try {
      channel = IOWebSocketChannel.connect(
        address,
        connectTimeout: const Duration(seconds: 5),
        // Senza risposta si considera caduto, per esempio se va via il Wi-Fi.
        pingInterval: const Duration(seconds: 5),
      );
      await channel.ready;
      if (_closed) return welcomed;
      channel.sink.add(_hello.toJson());
      await for (final data in channel.stream) {
        if (_closed) break;
        switch (data is String ? ServerMessage.parse(data) : null) {
          case final Welcome welcome:
            welcomed = true;
            _channel = channel;
            if (_mirroring) channel.sink.add(Hello.mirroring(on: true));
            _events.add(Connected(welcome));
          case StateChanged(:final state):
            _events.add(StateReceived(state));
          case RoleChanged(:final role, :final token):
            _hello = _hello.withToken(token);
            _events.add(RoleReceived(role, token));
          case LibraryChanged():
            _events.add(const LibraryRefreshed());
          case Result(
            :final id,
            :final data,
            :final error,
            :final attemptsLeft,
          ):
            final answer = _waiting.remove(id);
            if (error == null) {
              answer?.complete(data);
            } else {
              answer?.completeError(
                RequestFailed(error, attemptsLeft: attemptsLeft),
              );
            }
          case Refused(:final reason):
            throw ConnectionRefused(reason);
          case null:
            break;
        }
      }
    } on ConnectionRefused {
      rethrow;
    } on Object {
      // Il PC non risponde, o il collegamento è caduto: si riprova.
    } finally {
      _channel = null;
      unawaited(channel?.sink.close().catchError((_) {}));
      final waiting = [..._waiting.values];
      _waiting.clear();
      for (final answer in waiting) {
        answer.completeError(const RequestFailed(ErrorCode.disconnected));
      }
      if (welcomed && !_closed) _events.add(const Disconnected());
    }
    return welcomed;
  }
}

/// Cosa è successo nel collegamento.
sealed class ClientEvent {
  const ClientEvent();
}

/// Il PC ha risposto, la prima volta o dopo una caduta.
class Connected extends ClientEvent {
  const Connected(this.welcome);

  final Welcome welcome;
}

class StateReceived extends ClientEvent {
  const StateReceived(this.state);

  final LiveState state;
}

/// Il permesso è cambiato. [token] va conservato e ripresentato in [Hello]; se
/// manca, quello vecchio non vale più.
class RoleReceived extends ClientEvent {
  const RoleReceived(this.role, this.token);

  final Role role;
  final String? token;
}

/// Sul PC sono cambiati canti o Bibbie: gli elenchi vanno richiesti.
class LibraryRefreshed extends ClientEvent {
  const LibraryRefreshed();
}

/// Il collegamento è caduto. Si sta già riprovando.
class Disconnected extends ClientEvent {
  const Disconnected();
}

/// Il PC non accetta questo client: è l'ultimo evento, riprovare non serve.
class ClientRefused extends ClientEvent {
  const ClientRefused(this.reason);

  final ErrorCode reason;
}

/// Una richiesta non ha avuto effetto.
class RequestFailed implements Exception {
  const RequestFailed(this.reason, {this.attemptsLeft});

  final ErrorCode reason;

  /// Dopo un codice sbagliato, quanti se ne possono ancora provare.
  final int? attemptsLeft;

  @override
  String toString() => 'Richiesta senza effetto: ${reason.name}';
}

/// Serve solo a uscire dal ciclo di lettura.
class ConnectionRefused implements Exception {
  const ConnectionRefused(this.reason);

  final ErrorCode reason;
}
