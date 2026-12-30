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
    : _songs = [...songs ?? sampleSongs],
      _bibles = [...bibles ?? sampleBibles];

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
        text: '[Strofa 1]\n${_lines.join('\n')}',
        categories: Int32List(0),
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

  /// Cosa troverà la prossima importazione.
  FakeImport? nextImport;

  /// Il prossimo comando sulla libreria fallisce con questo messaggio.
  String? failure;

  void _check() {
    final message = failure;
    failure = null;
    if (message != null) throw message;
  }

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

  /// Le categorie, e i canti di ognuna.
  final _categories = <int, String>{};
  final inCategory = <int, Set<int>>{};
  List<int> _setlist = [];

  /// Come nel mockup: quattro categorie e tre canti in scaletta.
  Future<void> fillCategories() async {
    for (final (name, songs) in const [
      ('Lode', [1, 4, 5, 6]),
      ('Adorazione', [2, 3, 5]),
      ('Natale', [7]),
      ('Santa Cena', <int>[]),
    ]) {
      await categorize(await addCategory(name), songs, inside: true);
    }
    await setSetlist([4, 5, 6]);
  }

  Int32List _categoriesOf(int song) => Int32List.fromList([
    for (final id in _categories.keys)
      if (inCategory[id]!.contains(song)) id,
  ]);

  SongItem _item(SongDetails s) => SongItem(
    id: s.id,
    title: s.title,
    author: s.author,
    categories: _categoriesOf(s.id),
  );

  @override
  Future<List<SongItem>> searchSongs(String query, {int? category}) async => [
    for (final s in _songs.sortedByTitle)
      if (s.title.toLowerCase().contains(query.trim().toLowerCase()) &&
          (category == null || (inCategory[category]?.contains(s.id) ?? false)))
        _item(s),
  ];

  final songThemes = <int, String>{};
  final categoryThemes = <int, String>{};

  /// Gli aspetti fatti apposta per i canti.
  final looks = <int, String>{};

  /// Suo, o della prima categoria che ne ha uno.
  String? _themeOf(int song) =>
      songThemes[song] ??
      _categoriesOf(song).map((c) => categoryThemes[c]).nonNulls.firstOrNull;

  /// Come nel motore vero, lo schermo cambia subito.
  void _restyle() {
    final live = state.live;
    final id = live?.songId;
    if (id != null && _themeOf(id) != live!.theme) {
      _set(live: _at(live, live.index), black: state.black);
    }
  }

  @override
  Future<void> setSongTheme(List<int> songs, String? theme) async {
    _check();
    for (final id in songs) {
      theme == null ? songThemes.remove(id) : songThemes[id] = theme;
    }
    _restyle();
  }

  @override
  Future<void> setCategoryTheme(int id, String? theme) async {
    _check();
    theme == null ? categoryThemes.remove(id) : categoryThemes[id] = theme;
    _restyle();
  }

  @override
  Future<void> setSongLook(int song, String? look) async {
    _check();
    look == null ? looks.remove(song) : looks[song] = look;
    final live = state.live;
    if (live?.songId == song) {
      _set(live: _at(live!, live.index), black: state.black);
    }
  }

  @override
  Future<List<String>> songLooks() async => looks.values.toList();

  @override
  Future<void> forgetTheme(String theme) async {
    songThemes.removeWhere((_, t) => t == theme);
    categoryThemes.removeWhere((_, t) => t == theme);
    _restyle();
  }

  @override
  Future<Map<String, int>> themeUses() async {
    final uses = <String, int>{};
    for (final theme in songThemes.values) {
      uses[theme] = (uses[theme] ?? 0) + 1;
    }
    return uses;
  }

  /// Un disegno a caso: quello vero lo calcola Rust.
  @override
  List<bool>? qrCode(String text) => text.length > 1000
      ? null
      : [for (var i = 0; i < 21 * 21; i++) (i * 7 + i ~/ 21 * 3) % 5 < 2];

  @override
  Future<List<CategoryItem>> categories() async => [
    for (final (i, MapEntry(:key, :value)) in _categories.entries.indexed)
      CategoryItem(
        id: key,
        name: value,
        color: i,
        songCount: inCategory[key]!.length,
        theme: categoryThemes[key],
      ),
  ];

  int? _named(String name) => _categories.entries
      .where((e) => e.value.toLowerCase() == name.trim().toLowerCase())
      .firstOrNull
      ?.key;

  @override
  Future<int> addCategory(String name) async {
    _check();
    if (_named(name) case final known?) return known;
    final id = (_categories.keys.lastOrNull ?? 0) + 1;
    _categories[id] = name.trim();
    inCategory[id] = {};
    return id;
  }

  @override
  Future<void> renameCategory(int id, String name) async {
    _check();
    if ((_named(name) ?? id) != id) throw 'C’è già una categoria «$name»';
    _categories[id] = name.trim();
  }

  @override
  Future<void> deleteCategory(int id) async {
    _check();
    _categories.remove(id);
    inCategory.remove(id);
  }

  @override
  Future<void> categorize(
    int id,
    List<int> songs, {
    required bool inside,
  }) async {
    _check();
    inside ? inCategory[id]?.addAll(songs) : inCategory[id]?.removeAll(songs);
  }

  @override
  Future<List<SongItem>> setlist() async => [
    for (final id in _setlist)
      for (final s in _songs)
        if (s.id == id) _item(s),
  ];

  @override
  Future<void> setSetlist(List<int> songs) async {
    _check();
    _setlist = [...songs.toSet()];
  }

  @override
  Future<SongDetails?> song(int id) async {
    final s = _songs.where((s) => s.id == id).firstOrNull;
    return s == null
        ? null
        : SongDetails(
            id: s.id,
            title: s.title,
            author: s.author,
            text: s.text,
            slides: s.slides,
            categories: _categoriesOf(id),
            ownTheme: songThemes[id],
            theme: _themeOf(id),
            look: looks[id],
          );
  }

  @override
  Future<int> songCount() async => _songs.length;

  @override
  Future<int> saveSong({
    int? id,
    required String title,
    required String author,
    required String text,
  }) async {
    _check();
    final used = _songs.map((s) => s.id).fold(0, (a, b) => a > b ? a : b);
    final song = SongDetails(
      id: id ?? used + 1,
      title: title.trim(),
      author: author.trim(),
      text: text,
      slides: splitText(text),
      categories: Int32List(0),
    );
    _songs.removeWhere((s) => s.id == id);
    _songs.add(song);
    return song.id;
  }

  @override
  Future<int> duplicateSong(int id) async {
    final s = (await song(id))!;
    return saveSong(
      title: '${s.title} (copia)',
      author: s.author,
      text: s.text,
    );
  }

  @override
  Future<void> deleteSong(int id) async {
    _check();
    _songs.removeWhere((s) => s.id == id);
    _setlist.remove(id);
    for (final songs in inCategory.values) {
      songs.remove(id);
    }
    if (state.live?.songId == id) {
      _set(live: _at(state.live!, 0, linked: false));
    }
  }

  /// Basta per i test: quella vera è una sola e sta in Rust.
  @override
  List<SlideData> splitText(String text) => [
    for (final (i, block) in text.trim().split(RegExp(r'\n\n+')).indexed)
      if (block.isNotEmpty)
        SlideData(
          label: RegExp(r'^\[(.+)\]').firstMatch(block)?[1] ?? 'Slide ${i + 1}',
          text: block.replaceFirst(RegExp(r'^\[.+\]\n?'), ''),
        ),
  ];

  @override
  Future<void> deleteBible(int id) async {
    _check();
    _bibles.removeWhere((b) => b.id == id);
  }

  /// Uno schermo per la regia e uno per il proiettore.
  static const twoScreens = [
    ScreenItem(
      id: 'regia',
      name: 'HP 24w',
      width: 1920,
      height: 1080,
      control: true,
    ),
    ScreenItem(
      id: 'sala',
      name: 'EPSON PJ',
      width: 1920,
      height: 1080,
      control: false,
    ),
  ];

  ProjectorState projector = const ProjectorState(
    screens: twoScreens,
    outputs: [OutputState(id: main, status: ProjectorStatus.showing)],
  );

  /// L'id dell'output principale.
  static const main = 'principale';
  final _projectorChanges = StreamController<ProjectorState>.broadcast();

  /// Dove si è chiesto di proiettare, in ordine: lo schermo dell'output
  /// principale, e tutti gli ultimi.
  final projectorTargets = <String?>[];
  Map<String, String> screens = const {};
  int numbersShown = 0;

  void setProjector(
    ProjectorStatus status, {
    List<ScreenItem>? screens,
    String? problem,
    Map<String, ProjectorStatus> others = const {},
  }) {
    projector = ProjectorState(
      screens: screens ?? projector.screens,
      outputs: [
        if (status != ProjectorStatus.off)
          OutputState(id: main, status: status, problem: problem),
        for (final MapEntry(:key, :value) in others.entries)
          OutputState(id: key, status: value),
      ],
    );
    _projectorChanges.add(projector);
  }

  @override
  Stream<ProjectorState> projectorStates() async* {
    yield projector;
    yield* _projectorChanges.stream;
  }

  @override
  Future<void> showOutputs(Map<String, String> screens) async {
    this.screens = screens;
    projectorTargets.add(screens[main]);
  }

  WebPages web = const WebPages(port: 47490, viewers: {});
  final _webChanges = StreamController<WebPages>.broadcast();

  /// Le immagini arrivate a ogni pagina web, in ordine.
  final webFrames = <String, List<Uint8List>>{};

  void setWeb(Map<String, int> viewers, {int? port = 47490}) {
    web = WebPages(port: port, viewers: viewers);
    _webChanges.add(web);
  }

  @override
  Stream<WebPages> webStates() async* {
    yield web;
    yield* _webChanges.stream;
  }

  @override
  Future<void> setWebPages(List<String> keys) async =>
      setWeb({for (final key in keys) key: web.viewers[key] ?? 0});

  @override
  Future<void> showOnWeb(String key, Uint8List png) async =>
      (webFrames[key] ??= []).add(png);

  NdiStatus ndi = const NdiStatus(installed: false, viewers: {});
  final _ndiChanges = StreamController<NdiStatus>.broadcast();
  Map<String, String> ndiSources = const {};

  /// Le immagini arrivate a ogni output NDI, in ordine.
  final ndiFrames = <String, List<Uint8List>>{};

  void setNdi(Map<String, int> viewers, {bool installed = true}) {
    ndi = NdiStatus(installed: installed, viewers: viewers);
    _ndiChanges.add(ndi);
  }

  @override
  Stream<NdiStatus> ndiStates() async* {
    yield ndi;
    yield* _ndiChanges.stream;
  }

  @override
  Future<void> setNdiSources(Map<String, String> sources) async {
    ndiSources = sources;
    if (ndi.installed) {
      setNdi({for (final id in sources.keys) id: ndi.viewers[id] ?? 0});
    }
  }

  @override
  Future<void> showOnNdi(
    String id,
    int width,
    int height,
    Uint8List rgba,
  ) async => (ndiFrames[id] ??= []).add(rgba);

  @override
  void showScreenNumbers() => numbersShown++;

  RemoteState remote = fakeRemote();
  final _remoteChanges = StreamController<RemoteState>.broadcast();

  /// Cosa si è chiesto al collegamento, in ordine.
  final remoteCommands = <String>[];
  String windowTitle = '';

  void setRemoteState(RemoteState state) {
    remote = state;
    _remoteChanges.add(state);
  }

  @override
  Stream<RemoteState> remoteStates() async* {
    yield remote;
    yield* _remoteChanges.stream;
  }

  @override
  Future<void> setRemote(bool enabled, String? networkId) async {
    remoteCommands.add('set $enabled $networkId');
    setRemoteState(fakeRemote(enabled: enabled, devices: remote.devices));
  }

  @override
  void newRemoteCode() => remoteCommands.add('code');

  @override
  void checkRemoteAgain() => remoteCommands.add('check');

  @override
  Future<void> setDevicePermission(
    String id, {
    required bool canCommand,
  }) async {
    _check();
    remoteCommands.add('permission $id $canCommand');
  }

  @override
  Future<void> removeDevice(String id) async =>
      remoteCommands.add('remove $id');

  @override
  void setWindowTitle(String title) => windowTitle = title;

  @override
  Future<FileImport> newImport() async {
    _check();
    return nextImport!..engine = this;
  }

  @override
  Future<void> exportLibrary(String path) async {
    _check();
    commands.add('export $path');
  }

  @override
  Future<void> restoreLibrary(String path) async {
    _check();
    commands.add('restore $path');
    _songs.clear();
    _bibles.clear();
    _categories.clear();
    inCategory.clear();
    _setlist.clear();
    saved
      ..clear()
      ..['theme'] = 'light';
  }

  @override
  Future<List<BibleItem>> bibles() async => [for (final b in _bibles) b.item];

  @override
  Future<BibleItem?> activeBible() async =>
      (_bibles.where((b) => b.id == _active).firstOrNull ?? _bibles.firstOrNull)
          ?.item;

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

  LiveContent _at(LiveContent live, int index, {bool linked = true}) =>
      LiveContent(
        songId: linked ? live.songId : null,
        bookId: live.bookId,
        chapter: live.chapter,
        title: live.title,
        subtitle: live.subtitle,
        slides: live.slides,
        index: index,
        theme: live.songId == null ? null : _themeOf(live.songId!),
        look: looks[live.songId],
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
        theme: _themeOf(songId),
        look: looks[songId],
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

/// Un'importazione che ha già letto i suoi file.
class FakeImport implements FileImport {
  FakeImport({this.songs = const [], this.bibles = const [], this.wait});

  final List<ImportSong> songs;
  final List<ImportBible> bibles;

  /// La lettura e il salvataggio aspettano questo, se c'è.
  final Future<void>? wait;
  late FakeEngine engine;
  List<String>? paths;
  List<DuplicateChoice>? choices;
  List<String>? categories;
  bool cancelled = false;

  @override
  Future<ImportPreview?> read(List<String> paths) async {
    this.paths = paths;
    await wait;
    return cancelled ? null : ImportPreview(songs: songs, bibles: bibles);
  }

  @override
  Future<ImportResult?> saveSongs(
    List<DuplicateChoice> choices,
    List<String> categories,
  ) async {
    this.choices = choices;
    this.categories = categories;
    var (added, replaced, skipped) = (0, 0, 0);
    for (final (i, song) in songs.indexed) {
      final enters =
          song.status == ImportStatus.new_ ||
          (song.status == ImportStatus.different &&
              choices[i] != DuplicateChoice.skip);
      if (enters) {
        final id = await engine.saveSong(
          title: song.title,
          author: '',
          text: 'Testo',
        );
        for (final name in categories) {
          await engine.categorize(await engine.addCategory(name), [
            id,
          ], inside: true);
        }
        added++;
      } else if (song.status != ImportStatus.failed) {
        skipped++;
      }
    }
    return ImportResult(added: added, replaced: replaced, skipped: skipped);
  }

  @override
  Future<int?> saveBible(int index, String name, String abbreviation) async {
    final id = engine._bibles.length + 10;
    engine._bibles.add(FakeBible(id, name, abbreviation, fakeBooks(id * 1000)));
    return id;
  }

  @override
  ImportProgress get progress => const ImportProgress(done: 12, total: 340);

  @override
  void cancel() => cancelled = true;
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

extension on List<SongDetails> {
  List<SongDetails> get sortedByTitle => [...this]
    ..sort((a, b) => a.title.toLowerCase().compareTo(b.title.toLowerCase()));
}

/// Il collegamento com'è nel mockup. Il QR è un disegno a caso.
RemoteState fakeRemote({
  bool enabled = false,
  List<DeviceItem> devices = const [],
  BlockedReason? blocked,
  String? problem,
  bool online = true,
}) => RemoteState(
  enabled: enabled,
  code: '482913',
  networks: [
    if (enabled && online) ...const [
      NetworkItem(id: 'wifi', name: 'Wi-Fi', address: '192.168.1.20'),
      NetworkItem(id: 'cavo', name: 'Cavo di rete', address: '10.0.0.5'),
    ],
  ],
  networkId: enabled && online ? 'wifi' : null,
  port: enabled && online ? 47470 : null,
  qr: [
    if (enabled && online)
      for (var i = 0; i < 29 * 29; i++) (i * 7 + i ~/ 29 * 3) % 5 < 2,
  ],
  problem: problem,
  blocked: blocked,
  devices: devices,
);
