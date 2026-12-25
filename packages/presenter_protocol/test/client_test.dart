import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:test/test.dart';

const hello = Hello(deviceId: 'prova', name: 'Prova', form: 'phone');

/// Un PC finto, che si può spegnere e riaccendere sulla stessa porta.
class FakePc {
  FakePc(this._server) {
    _server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      sockets.add(socket);
      socket.listen((data) {
        final message = jsonDecode(data as String) as Json;
        received.add(message);
        final answer = this.answer(message);
        if (answer != null) socket.add(jsonEncode(answer));
      });
    });
  }

  static Future<FakePc> start([int port = 0]) async =>
      FakePc(await HttpServer.bind(InternetAddress.loopbackIPv4, port));

  final HttpServer _server;
  final sockets = <WebSocket>[];
  final received = <Json>[];
  late Object? Function(Json message) answer = (message) =>
      message['type'] == 'hello'
      ? {
          'type': 'welcome',
          'v': 1,
          'server_id': 'x',
          'name': 'PC',
          'role': message['token'] == null ? 'viewer' : 'controller',
          'state': _state(1),
        }
      : null;

  int get port => _server.port;

  static Json _state(int rev) => {
    'type': 'state',
    'rev': rev,
    'black': false,
    'live': null,
  };

  void send(Json message) => sockets.last.add(jsonEncode(message));
  void sendState(int rev) => send(_state(rev));

  Future<void> stop() async {
    for (final socket in sockets) {
      await socket.close();
    }
    await _server.close(force: true);
  }
}

void main() {
  PresenterClient connect(int port) => PresenterClient(
    PresenterClient.addressOf('127.0.0.1', port),
    hello: hello,
    firstWait: const Duration(milliseconds: 20),
    answerTimeout: const Duration(milliseconds: 300),
  );

  /// Gli eventi uno alla volta.
  Future<T> Function<T extends ClientEvent>() reader(PresenterClient client) {
    final events = StreamIterator(client.events);
    return <T extends ClientEvent>() async {
      expect(await events.moveNext().timeout(const Duration(seconds: 5)), true);
      expect(events.current, isA<T>());
      return events.current as T;
    };
  }

  test('si presenta, segue i cambi e si ricollega da solo', () async {
    var pc = await FakePc.start();
    final port = pc.port;
    final client = connect(port);
    final next = reader(client);
    expect((await next<Connected>()).welcome.state.rev, 1);
    expect(pc.received.single['device_id'], 'prova');
    pc.sendState(2);
    expect((await next<StateReceived>()).state.rev, 2);

    // Il PC si spegne e torna più tardi.
    await pc.stop();
    await next<Disconnected>();
    await expectLater(client.songs(''), throwsA(isA<RequestFailed>()));
    await Future<void>.delayed(const Duration(milliseconds: 150));
    pc = await FakePc.start(port);
    client.retryNow();
    expect((await next<Connected>()).welcome.state.rev, 1);
    pc.sendState(7);
    expect((await next<StateReceived>()).state.rev, 7);
    await client.close();
    await pc.stop();
  });

  test('ogni risposta torna a chi ha chiesto', () async {
    final pc = await FakePc.start();
    final welcome = pc.answer;
    pc.answer = (message) => switch (message['what'] ?? message['action']) {
      'songs' => {
        'type': 'result',
        'id': message['id'],
        'ok': true,
        'data': [
          {'id': 1, 'title': message['text'], 'author': ''},
        ],
      },
      'next' => {
        'type': 'result',
        'id': message['id'],
        'ok': false,
        'error': 'at_end',
      },
      'clear' => null,
      _ => welcome(message),
    };
    final client = connect(pc.port);
    await reader(client)<Connected>();
    final found = await Future.wait([client.songs('uno'), client.songs('due')]);
    expect([for (final f in found) f.single.title], ['uno', 'due']);
    Matcher fails(ErrorCode reason) =>
        throwsA(isA<RequestFailed>().having((e) => e.reason, 'motivo', reason));
    await expectLater(client.send(Request.next(1)), fails(ErrorCode.atEnd));
    // Il PC non risponde.
    await expectLater(
      client.send(Request.clear()),
      fails(ErrorCode.disconnected),
    );
    await client.close();
    await pc.stop();
  });

  test('conserva il token per le volte dopo', () async {
    final pc = await FakePc.start();
    final client = connect(pc.port);
    final next = reader(client);
    expect((await next<Connected>()).welcome.role, Role.viewer);
    pc.send({'type': 'role', 'role': 'controller', 'token': 'segreto'});
    expect((await next<RoleReceived>()).token, 'segreto');
    await pc.sockets.last.close();
    await next<Disconnected>();
    expect((await next<Connected>()).welcome.role, Role.controller);
    // Tolto dal PC, non si ripresenta più.
    pc.send({'type': 'role', 'role': 'viewer'});
    await next<RoleReceived>();
    await pc.sockets.last.close();
    await next<Disconnected>();
    expect((await next<Connected>()).welcome.role, Role.viewer);
    await client.close();
    await pc.stop();
  });

  test('se il PC rifiuta non insiste', () async {
    final pc = await FakePc.start();
    pc.answer = (_) => {'type': 'error', 'error': 'removed', 'v': 1};
    final events = await connect(pc.port).events.toList();
    expect((events.single as ClientRefused).reason, ErrorCode.removed);
    await Future<void>.delayed(const Duration(milliseconds: 100));
    expect(pc.sockets, hasLength(1));
    await pc.stop();
  });

  test('chi mostra soltanto riceve solo lo stato', () async {
    final pc = await FakePc.start();
    final client = connect(pc.port);
    final states = StreamIterator(client.states);
    await states.moveNext();
    pc
      ..send({'type': 'role', 'role': 'viewer'})
      ..sendState(3);
    await states.moveNext();
    expect(states.current.rev, 3);
    await states.cancel();
    await pc.stop();
  });
}
