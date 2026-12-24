import '../rust/api/presenter.dart';
import '../rust/frb_generated.dart';
import 'engine.dart';

/// Il motore vero.
class RustEngine implements Engine {
  RustEngine._(this._presenter);

  final Presenter _presenter;

  static Future<RustEngine> open(String path) async {
    await RustLib.init();
    return RustEngine._(await Presenter.open(path: path));
  }

  @override
  Stream<ProjectionState> states() => _presenter.states();

  @override
  Future<List<SongItem>> searchSongs(String query) =>
      _presenter.searchSongs(query: query);

  @override
  Future<SongDetails?> song(int id) => _presenter.song(id: id);

  @override
  Future<List<BibleItem>> bibles() => _presenter.bibles();

  @override
  Future<BibleItem?> activeBible() => _presenter.activeBible();

  @override
  Future<void> setActiveBible(int id) => _presenter.setActiveBible(id: id);

  @override
  Future<List<BookItem>> books(int bibleId) =>
      _presenter.books(bibleId: bibleId);

  @override
  Future<Set<int>> matchingBooks(int bibleId, String query) async {
    final ids = await _presenter.matchingBooks(bibleId: bibleId, query: query);
    // Il tipo del ponte usa BigInt per il web; dentro ci sono numeri normali.
    return ids.inner.toSet();
  }

  @override
  Future<ChapterDetails?> chapter(int bookId, int number) =>
      _presenter.chapter(bookId: bookId, number: number);

  @override
  Future<Map<String, String>> settings() => _presenter.settings();

  @override
  Future<void> setSetting(String key, String value) =>
      _presenter.setSetting(key: key, value: value);

  @override
  Future<CommandOutcome> showSong(int songId, int index) =>
      _presenter.showSong(songId: songId, index: index);

  @override
  Future<CommandOutcome> showChapter(int bookId, int chapter, int index) =>
      _presenter.showChapter(bookId: bookId, chapter: chapter, index: index);

  @override
  Future<CommandOutcome> next(int rev) => _presenter.next(rev: rev);

  @override
  Future<CommandOutcome> previous(int rev) => _presenter.previous(rev: rev);

  @override
  Future<CommandOutcome> setBlack(bool black) =>
      _presenter.setBlack(black: black);

  @override
  Future<CommandOutcome> clear() => _presenter.clear();
}
