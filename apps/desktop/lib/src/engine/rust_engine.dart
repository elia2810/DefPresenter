import 'dart:typed_data';

import 'package:flutter_rust_bridge/flutter_rust_bridge_for_generated.dart'
    show Int64List;

import '../rust/api/import.dart' as rust;
import '../rust/api/presenter.dart' as rust;
import '../rust/frb_generated.dart';
import 'engine.dart';

/// Il motore vero.
class RustEngine implements Engine {
  RustEngine._(this._presenter);

  final rust.Presenter _presenter;

  static Future<RustEngine> open(String path) async {
    await RustLib.init();
    return RustEngine._(await rust.Presenter.open(path: path));
  }

  @override
  Stream<ProjectionState> states() => _presenter.states();

  @override
  Future<List<SongItem>> searchSongs(String query, {int? category}) =>
      _presenter.searchSongs(query: query, category: category);

  @override
  Future<List<CategoryItem>> categories() => _presenter.categories();

  @override
  Future<int> addCategory(String name) => _presenter.addCategory(name: name);

  @override
  Future<void> renameCategory(int id, String name) =>
      _presenter.renameCategory(id: id, name: name);

  @override
  Future<void> deleteCategory(int id) => _presenter.deleteCategory(id: id);

  @override
  Future<void> categorize(int id, List<int> songs, {required bool inside}) =>
      _presenter.categorize(
        id: id,
        songs: Int64List.fromList(songs),
        inside: inside,
      );

  @override
  Future<void> setSongTheme(List<int> songs, String? theme) =>
      _presenter.setSongTheme(songs: Int64List.fromList(songs), theme: theme);

  @override
  Future<void> setCategoryTheme(int id, String? theme) =>
      _presenter.setCategoryTheme(id: id, theme: theme);

  @override
  Future<void> setSongLook(int song, String? look) =>
      _presenter.setSongLook(song: song, look: look);

  @override
  Future<List<String>> songLooks() => _presenter.songLooks();

  @override
  Future<void> forgetTheme(String theme) =>
      _presenter.forgetTheme(theme: theme);

  @override
  Future<Map<String, int>> themeUses() => _presenter.themeUses();

  @override
  List<bool>? qrCode(String text) => rust.qrCode(text: text);

  @override
  Future<List<SongItem>> setlist() => _presenter.setlist();

  @override
  Future<void> setSetlist(List<int> songs) =>
      _presenter.setSetlist(songs: Int64List.fromList(songs));

  @override
  Future<SongDetails?> song(int id) => _presenter.song(id: id);

  @override
  Future<int> songCount() => _presenter.songCount();

  @override
  Future<int> saveSong({
    int? id,
    required String title,
    required String author,
    required String text,
  }) => _presenter.saveSong(id: id, title: title, author: author, text: text);

  @override
  Future<int> duplicateSong(int id) => _presenter.duplicateSong(id: id);

  @override
  Future<void> deleteSong(int id) => _presenter.deleteSong(id: id);

  @override
  List<SlideData> splitText(String text) => rust.splitText(text: text);

  @override
  Future<List<BibleItem>> bibles() => _presenter.bibles();

  @override
  Future<BibleItem?> activeBible() => _presenter.activeBible();

  @override
  Future<void> setActiveBible(int id) => _presenter.setActiveBible(id: id);

  @override
  Future<void> deleteBible(int id) => _presenter.deleteBible(id: id);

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
  Stream<ProjectorState> projectorStates() => _presenter.projectorStates();

  @override
  Future<void> showOutputs(Map<String, String> screens) =>
      _presenter.showOutputs(screens: screens);

  @override
  Stream<WebPages> webStates() => _presenter.webStates();

  @override
  Future<void> setWebPages(List<String> keys) =>
      _presenter.setWebPages(keys: keys);

  @override
  Future<void> showOnWeb(String key, Uint8List png) =>
      _presenter.showOnWeb(key: key, png: png);

  @override
  Stream<NdiStatus> ndiStates() => _presenter.ndiStates();

  @override
  Future<void> setNdiSources(Map<String, String> sources) =>
      _presenter.setNdiSources(sources: sources);

  @override
  Future<void> showOnNdi(String id, int width, int height, Uint8List rgba) =>
      _presenter.showOnNdi(id: id, width: width, height: height, rgba: rgba);

  @override
  void showScreenNumbers() => _presenter.showScreenNumbers();

  @override
  Stream<RemoteState> remoteStates() => _presenter.remoteStates();

  @override
  Future<void> setRemote(bool enabled, String? networkId) =>
      _presenter.setRemote(enabled: enabled, networkId: networkId);

  @override
  void newRemoteCode() => _presenter.newRemoteCode();

  @override
  void checkRemoteAgain() => _presenter.checkRemoteAgain();

  @override
  Future<void> setDevicePermission(String id, {required bool canCommand}) =>
      _presenter.setDevicePermission(id: id, canCommand: canCommand);

  @override
  Future<void> removeDevice(String id) => _presenter.removeDevice(id: id);

  @override
  void setWindowTitle(String title) => rust.setWindowTitle(title: title);

  @override
  Future<FileImport> newImport() async =>
      _RustImport(await _presenter.newImport());

  @override
  Future<void> exportLibrary(String path) =>
      _presenter.exportLibrary(path: path);

  @override
  Future<void> restoreLibrary(String path) =>
      _presenter.restoreLibrary(path: path);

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

class _RustImport implements FileImport {
  _RustImport(this._job);

  final rust.ImportJob _job;

  @override
  Future<ImportPreview?> read(List<String> paths) => _job.read(paths: paths);

  @override
  Future<ImportResult?> saveSongs(
    List<DuplicateChoice> choices,
    List<String> categories,
  ) => _job.saveSongs(choices: choices, categories: categories);

  @override
  Future<int?> saveBible(int index, String name, String abbreviation) =>
      _job.saveBible(index: index, name: name, abbreviation: abbreviation);

  @override
  ImportProgress get progress => _job.progress();

  @override
  void cancel() => _job.cancel();
}
