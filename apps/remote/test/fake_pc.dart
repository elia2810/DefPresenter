import 'dart:async';
import 'dart:io';

import 'package:defpresenter_remote/src/platform/finder.dart';
import 'package:defpresenter_remote/src/platform/phone.dart';
import 'package:presenter_protocol/presenter_protocol.dart';

const lines = [
  'Qui va la prima riga della strofa,',
  'poi una seconda riga un poco più lunga,',
  'una terza riga breve,',
  'e la quarta chiude il pensiero.',
  'Una quinta riga, se serve,',
  "e infine l'ultima riga.",
];

LiveSlide _slide(String label, int count, int from) => LiveSlide(
  label: label,
  text: [for (var i = 0; i < count; i++) lines[(from + i) % 6]].join('\n'),
);

/// Un PC in memoria, con le stesse risposte di quello vero.
class FakePc {
  FakePc({bool empty = false}) {
    if (!empty) {
      songs.addAll([
        for (final (i, (title, author)) in const [
          ('Canto di esempio', 'Autore di esempio'),
          ('Canto di apertura', 'Tradizionale'),
          ('Canto della sera', 'Autore di esempio'),
          ('Canto di Natale', 'Tradizionale'),
          ('Canto di lode', 'Secondo autore'),
          ('Canto con etichette libere', 'Terzo autore'),
          ('Inno di esempio', ''),
        ].indexed)
          SongText(
            id: i + 1,
            title: title,
            author: author,
            slides: [
              _slide('Strofa 1', 6, 0),
              _slide('Strofa 2', 6, 1),
              _slide('Strofa 3', 6, 2),
            ],
          ),
      ]);
      books.addAll(fakeBooks());
    }
  }

  final songs = <SongText>[];
  final books = <BookInfo>[];
  static const code = '482913';
  static const token = 'permesso';

  /// Vero se risponde. Spegnerlo fa cadere i collegamenti.
  bool on = true;

  /// Il token vale ancora.
  bool allows = false;
  ErrorCode? refuses;
  int attempts = 5;
  LiveState state = const LiveState(rev: 0, black: false);

  /// Tutti i telefoni che si sono presentati, in ordine.
  final clients = <FakeClient>[];
  final commands = <String>[];

  FakeClient connect(Uri address, Hello hello) {
    final client = FakeClient(this, address, hello);
    clients.add(client);
    return client;
  }

  void turnOff() {
    on = false;
    for (final client in clients) {
      client._drop();
    }
  }

  void turnOn() {
    on = true;
    clients.last._tryAgain();
  }

  void setState(LiveState next) {
    state = next;
    for (final client in clients) {
      if (client.connected) client._add(StateReceived(next));
    }
  }

  void showSong(int id, int index, {bool black = false}) {
    final song = songs.firstWhere((s) => s.id == id);
    setState(
      LiveState(
        rev: state.rev + 1,
        black: black,
        live: LiveItem(
          songId: id,
          title: song.title,
          subtitle: song.author,
          slides: song.slides,
          index: index,
        ),
      ),
    );
  }

  /// Dal PC si toglie il permesso.
  void revoke() {
    allows = false;
    clients.last._add(const RoleReceived(Role.viewer, null));
  }

  void changeLibrary() => clients.last._add(const LibraryRefreshed());
}

class FakeClient implements PresenterClient {
  FakeClient(this.pc, this.address, this.hello);

  final FakePc pc;
  @override
  final Uri address;
  Hello hello;
  bool connected = false;
  int retries = 0;

  /// Ha detto di fare da specchio.
  @override
  bool mirroring = false;
  final _events = StreamController<ClientEvent>();

  @override
  Stream<ClientEvent> get events {
    _events.onListen = _tryAgain;
    return _events.stream;
  }

  void _add(ClientEvent event) {
    if (!_events.isClosed) _events.add(event);
  }

  void _tryAgain() {
    if (!pc.on || _events.isClosed) return;
    if (pc.refuses case final reason?) {
      _add(ClientRefused(reason));
      return;
    }
    connected = true;
    final can = pc.allows && hello.token == FakePc.token;
    _add(
      Connected(
        Welcome(
          serverId: 'sala',
          name: 'PC sala',
          role: can ? Role.controller : Role.viewer,
          state: pc.state,
        ),
      ),
    );
  }

  void _drop() {
    if (!connected) return;
    connected = false;
    _add(const Disconnected());
  }

  @override
  void retryNow() => retries++;

  @override
  Future<void> close() async {
    connected = false;
    if (!_events.isClosed) unawaited(_events.close());
  }

  Never _fail(ErrorCode reason, {int? left}) =>
      throw RequestFailed(reason, attemptsLeft: left);

  @override
  Future<void> claimControl(String code) async {
    if (code != FakePc.code) {
      pc.attempts--;
      _fail(ErrorCode.wrongCode, left: pc.attempts);
    }
    pc.allows = true;
    hello = hello.withToken(FakePc.token);
    _add(const RoleReceived(Role.controller, FakePc.token));
  }

  @override
  Future<Object?> send(Request request) async {
    if (!pc.allows) _fail(ErrorCode.forbidden);
    final json = request.toJson(0);
    pc.commands.add(json);
    final live = pc.state.live;
    if (json.contains('"next"') || json.contains('"prev"')) {
      final index = live!.index + (json.contains('"next"') ? 1 : -1);
      if (index < 0) _fail(ErrorCode.atStart);
      if (index >= live.slides.length) _fail(ErrorCode.atEnd);
      _show(live, index);
    } else if (json.contains('"black"')) {
      pc.setState(
        LiveState(
          rev: pc.state.rev + 1,
          black: json.contains('true'),
          live: live,
        ),
      );
    } else if (json.contains('"clear"')) {
      pc.setState(LiveState(rev: pc.state.rev + 1, black: false));
    } else {
      int read(String key) =>
          int.parse(RegExp('"$key":(\\d+)').firstMatch(json)![1]!);
      if (json.contains('"song_id"')) {
        pc.showSong(read('song_id'), read('index'));
      } else {
        final text = await chapter(read('book_id'), read('chapter'));
        _show(
          LiveItem(
            bookId: text.bookId,
            chapter: text.chapter,
            title: text.title,
            subtitle: 'Bibbia di esempio',
            slides: text.slides,
            index: 0,
          ),
          read('index'),
        );
      }
    }
    return null;
  }

  void _show(LiveItem live, int index) => pc.setState(
    LiveState(
      rev: pc.state.rev + 1,
      black: false,
      live: LiveItem(
        songId: live.songId,
        bookId: live.bookId,
        chapter: live.chapter,
        title: live.title,
        subtitle: live.subtitle,
        slides: live.slides,
        index: index,
      ),
    ),
  );

  @override
  Future<List<SongInfo>> songs(String text) async => [
    for (final s in pc.songs)
      if (s.title.toLowerCase().contains(text.trim().toLowerCase()))
        SongInfo(id: s.id, title: s.title, author: s.author),
  ];

  @override
  Future<SongText> song(int id) async =>
      pc.songs.where((s) => s.id == id).firstOrNull ??
      _fail(ErrorCode.notFound);

  @override
  Future<List<BibleInfo>> bibles() async => [
    if (pc.books.isNotEmpty)
      const BibleInfo(
        id: 1,
        name: 'Bibbia di esempio',
        abbreviation: 'ESE',
        active: true,
      ),
  ];

  @override
  Future<List<BookInfo>> books([int? bibleId]) async => [...pc.books];

  @override
  Future<ChapterText> chapter(int bookId, int chapter) async {
    final book = pc.books.firstWhere((b) => b.id == bookId);
    return ChapterText(
      bookId: bookId,
      chapter: chapter,
      title: '${book.name} $chapter',
      slides: [
        for (var v = 1; v <= 30; v++)
          LiveSlide(
            label: 'Versetto $v',
            text: 'Qui comparirà il testo di ${book.name} $chapter:$v.',
            reference: '${book.name} $chapter:$v',
          ),
      ],
    );
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

List<BookInfo> fakeBooks() {
  const groups = [
    ('pentateuch', 'Gen Es Lev Num Dt'),
    ('history', 'Gs Gdc Rt 1Sam 2Sam 1Re 2Re 1Cr 2Cr Esd Ne Est'),
    ('poetry', 'Gb Sal Pr Ec Ct'),
    ('major_prophets', 'Is Ger Lam Ez Dan'),
    ('minor_prophets', 'Os Gl Am Abd Gio Mi Na Ab Sof Ag Zc Mal'),
    ('gospels_and_acts', 'Mt Mc Lc Gv At'),
    ('paul', 'Rm 1Cor 2Cor Gal Ef Fil Col 1Ts 2Ts 1Tm 2Tm Tt Fm'),
    ('other_letters', 'Eb Gc 1Pt 2Pt 1Gv 2Gv 3Gv Gd Ap'),
    (null, 'Xyz'),
  ];
  const names = {
    'Gen': 'Genesi',
    'Gv': 'Giovanni',
    'Gs': 'Giosuè',
    'Gd': 'Giuda',
  };
  final books = <BookInfo>[];
  for (final (group, abbreviations) in groups) {
    for (final a in abbreviations.split(' ')) {
      books.add(
        BookInfo(
          id: books.length + 1,
          code: a.toUpperCase(),
          name: names[a] ?? 'Libro $a',
          abbreviation: a,
          group: group,
          chapters: [
            for (
              var c = 1;
              c <=
                  (a == 'Gd'
                      ? 1
                      : a == 'Gv'
                      ? 21
                      : 5);
              c++
            )
              c,
          ],
        ),
      );
    }
  }
  return books;
}

/// Un telefono senza Android intorno.
class FakePhone implements Phone {
  FakePhone({this.localNetwork = true});

  bool localNetwork;

  /// Cosa risponde l'utente alla domanda di Android.
  bool answer = true;
  int asked = 0;
  bool screenOn = false;
  int settingsOpened = 0;

  @override
  Future<String> name() async => 'Telefono di prova';

  @override
  Future<void> keepScreenOn(bool on) async => screenOn = on;

  @override
  Future<bool> hasLocalNetwork() async => localNetwork;

  @override
  Future<bool> askLocalNetwork() async {
    asked++;
    return localNetwork = answer;
  }

  @override
  Future<void> openAppSettings() async => settingsOpened++;

  /// Una cartella che non c'è: gli sfondi non sono mai già arrivati.
  @override
  Future<Directory> mediaFolder() async => Directory('sfondi-di-prova');

  /// Gli aggiornamenti consegnati ad Android.
  final installed = <String>[];

  @override
  Future<Directory> updateFolder() async => Directory('aggiornamenti');

  @override
  Future<void> installUpdate(File file) async => installed.add(file.path);
}

class FakeFinder implements PcFinder {
  final _found = StreamController<List<FoundPc>>.broadcast();
  List<FoundPc> last = const [
    FoundPc(
      name: 'PC sala',
      host: '192.168.1.20',
      port: 47470,
      serverId: 'sala',
    ),
  ];
  int searches = 0;

  @override
  Stream<List<FoundPc>> find() async* {
    searches++;
    yield last;
    yield* _found.stream;
  }
}
