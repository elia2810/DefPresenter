import 'dart:async';

import 'package:web_socket_channel/web_socket_channel.dart';

import 'messages.dart';

/// Segue lo stato in proiezione e si ricollega da solo.
///
/// Se il collegamento cade non manda nulla: chi ascolta lascia a schermo
/// l'ultimo stato. Quando torna, riceve quello attuale.
class PresenterClient {
  PresenterClient(
    this.address, {
    required this.hello,
    this.firstWait = const Duration(milliseconds: 200),
    this.longestWait = const Duration(seconds: 5),
  });

  /// Per esempio `ws://127.0.0.1:47470/ws`.
  final Uri address;
  final Hello hello;

  /// Quanto aspettare prima di riprovare. Raddoppia a ogni tentativo fallito,
  /// fino a [longestWait].
  final Duration firstWait;
  final Duration longestWait;

  WebSocketChannel? _channel;
  bool _closed = false;

  /// Si può ascoltare una volta sola. Finisce con [close], oppure se il PC
  /// rifiuta il collegamento: in quel caso c'è l'errore [ConnectionRefused].
  late final Stream<LiveState> states = _follow();

  Stream<LiveState> _follow() async* {
    var wait = firstWait;
    while (!_closed) {
      try {
        final channel = _channel = WebSocketChannel.connect(address);
        await channel.ready;
        channel.sink.add(hello.toJson());
        await for (final data in channel.stream) {
          switch (data is String ? ServerMessage.parse(data) : null) {
            case Welcome(:final state) || StateChanged(:final state):
              wait = firstWait;
              yield state;
            case Refused(:final reason):
              await channel.sink.close();
              throw ConnectionRefused(reason);
            case CommandResult() || null:
              break;
          }
        }
      } on ConnectionRefused {
        rethrow;
      } on Object {
        // Il PC non risponde, o il collegamento è caduto: si riprova.
      }
      if (_closed) return;
      await Future<void>.delayed(wait);
      wait = wait * 2 < longestWait ? wait * 2 : longestWait;
    }
  }

  Future<void> close() async {
    _closed = true;
    await _channel?.sink.close();
  }
}

/// Riprovare non serve: il PC non accetta questo client.
class ConnectionRefused implements Exception {
  const ConnectionRefused(this.reason);

  /// Il codice nel messaggio, per esempio `version`.
  final String reason;

  @override
  String toString() => 'Il PC non accetta il collegamento: $reason';
}
