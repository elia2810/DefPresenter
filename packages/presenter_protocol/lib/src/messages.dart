import 'dart:convert';

import 'package:meta/meta.dart';

/// Cresce quando un messaggio cambia in modo non compatibile.
const protocolVersion = 1;

typedef Json = Map<String, dynamic>;

/// Il primo messaggio di chi si collega.
@immutable
class Hello {
  const Hello({
    required this.deviceId,
    required this.name,
    required this.form,
    this.token,
    this.output,
  });

  final String deviceId;
  final String name;

  /// `phone`, `tablet` o `projector`.
  final String form;

  /// Ricevuto dal PC dopo il codice giusto.
  final String? token;

  /// Solo per le finestre del proiettore: quale output fanno vedere.
  final String? output;

  Hello withToken(String? token) => Hello(
    deviceId: deviceId,
    name: name,
    form: form,
    token: token,
    output: output,
  );

  String toJson() => jsonEncode({
    'type': 'hello',
    'v': protocolVersion,
    'device_id': deviceId,
    'name': name,
    'form': form,
    'token': ?token,
    'output': ?output,
  });

  /// Chi lo manda sta facendo da specchio, o ha smesso. Non ha risposta: arriva
  /// uno stato nuovo, con i temi scelti per lui.
  static String mirroring({required bool on}) =>
      jsonEncode({'type': 'mirroring', 'on': on});
}

/// Una richiesta che aspetta risposta.
@immutable
class Request {
  const Request._(this._fields);

  /// Il codice a sei cifre letto sul PC.
  Request.claimControl(String code)
    : this._({'type': 'claim_control', 'code': code});

  /// [rev] è lo stato che si vedeva quando si è premuto: se due persone vanno
  /// avanti insieme, si avanza di una slide sola.
  Request.next(int rev) : this._command('next', {'rev': rev});
  Request.previous(int rev) : this._command('prev', {'rev': rev});
  Request.goTo(int index) : this._command('goto', {'index': index});
  Request.black({required bool on}) : this._command('black', {'on': on});
  Request.clear() : this._command('clear', const {});

  Request.showSong(int songId, int index)
    : this._command('show', {
        'item': {'kind': 'song', 'song_id': songId},
        'index': index,
      });

  Request.showChapter(int bookId, int chapter, int index)
    : this._command('show', {
        'item': {'kind': 'chapter', 'book_id': bookId, 'chapter': chapter},
        'index': index,
      });

  Request.songs(String text) : this._query('songs', {'text': text});
  Request.song(int songId) : this._query('song', {'song_id': songId});
  Request.bibles() : this._query('bibles', const {});

  /// Senza [bibleId] vale la Bibbia in uso sul PC.
  Request.books([int? bibleId]) : this._query('books', {'bible_id': ?bibleId});

  Request.chapter(int bookId, int chapter)
    : this._query('chapter', {'book_id': bookId, 'chapter': chapter});

  Request._command(String action, Json fields)
    : this._({'type': 'command', 'action': action, ...fields});

  Request._query(String what, Json fields)
    : this._({'type': 'query', 'what': what, ...fields});

  final Json _fields;

  String toJson(int id) => jsonEncode({..._fields, 'id': id});
}

enum Role {
  /// Vede cosa è in proiezione e basta.
  viewer,

  /// Può comandare e cercare nella libreria.
  controller,
}

/// Perché una richiesta non ha avuto effetto, o il PC ha chiuso.
enum ErrorCode {
  version('version'),
  helloExpected('hello_expected'),
  removed('removed'),
  full('full'),
  forbidden('forbidden'),
  wrongCode('wrong_code'),
  tooManyAttempts('too_many_attempts'),
  stale('stale'),
  nothingLive('nothing_live'),
  atStart('at_start'),
  atEnd('at_end'),
  notFound('not_found'),
  badRequest('bad_request'),
  internal('internal'),

  /// Il collegamento è caduto prima della risposta. Non arriva mai dal PC.
  disconnected('');

  const ErrorCode(this._code);

  final String _code;

  /// Un codice di una versione più nuova vale come un problema generico.
  static ErrorCode _parse(String code) =>
      values.firstWhere((e) => e._code == code, orElse: () => internal);
}

/// Un messaggio del PC.
sealed class ServerMessage {
  const ServerMessage();

  /// `null` se il messaggio è di una versione più nuova o non si capisce: chi
  /// riceve lo ignora.
  static ServerMessage? parse(String text) {
    try {
      final json = jsonDecode(text) as Json;
      return switch (json['type']) {
        'welcome' => Welcome(
          serverId: json['server_id'] as String,
          name: json['name'] as String,
          role: _role(json['role']),
          state: LiveState._(json['state'] as Json),
        ),
        'state' => StateChanged(LiveState._(json)),
        'role' => RoleChanged(
          _role(json['role']),
          token: json['token'] as String?,
        ),
        'result' => Result(
          id: json['id'] as int,
          data: json['data'],
          error: json['ok'] as bool
              ? null
              : ErrorCode._parse(json['error'] as String),
          attemptsLeft: json['attempts_left'] as int?,
        ),
        'library_changed' => const LibraryChanged(),
        'error' => Refused(ErrorCode._parse(json['error'] as String)),
        _ => null,
      };
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  static Role _role(Object? name) =>
      name == 'controller' ? Role.controller : Role.viewer;
}

/// Risposta a [Hello], con lo stato attuale.
class Welcome extends ServerMessage {
  const Welcome({
    required this.serverId,
    required this.name,
    required this.role,
    required this.state,
  });

  /// Resta lo stesso anche se cambiano nome e indirizzo del PC.
  final String serverId;
  final String name;
  final Role role;
  final LiveState state;
}

/// Lo stato è cambiato. È sempre completo.
class StateChanged extends ServerMessage {
  const StateChanged(this.state);

  final LiveState state;
}

/// Il permesso è cambiato, per il codice giusto o perché lo ha deciso chi sta
/// al PC.
class RoleChanged extends ServerMessage {
  const RoleChanged(this.role, {this.token});

  final Role role;

  /// Da conservare: arriva una volta sola.
  final String? token;
}

/// La risposta a una richiesta.
class Result extends ServerMessage {
  const Result({required this.id, this.data, this.error, this.attemptsLeft});

  final int id;
  final Object? data;

  /// `null` se è andata bene.
  final ErrorCode? error;

  /// Dopo un codice sbagliato, quanti se ne possono ancora provare in questo
  /// minuto.
  final int? attemptsLeft;
}

/// Sul PC sono cambiati canti o Bibbie. Arriva solo a chi può cercare.
class LibraryChanged extends ServerMessage {
  const LibraryChanged();
}

/// Il PC non accetta il collegamento e lo chiude.
class Refused extends ServerMessage {
  const Refused(this.reason);

  final ErrorCode reason;
}

/// Cosa è in proiezione.
@immutable
class LiveState {
  const LiveState({
    required this.rev,
    required this.black,
    this.live,
    this.style,
    this.idle,
    this.media = const [],
  });

  factory LiveState._(Json json) => LiveState(
    rev: json['rev'] as int,
    black: json['black'] as bool,
    live: switch (json['live']) {
      final Json live => LiveItem._(live),
      _ => null,
    },
    style: _object(json['style']),
    idle: _object(json['idle']),
    media: switch (json['media']) {
      final List<dynamic> names => [
        for (final name in names)
          if (name is String) name,
      ],
      _ => const [],
    },
  );

  static Json? _object(Object? json) => json is Json ? json : null;

  /// Cresce a ogni cambio.
  final int rev;
  final bool black;
  final LiveItem? live;

  /// Lo stile di ciò che è in proiezione, e cosa mostrare quando non c'è niente.
  /// Li legge chi disegna. `null` se sono quelli soliti.
  final Json? style;
  final Json? idle;

  /// I file degli sfondi in uso sul PC. Si prendono da `/media/<nome>`.
  final List<String> media;

  /// La slide da mostrare: `null` se lo schermo deve restare nero.
  LiveSlide? get visible => black ? null : live?.slide;
}

@immutable
class LiveItem {
  const LiveItem({
    this.songId,
    this.bookId,
    this.chapter,
    required this.title,
    required this.subtitle,
    required this.slides,
    required this.index,
  });

  factory LiveItem._(Json json) => LiveItem(
    songId: json['song_id'] as int?,
    bookId: json['book_id'] as int?,
    chapter: json['chapter'] as int?,
    title: json['title'] as String,
    subtitle: json['subtitle'] as String,
    slides: _slides(json['slides']),
    index: json['index'] as int,
  );

  /// C'è [songId], oppure [bookId] con [chapter]. Nessuno dei due se nel
  /// frattempo è stato eliminato dalla libreria.
  final int? songId;
  final int? bookId;
  final int? chapter;
  final String title;
  final String subtitle;
  final List<LiveSlide> slides;
  final int index;

  LiveSlide get slide => slides[index];

  /// La slide "Dopo", se c'è.
  LiveSlide? get next => index + 1 < slides.length ? slides[index + 1] : null;
}

@immutable
class LiveSlide {
  const LiveSlide({required this.label, required this.text, this.reference});

  factory LiveSlide._(Json json) => LiveSlide(
    label: json['label'] as String,
    text: json['text'] as String,
    reference: json['reference'] as String?,
  );

  final String label;
  final String text;

  /// Per i versetti, per esempio "Giovanni 3:16".
  final String? reference;

  @override
  bool operator ==(Object other) =>
      other is LiveSlide &&
      other.label == label &&
      other.text == text &&
      other.reference == reference;

  @override
  int get hashCode => Object.hash(label, text, reference);
}

List<LiveSlide> _slides(Object? json) => [
  for (final slide in json! as List<dynamic>) LiveSlide._(slide as Json),
];

/// Una riga dell'elenco dei canti.
@immutable
class SongInfo {
  const SongInfo({required this.id, required this.title, required this.author});

  factory SongInfo._(Json json) => SongInfo(
    id: json['id'] as int,
    title: json['title'] as String,
    author: json['author'] as String,
  );

  static List<SongInfo> list(Object? data) => _list(data, SongInfo._);

  final int id;
  final String title;
  final String author;
}

@immutable
class SongText {
  const SongText({
    required this.id,
    required this.title,
    required this.author,
    required this.slides,
  });

  factory SongText.parse(Object? data) {
    final json = data! as Json;
    return SongText(
      id: json['id'] as int,
      title: json['title'] as String,
      author: json['author'] as String,
      slides: _slides(json['slides']),
    );
  }

  final int id;
  final String title;
  final String author;
  final List<LiveSlide> slides;
}

@immutable
class BibleInfo {
  const BibleInfo({
    required this.id,
    required this.name,
    required this.abbreviation,
    required this.active,
  });

  factory BibleInfo._(Json json) => BibleInfo(
    id: json['id'] as int,
    name: json['name'] as String,
    abbreviation: json['abbreviation'] as String,
    active: json['active'] as bool,
  );

  static List<BibleInfo> list(Object? data) => _list(data, BibleInfo._);

  final int id;
  final String name;
  final String abbreviation;

  /// È quella in uso sul PC.
  final bool active;
}

@immutable
class BookInfo {
  const BookInfo({
    required this.id,
    required this.code,
    required this.name,
    required this.abbreviation,
    required this.group,
    required this.chapters,
  });

  factory BookInfo._(Json json) => BookInfo(
    id: json['id'] as int,
    code: json['code'] as String,
    name: json['name'] as String,
    abbreviation: json['abbreviation'] as String,
    group: json['group'] as String?,
    chapters: (json['chapters'] as List<dynamic>).cast<int>(),
  );

  static List<BookInfo> list(Object? data) => _list(data, BookInfo._);

  final int id;

  /// Codice standard, vuoto se il libro non è stato riconosciuto.
  final String code;
  final String name;
  final String abbreviation;

  /// Il gruppo da cui viene il colore, per esempio `gospels_and_acts`.
  final String? group;
  final List<int> chapters;
}

@immutable
class ChapterText {
  const ChapterText({
    required this.bookId,
    required this.chapter,
    required this.title,
    required this.slides,
  });

  factory ChapterText.parse(Object? data) {
    final json = data! as Json;
    return ChapterText(
      bookId: json['book_id'] as int,
      chapter: json['chapter'] as int,
      title: json['title'] as String,
      slides: _slides(json['slides']),
    );
  }

  final int bookId;
  final int chapter;

  /// Per esempio "Giovanni 3".
  final String title;
  final List<LiveSlide> slides;
}

List<T> _list<T>(Object? data, T Function(Json json) read) => [
  for (final item in data! as List<dynamic>) read(item as Json),
];

/// L'indirizzo letto dal QR. Il codice per comandare non c'è mai.
@immutable
class PairingLink {
  const PairingLink({
    required this.host,
    required this.port,
    required this.serverId,
  });

  /// La porta solita. Se è occupata il PC passa alle successive.
  static const defaultPort = 47470;

  /// `null` se il QR non è di DefPresenter.
  static PairingLink? parse(String text) {
    final uri = Uri.tryParse(text.trim());
    if (uri == null || uri.scheme != 'defpresenter' || uri.host != 'pair') {
      return null;
    }
    final host = uri.queryParameters['h'] ?? '';
    final port = int.tryParse(uri.queryParameters['p'] ?? '') ?? 0;
    if (host.isEmpty || port < 1 || port > 65535) return null;
    return PairingLink(
      host: host,
      port: port,
      serverId: uri.queryParameters['id'] ?? '',
    );
  }

  final String host;
  final int port;
  final String serverId;
}
