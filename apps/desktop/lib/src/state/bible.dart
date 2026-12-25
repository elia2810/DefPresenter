import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'projection.dart';
import 'settings.dart';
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

  void openChapter(int bookId, int number) =>
      state = ChapterRef(bookId, number);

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
    final before = await ref.read(booksProvider.future);
    final open =
        state ??
        (ref.read(settingsProvider).bibleAsList ? null : _firstOf(before));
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

/// Il capitolo che si vede. La tavola ne ha sempre uno: all'inizio è il primo
/// della Bibbia.
final shownChapterProvider = Provider<ChapterRef?>((ref) {
  final open = ref.watch(openChapterProvider);
  final asList = ref.watch(settingsProvider.select((s) => s.bibleAsList));
  if (open != null || asList) return open;
  return _firstOf(ref.watch(booksProvider).value ?? const []);
});

ChapterRef? _firstOf(List<BookItem> books) {
  final first = books.firstOrNull;
  if (first == null) return null;
  return ChapterRef(first.id, first.chapters.firstOrNull ?? 1);
}

/// Il testo del capitolo che si vede.
final shownDetailsProvider = NotifierProvider<ShownDetails, ChapterDetails?>(
  ShownDetails.new,
);

class ShownDetails extends Notifier<ChapterDetails?> {
  /// Mentre se ne carica un altro resta quello di prima, così la tavola non
  /// lampeggia.
  ChapterDetails? _last;

  @override
  ChapterDetails? build() {
    final shown = ref.watch(shownChapterProvider);
    if (shown == null) return _last = null;
    return _last = ref.watch(chapterProvider(shown)).value ?? _last;
  }
}

/// Il versetto scelto con un clic, da 0. Non è detto che sia in proiezione.
final selectedVerseProvider = NotifierProvider<SelectedVerse, int?>(
  SelectedVerse.new,
);

class SelectedVerse extends Notifier<int?> {
  /// L'etichetta da ritrovare nel prossimo capitolo, se si cambia Bibbia.
  String? _label;

  @override
  int? build() {
    ref.watch(
      shownDetailsProvider.select(
        (c) => c == null ? null : ChapterRef(c.bookId, c.number),
      ),
    );
    final chapter = ref.read(shownDetailsProvider);
    // Andando avanti e indietro la scelta segue lo schermo.
    ref.listen(liveProvider, (_, live) {
      if (chapter != null && live.isIn(chapter)) state = live!.index;
    });
    final label = _label;
    _label = null;
    if (chapter == null) return null;
    final live = ref.read(liveProvider);
    if (live.isIn(chapter)) return live!.index;
    final same = chapter.slides.indexWhere((s) => s.label == label);
    return same < 0 ? null : same;
  }

  void select(int index) => state = index;

  void keepAcrossBibles() {
    final slides = ref.read(shownDetailsProvider)?.slides ?? const [];
    final index = state;
    _label = index != null && index < slides.length
        ? slides[index].label
        : null;
  }
}

final selectedSlideProvider = Provider<SlideData?>((ref) {
  final index = ref.watch(selectedVerseProvider);
  final slides = ref.watch(shownDetailsProvider)?.slides ?? const [];
  return index != null && index < slides.length ? slides[index] : null;
});

/// "16", oppure "1-2" se la traduzione unisce due versetti.
String verseNumber(SlideData verse) => verse.label.split(' ').last;

/// "1 capitolo", "28 capitoli".
String chapterCount(BookItem book) => book.chapters.length == 1
    ? '1 capitolo'
    : '${book.chapters.length} capitoli';
