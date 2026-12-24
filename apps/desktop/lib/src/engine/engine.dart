import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../rust/api/models.dart';

export '../rust/api/models.dart';

/// Il motore visto dalle schermate. Quello vero è in Rust; i test ne usano uno
/// finto, così non serve compilarlo.
abstract interface class Engine {
  /// Lo stato attuale della proiezione, poi ogni cambio.
  Stream<ProjectionState> states();

  Future<List<SongItem>> searchSongs(String query);
  Future<SongDetails?> song(int id);

  Future<List<BibleItem>> bibles();
  Future<BibleItem?> activeBible();
  Future<void> setActiveBible(int id);
  Future<List<BookItem>> books(int bibleId);
  Future<Set<int>> matchingBooks(int bibleId, String query);
  Future<ChapterDetails?> chapter(int bookId, int number);

  Future<Map<String, String>> settings();
  Future<void> setSetting(String key, String value);

  Future<CommandOutcome> showSong(int songId, int index);
  Future<CommandOutcome> showChapter(int bookId, int chapter, int index);
  Future<CommandOutcome> next(int rev);
  Future<CommandOutcome> previous(int rev);
  Future<CommandOutcome> setBlack(bool black);
  Future<CommandOutcome> clear();
}

/// Si imposta in `main`, prima di aprire l'app.
final engineProvider = Provider<Engine>(
  (ref) => throw UnimplementedError('engineProvider'),
);
