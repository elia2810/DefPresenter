import 'dart:convert';
import 'dart:io';

import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:test/test.dart';

/// Gli stessi esempi dei test in Rust.
String fixture(String name) =>
    File('../../fixtures/protocol/$name.json').readAsStringSync();

void main() {
  LiveState state(String name) =>
      (ServerMessage.parse(fixture(name))! as StateChanged).state;

  test('hello', () {
    const hello = Hello(
      deviceId: 'proiettore',
      name: 'Proiettore',
      form: 'projector',
    );
    expect(jsonDecode(hello.toJson()), jsonDecode(fixture('hello')));
  });

  test('un canto in proiezione', () {
    final song = state('state_song');
    expect((song.rev, song.black), (42, false));
    expect(song.live!.kind, LiveKind.song);
    expect(song.live!.title, 'Canto di esempio');
    expect(song.visible!.text, 'Una riga con gli accenti: perché, città.');
    expect(song.live!.next, isNull);
  });

  test('un versetto ha il riferimento', () {
    final chapter = state('state_chapter');
    expect(chapter.live!.kind, LiveKind.chapter);
    expect(chapter.visible!.reference, 'Giovanni 3:1');
  });

  test('schermo nero, niente in proiezione, canto eliminato', () {
    expect(state('state_black').visible, isNull);
    expect(state('state_black').live, isNotNull);
    expect(state('state_empty').visible, isNull);
    expect(state('state_deleted').live!.kind, isNull);
    expect(state('state_deleted').visible, isNotNull);
  });

  test('risposte del PC', () {
    final welcome = ServerMessage.parse(fixture('welcome'))! as Welcome;
    expect(welcome.state.live, isNull);
    final result =
        ServerMessage.parse(fixture('result_forbidden'))! as CommandResult;
    expect((result.id, result.ok, result.error), (2, false, 'forbidden'));
    final version = ServerMessage.parse(fixture('error_version'))! as Refused;
    expect(version.wrongVersion, isTrue);
    final hello =
        ServerMessage.parse(fixture('error_hello_expected'))! as Refused;
    expect(hello.wrongVersion, isFalse);
  });

  test('ciò che non si capisce si ignora', () {
    for (final text in [
      '',
      'testo',
      '[]',
      '{}',
      '{"type":"novità"}',
      '{"type":"state","rev":"uno"}',
      '{"type":"state","rev":1,"black":false,"live":{}}',
    ]) {
      expect(ServerMessage.parse(text), isNull, reason: text);
    }
  });
}
