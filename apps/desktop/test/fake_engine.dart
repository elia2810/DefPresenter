import 'dart:async';
import 'dart:typed_data';

import 'package:defpresenter_desktop/src/engine/engine.dart';

const _lines = [
  'Qui va la prima riga della strofa,',
  'poi una seconda riga un poco più lunga,',
  'una terza riga breve,',
  'e la quarta chiude il pensiero.',
];

SlideData _slide(String label, int from) => SlideData(
  label: label,
  text: [for (var i = 0; i < 4; i++) _lines[(from + i) % 4]].join('\n'),
);

/// Un motore in memoria, con le stesse risposte di quello vero.
class FakeEngine implements Engine {
  FakeEngine({List<SongDetails>? songs, List<FakeBible>? bibles})
    : _songs = songs ?? sampleSongs,
      _bibles = bibles ?? sampleBibles;

  static final sampleSongs = [
    for (final (i, (title, author)) in const [
      ('Canto breve', 'Quarto autore'),
      ('Canto con un titolo lungo per provare lo spazio', 'Terzo autore'),
      ('Canto della sera', 'Autore di esempio'),
      ('Canto di apertura', 'Tradizionale'),
      ('Canto di esempio', 'Autore di esempio'),
      ('Canto di lode', 'Secondo autore'),
      ('Canto di Natale', 'Tradizionale'),
      ('Inno di esempio', ''),
    ].indexed)
      SongDetails(
        id: i + 1,
        title: title,
        author: author,
        slides: [
          _slide('Strofa 1', 0),
          _slide('Ritornello', 2),
          _slide('Strofa 2', 1),
          _slide('Ritornello', 2),
          _slide('Strofa 3', 3),
        ],
      ),
  ];

  static final sampleBibles = [
    FakeBible(1, 'Bibbia di esempio', 'ESE', fakeBooks(1000)),
    FakeBible(2, 'Nuovo Testamento di prova', 'NTP', [
      ...fakeBooks(2000).skip(39),
    ]),
  ];

  final List<SongDetails> _songs;
  final List<FakeBible> _bibles;
  int _active = 1;
  final saved = <String, String>{};

  ProjectionState state = const ProjectionState(rev: 0, black: false);
  final _changes = StreamController<ProjectionState>.broadcast();

  /// I comandi arrivati, per controllare che i tasti ne mandino uno solo.
  final commands = <String>[];

  @override
  Stream<ProjectionState> states() async* {
    yield state;
    yield* _changes.stream;
  }

  @override
  Future<List<SongItem>> searchSongs(String query) async => [
    for (final s in _songs)
      if (s.title.toLowerCase().contains(query.trim().toLowerCase()))
        SongItem(id: s.id, title: s.title, author: s.author),
  ];

  @override
  Future<SongDetails?> song(int id) async =>
      _songs.where((s) => s.id == id).firstOrNull;

  @override
  Future<List<BibleItem>> bibles() async => [for (final b in _bibles) b.item];

  @override
  Future<BibleItem?> activeBible() async =>
      _bibles.where((b) => b.id == _active).firstOrNull?.item;

  @override
  Future<void> setActiveBible(int id) async => _active = id;

  @override
  Future<List<BookItem>> books(int bibleId) async =>
      _bibles.firstWhere((b) => b.id == bibleId).books;

  @override
  Future<Set<int>> matchingBooks(int bibleId, String query) async => {
    for (final b in await books(bibleId))
      if (b.name.toLowerCase().contains(query.toLowerCase()) ||
          b.abbreviation.toLowerCase().startsWith(query.toLowerCase()))
        b.id,
  };

  @override
  Future<ChapterDetails?> chapter(int bookId, int number) async {
    final book = _bibles
        .expand((b) => b.books)
        .where((b) => b.id == bookId && b.chapters.contains(number))
        .firstOrNull;
    if (book == null) return null;
    return ChapterDetails(
      bookId: bookId,
      number: number,
      title: '${book.name} $number',
      slides: [
        for (var v = 1; v <= 30; v++)
          SlideData(
            label: 'Versetto $v',
            text: 'Qui comparirà il testo di ${book.name} $number:$v.',
            reference: '${book.name} $number:$v',
          ),
      ],
    );
  }

  @override
  Future<Map<String, String>> settings() async => saved;

  @override
  Future<void> setSetting(String key, String value) async => saved[key] = value;

  CommandOutcome _set({LiveContent? live, bool black = false}) {
    state = ProjectionState(rev: state.rev + 1, black: black, live: live);
    _changes.add(state);
    return CommandOutcome.done;
  }

  LiveContent _at(LiveContent live, int index) => LiveContent(
    songId: live.songId,
    bookId: live.bookId,
    chapter: live.chapter,
    title: live.title,
    subtitle: live.subtitle,
    slides: live.slides,
    index: index,
  );

  @override
  Future<CommandOutcome> showSong(int songId, int index) async {
    commands.add('song $songId $index');
    final s = (await song(songId))!;
    return _set(
      live: LiveContent(
        songId: songId,
        title: s.title,
        subtitle: s.author,
        slides: s.slides,
        index: index,
      ),
    );
  }

  @override
  Future<CommandOutcome> showChapter(int bookId, int chapter, int index) async {
    commands.add('chapter $bookId $chapter $index');
    final c = (await this.chapter(bookId, chapter))!;
    return _set(
      live: LiveContent(
        bookId: bookId,
        chapter: chapter,
        title: c.title,
        subtitle: '',
        slides: c.slides,
        index: index,
      ),
    );
  }

  @override
  Future<CommandOutcome> next(int rev) async => _move('next', 1, rev);

  @override
  Future<CommandOutcome> previous(int rev) async => _move('previous', -1, rev);

  CommandOutcome _move(String name, int step, int rev) {
    commands.add(name);
    final live = state.live;
    if (rev != state.rev) return CommandOutcome.stale;
    if (live == null) return CommandOutcome.nothingLive;
    final index = live.index + step;
    if (index < 0) return CommandOutcome.atStart;
    if (index >= live.slides.length) return CommandOutcome.atEnd;
    return _set(live: _at(live, index));
  }

  @override
  Future<CommandOutcome> setBlack(bool black) async {
    commands.add('black $black');
    return _set(live: state.live, black: black);
  }

  @override
  Future<CommandOutcome> clear() async {
    commands.add('clear');
    return _set();
  }
}

class FakeBible {
  const FakeBible(this.id, this.name, this.abbreviation, this.books);

  final int id;
  final String name;
  final String abbreviation;
  final List<BookItem> books;

  BibleItem get item => BibleItem(
    id: id,
    name: name,
    abbreviation: abbreviation,
    language: 'it',
    bookCount: books.length,
  );
}

/// I 66 libri, con gli id a partire da [firstId].
List<BookItem> fakeBooks(int firstId) {
  const groups = [
    (BookGroupKind.pentateuch, 'Gen Es Lev Num Dt'),
    (BookGroupKind.history, 'Gs Gdc Rt 1Sam 2Sam 1Re 2Re 1Cr 2Cr Esd Ne Est'),
    (BookGroupKind.poetry, 'Gb Sal Pr Ec Ct'),
    (BookGroupKind.majorProphets, 'Is Ger Lam Ez Dan'),
    (BookGroupKind.minorProphets, 'Os Gl Am Abd Gio Mi Na Ab Sof Ag Zc Mal'),
    (BookGroupKind.gospelsAndActs, 'Mt Mc Lc Gv At'),
    (BookGroupKind.paul, 'Rm 1Cor 2Cor Gal Ef Fil Col 1Ts 2Ts 1Tm 2Tm Tt Fm'),
    (BookGroupKind.otherLetters, 'Eb Gc 1Pt 2Pt 1Gv 2Gv 3Gv Gd Ap'),
  ];
  const names = {
    'Gen': 'Genesi',
    'Sal': 'Salmi',
    'Gv': 'Giovanni',
    'Gd': 'Giuda',
  };
  final books = <BookItem>[];
  for (final (group, abbreviations) in groups) {
    for (final a in abbreviations.split(' ')) {
      final chapters = switch (a) {
        'Sal' => 150,
        'Gen' => 50,
        'Gv' => 21,
        _ => 5,
      };
      books.add(
        BookItem(
          id: firstId + books.length,
          code: a.toUpperCase(),
          name: names[a] ?? 'Libro $a',
          abbreviation: a,
          group: group,
          chapters: Int32List.fromList([
            for (var c = 1; c <= (a == 'Gd' ? 1 : chapters); c++) c,
          ]),
        ),
      );
    }
  }
  return books;
}
