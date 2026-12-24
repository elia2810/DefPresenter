import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:test/test.dart';

const hello = Hello(deviceId: 'prova', name: 'Prova', form: 'projector');

/// Un PC finto, che si può spegnere e riaccendere sulla stessa porta.
class FakePc {
  FakePc(this._server) {
    _server.listen((request) async {
      final socket = await WebSocketTransformer.upgrade(request);
      sockets.add(socket);
      socket.listen((data) {
        received.add(jsonDecode(data as String) as Map<String, dynamic>);
        socket.add(answer);
      });
    });
  }

  static Future<FakePc> start([int port = 0]) async =>
      FakePc(await HttpServer.bind(InternetAddress.loopbackIPv4, port));

  final HttpServer _server;
  final sockets = <WebSocket>[];
  final received = <Map<String, dynamic>>[];
  String answer =
      '{"type":"welcome","v":1,"role":"viewer","state":${_state(1)}}';

  int get port => _server.port;

  static String _state(int rev) =>
      '{"type":"state","rev":$rev,"black":false,"live":null}';

  void send(int rev) => sockets.last.add(_state(rev));

  Future<void> stop() async {
    for (final socket in sockets) {
      await socket.close();
    }
    await _server.close(force: true);
  }
}

void main() {
  PresenterClient connect(int port) => PresenterClient(
    Uri.parse('ws://127.0.0.1:$port/ws'),
    hello: hello,
    firstWait: const Duration(milliseconds: 20),
  );

  test('si presenta, segue i cambi e si ricollega da solo', () async {
    var pc = await FakePc.start();
    final port = pc.port;
    final client = connect(port);
    final states = StreamIterator(client.states);
    Future<int> next() async {
      expect(await states.moveNext().timeout(const Duration(seconds: 5)), true);
      return states.current.rev;
    }

    expect(await next(), 1);
    expect(pc.received.single['type'], 'hello');
    pc.send(2);
    expect(await next(), 2);

    // Il PC si spegne e torna più tardi.
    await pc.stop();
    final again = next();
    await Future<void>.delayed(const Duration(milliseconds: 200));
    pc = await FakePc.start(port);
    expect(await again, 1);
    pc.send(7);
    expect(await next(), 7);

    await client.close();
    expect(await states.moveNext(), isFalse);
    await pc.stop();
  });

  test('se il PC rifiuta non insiste', () async {
    final pc = await FakePc.start()
      ..answer = '{"type":"error","error":"version","v":2}';
    await expectLater(
      connect(pc.port).states,
      emitsInOrder([
        emitsError(
          isA<ConnectionRefused>().having((e) => e.reason, 'motivo', 'version'),
        ),
        emitsDone,
      ]),
    );
    expect(pc.sockets, hasLength(1));
    await pc.stop();
  });
}
