import 'dart:convert';
import 'dart:io';

import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:test/test.dart';

/// Gli stessi esempi dei test in Rust.
String fixture(String name) =>
    File('../../fixtures/protocol/$name.json').readAsStringSync();

void main() {
  final token = '0123456789abcdef' * 4;

  LiveState state(String name) =>
      (ServerMessage.parse(fixture(name))! as StateChanged).state;

  Result result(String name) => ServerMessage.parse(fixture(name))! as Result;

  test('ciò che manda il client', () {
    expect(
      jsonDecode(
        const Hello(
          deviceId: 'proiettore',
          name: 'Proiettore',
          form: 'projector',
        ).toJson(),
      ),
      jsonDecode(fixture('hello_projector')),
    );
    expect(
      jsonDecode(
        const Hello(
          deviceId: 'proiettore',
          name: 'Proiettore',
          form: 'projector',
          output: 'tv-2',
        ).toJson(),
      ),
      jsonDecode(fixture('hello_output')),
    );
    expect(
      jsonDecode(Hello.mirroring(on: true)),
      jsonDecode(fixture('mirroring')),
    );
    const phone = Hello(
      deviceId: 'telefono-1',
      name: 'Telefono regia',
      form: 'phone',
    );
    expect(
      jsonDecode(phone.withToken(token).toJson()),
      jsonDecode(fixture('hello_phone')),
    );
    for (final (name, id, request) in [
      ('claim_control', 1, Request.claimControl('482913')),
      ('command_next', 2, Request.next(41)),
      ('command_prev', 3, Request.previous(42)),
      ('command_show_song', 4, Request.showSong(12, 1)),
      ('command_show_chapter', 5, Request.showChapter(43, 3, 0)),
      ('command_goto', 6, Request.goTo(2)),
      ('command_black', 7, Request.black(on: true)),
      ('command_clear', 8, Request.clear()),
      ('query_songs', 9, Request.songs('esempio')),
      ('query_song', 10, Request.song(12)),
      ('query_bibles', 11, Request.bibles()),
      ('query_books', 12, Request.books(1)),
      ('query_chapter', 13, Request.chapter(43, 3)),
    ]) {
      expect(
        jsonDecode(request.toJson(id)),
        jsonDecode(fixture(name)),
        reason: name,
      );
    }
  });

  test('un canto in proiezione', () {
    final song = state('state_song');
    expect((song.rev, song.black), (42, false));
    expect((song.live!.songId, song.live!.bookId), (12, null));
    expect(song.live!.title, 'Canto di esempio');
    expect(song.visible!.text, 'Una riga con gli accenti: perché, città.');
    expect(song.live!.next, isNull);
  });

  test('un versetto ha il riferimento', () {
    expect(state('state_song').style, isNull);
    expect(state('state_song').media, isEmpty);
    expect(state('state_chapter').media, ['slide-12.mp4', 'slide-3.png']);
    expect(state('state_chapter').style!['font'], 'serif');
    expect(state('state_chapter').idle!['kind'], 'stars');
    expect(state('state_chapter').idle!['free'], isTrue);
    final live = state('state_chapter').live!;
    expect((live.songId, live.bookId, live.chapter), (null, 43, 3));
    expect(live.slide.reference, 'Giovanni 3:1');
  });

  test('schermo nero, niente in proiezione, canto eliminato', () {
    expect(state('state_black').visible, isNull);
    expect(state('state_black').live, isNotNull);
    expect(state('state_empty').visible, isNull);
    expect(state('state_deleted').live!.songId, isNull);
    expect(state('state_deleted').visible, isNotNull);
  });

  test('benvenuto, permessi e rifiuti', () {
    final welcome = ServerMessage.parse(fixture('welcome'))! as Welcome;
    expect((welcome.name, welcome.role), ('PC sala', Role.viewer));
    expect(welcome.serverId, 'a1b2c3d4e5f60718');
    expect(welcome.state.live, isNull);
    final given =
        ServerMessage.parse(fixture('role_controller'))! as RoleChanged;
    expect((given.role, given.token), (Role.controller, token));
    final taken = ServerMessage.parse(fixture('role_viewer'))! as RoleChanged;
    expect((taken.role, taken.token), (Role.viewer, null));
    for (final (name, reason) in [
      ('error_version', ErrorCode.version),
      ('error_hello_expected', ErrorCode.helloExpected),
      ('error_removed', ErrorCode.removed),
    ]) {
      final refused = ServerMessage.parse(fixture(name))! as Refused;
      expect(refused.reason, reason);
    }
  });

  test('risposte con i dati', () {
    expect(result('result_done').error, isNull);
    expect(result('result_stale').error, ErrorCode.stale);
    final wrong = result('result_wrong_code');
    expect((wrong.error, wrong.attemptsLeft), (ErrorCode.wrongCode, 4));
    expect(
      ServerMessage.parse(fixture('library_changed')),
      isA<LibraryChanged>(),
    );
    final songs = SongInfo.list(result('result_songs').data);
    expect([for (final s in songs) s.id], [12, 7]);
    final song = SongText.parse(result('result_song').data);
    expect(song.slides.last.label, 'Ritornello');
    final bible = BibleInfo.list(result('result_bibles').data).single;
    expect((bible.abbreviation, bible.active), ('ESE', true));
    final books = BookInfo.list(result('result_books').data);
    expect(books.first.group, 'gospels_and_acts');
    expect(books.first.chapters, [1, 2, 3]);
    expect((books.last.code, books.last.group), ('', null));
    final chapter = ChapterText.parse(result('result_chapter').data);
    expect(chapter.slides.single.reference, 'Giovanni 3:1');
  });

  test('il QR', () {
    final json = jsonDecode(fixture('pairing')) as Json;
    final link = PairingLink.parse(json['link'] as String)!;
    expect(link.host, json['host']);
    expect(link.port, json['port']);
    expect(link.serverId, json['server_id']);
    for (final text in [
      '',
      'https://example.com',
      'defpresenter://altro?h=1.2.3.4&p=1',
      'defpresenter://pair?p=47470',
      'defpresenter://pair?h=1.2.3.4&p=99999',
      'WIFI:S:Chiesa;T:WPA;P:segreto;;',
    ]) {
      expect(PairingLink.parse(text), isNull, reason: text);
    }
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
    final newer = ServerMessage.parse(
      '{"type":"result","id":1,"ok":false,"error":"nuovo"}',
    )!;
    expect((newer as Result).error, ErrorCode.internal);
  });
}
