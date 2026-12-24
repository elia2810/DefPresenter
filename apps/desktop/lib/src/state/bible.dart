import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'songs.dart';

final biblesProvider = FutureProvider<List<BibleItem>>(
  (ref) => ref.watch(engineProvider).bibles(),
);

final activeBibleProvider = FutureProvider<BibleItem?>(
  (ref) => ref.watch(engineProvider).activeBible(),
);

/// I libri della Bibbia attiva, nel suo ordine.
final booksProvider = FutureProvider<List<BookItem>>((ref) async {
  final bible = await ref.watch(activeBibleProvider.future);
  return bible == null ? [] : ref.watch(engineProvider).books(bible.id);
});

final bookQueryProvider = NotifierProvider<TextQuery, String>(TextQuery.new);

/// Gli id dei libri cercati, oppure `null` se non si cerca nulla.
final matchingBooksProvider = FutureProvider<Set<int>?>((ref) async {
  final query = ref.watch(bookQueryProvider).trim();
  final bible = await ref.watch(activeBibleProvider.future);
  if (query.isEmpty || bible == null) return null;
  return ref.watch(engineProvider).matchingBooks(bible.id, query);
});

@immutable
class ChapterRef {
  const ChapterRef(this.bookId, this.number);

  final int bookId;
  final int number;

  @override
  bool operator ==(Object other) =>
      other is ChapterRef && other.bookId == bookId && other.number == number;

  @override
  int get hashCode => Object.hash(bookId, number);
}

final openChapterProvider = NotifierProvider<OpenChapter, ChapterRef?>(
  OpenChapter.new,
);

class OpenChapter extends Notifier<ChapterRef?> {
  @override
  ChapterRef? build() => null;

  void openBook(BookItem book) =>
      state = ChapterRef(book.id, book.chapters.firstOrNull ?? 1);

  void openChapter(int number) {
    final open = state;
    if (open != null) state = ChapterRef(open.bookId, number);
  }

  void close() => state = null;

  /// Apre un capitolo anche se sta in una Bibbia diversa da quella attiva.
  Future<void> openAnywhere(int bookId, int number) async {
    final engine = ref.read(engineProvider);
    final active = await ref.read(activeBibleProvider.future);
    for (final bible in await engine.bibles()) {
      final books = await engine.books(bible.id);
      if (!books.any((b) => b.id == bookId)) continue;
      if (bible.id != active?.id) await _activate(bible.id);
      state = ChapterRef(bookId, number);
      return;
    }
  }

  /// Cambia Bibbia. Il capitolo aperto resta lo stesso, se c'è anche lì.
  Future<void> changeBible(int bibleId) async {
    final open = state;
    final before = await ref.read(booksProvider.future);
    final code = before.where((b) => b.id == open?.bookId).firstOrNull?.code;
    final after = await ref.read(engineProvider).books(bibleId);
    final same = after
        .where((b) => b.code.isNotEmpty && b.code == code)
        .firstOrNull;
    await _activate(bibleId);
    if (open == null || same == null) {
      state = null;
    } else {
      final chapter = same.chapters.contains(open.number)
          ? open.number
          : same.chapters.first;
      state = ChapterRef(same.id, chapter);
    }
  }

  Future<void> _activate(int bibleId) async {
    await ref.read(engineProvider).setActiveBible(bibleId);
    ref.invalidate(activeBibleProvider);
    await ref.read(booksProvider.future);
  }
}

final chapterProvider = FutureProvider.autoDispose
    .family<ChapterDetails?, ChapterRef>(
      (ref, chapter) =>
          ref.watch(engineProvider).chapter(chapter.bookId, chapter.number),
    );

/// "1 capitolo", "28 capitoli".
String chapterCount(BookItem book) => book.chapters.length == 1
    ? '1 capitolo'
    : '${book.chapters.length} capitoli';
