import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'categories.dart';
import 'picks.dart';

final songQueryProvider = NotifierProvider<TextQuery, String>(TextQuery.new);

/// Il testo scritto in un campo di ricerca.
class TextQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String text) => state = text;
}

/// I canti trovati nella categoria aperta. Mentre si cerca restano quelli di prima.
final songsProvider = FutureProvider<List<SongItem>>(
  (ref) => ref
      .watch(engineProvider)
      .searchSongs(
        ref.watch(songQueryProvider),
        category: ref.watch(songGroupProvider.select((g) => g.category)),
      ),
);

/// Quanti canti ci sono in tutto, anche mentre si cerca.
final songCountProvider = FutureProvider<int>(
  (ref) => ref.watch(engineProvider).songCount(),
);

final openSongProvider = NotifierProvider<OpenSong, int?>(OpenSong.new);

class OpenSong extends Notifier<int?> {
  @override
  int? build() => null;

  /// Si torna a un canto solo, se se ne stavano scegliendo altri.
  void open(int id) {
    ref.read(songPicksProvider.notifier).stop();
    state = id;
  }

  void close() => state = null;
}

final songProvider = FutureProvider.autoDispose.family<SongDetails?, int>(
  (ref, id) => ref.watch(engineProvider).song(id),
);
