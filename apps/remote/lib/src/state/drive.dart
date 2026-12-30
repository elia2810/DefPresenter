import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_protocol/presenter_protocol.dart';

import 'link.dart';
import 'navigation.dart';

enum Source {
  songs('Canti'),
  bible('Bibbia');

  const Source(this.label);

  final String label;
}

final sourceProvider = NotifierProvider<SourceController, Source>(
  SourceController.new,
);

class SourceController extends Notifier<Source> {
  @override
  Source build() => Source.songs;

  void show(Source source) => state = source;
}

final songQueryProvider = NotifierProvider<TextQuery, String>(TextQuery.new);
final bookQueryProvider = NotifierProvider<TextQuery, String>(TextQuery.new);

class TextQuery extends Notifier<String> {
  @override
  String build() => '';

  void set(String text) => state = text;
}

/// Il client da interrogare, `null` se il PC non risponde.
///
/// Il resto cambia quando ci si ricollega o quando sul PC cambia la libreria:
/// così ogni elenco si richiede da solo.
final _libraryProvider = Provider<(PresenterClient?, int, int)>((ref) {
  final (connected, can, session, library) = ref.watch(
    linkProvider.select(
      (l) => (l.connected, l.canCommand, l.session, l.library),
    ),
  );
  final client = connected && can
      ? ref.read(linkProvider.notifier).client
      : null;
  return (client, session, library);
});

/// Senza PC non arriva nulla: resta visibile l'elenco di prima.
Future<T> _never<T>() => Completer<T>().future;

final songsProvider = FutureProvider<List<SongInfo>>((ref) async {
  final (client, _, _) = ref.watch(_libraryProvider);
  final query = ref.watch(songQueryProvider);
  if (client == null) return _never();
  return client.songs(query);
});

final booksProvider = FutureProvider<List<BookInfo>>((ref) async {
  final (client, _, _) = ref.watch(_libraryProvider);
  return client == null ? _never() : client.books();
});

/// Il nome della Bibbia in uso sul PC.
final bibleNameProvider = FutureProvider<String>((ref) async {
  final (client, _, _) = ref.watch(_libraryProvider);
  if (client == null) return _never();
  final bibles = await client.bibles();
  return bibles.where((b) => b.active).firstOrNull?.name ?? '';
});

/// I libri cercati per nome o sigla, senza badare agli accenti.
final foundBooksProvider = Provider<List<BookInfo>>((ref) {
  final books = ref.watch(booksProvider).value ?? const [];
  final query = _fold(ref.watch(bookQueryProvider).trim());
  if (query.isEmpty) return books;
  return [
    for (final book in books)
      if (_fold(book.name).contains(query) ||
          _fold(book.abbreviation).startsWith(query))
        book,
  ];
});

String _fold(String text) {
  const from = 'àáâäèéêëìíîïòóôöùúûüç';
  const to = 'aaaaeeeeiiiioooouuuuc';
  final letters = text.toLowerCase().split('');
  return [
    for (final letter in letters)
      switch (from.indexOf(letter)) {
        -1 => letter,
        final i => to[i],
      },
  ].join();
}

/// Un canto o un capitolo aperto sul telefono. Aprirlo non cambia lo schermo.
@immutable
sealed class OpenItem {
  const OpenItem();
}

class OpenSong extends OpenItem {
  const OpenSong(this.id, this.title, this.author);

  final int id;
  final String title;
  final String author;

  @override
  bool operator ==(Object other) => other is OpenSong && other.id == id;

  @override
  int get hashCode => id.hashCode;
}

class OpenChapter extends OpenItem {
  const OpenChapter(this.book, this.number);

  final BookInfo book;
  final int number;

  @override
  bool operator ==(Object other) =>
      other is OpenChapter &&
      other.book.id == book.id &&
      other.number == number;

  @override
  int get hashCode => Object.hash(book.id, number);
}

final openItemProvider = NotifierProvider<OpenItemController, OpenItem?>(
  OpenItemController.new,
);

class OpenItemController extends Notifier<OpenItem?> {
  @override
  OpenItem? build() {
    // Un altro PC ha altri canti.
    ref.listen(linkProvider.select((l) => l.pc?.serverId), (before, now) {
      if (before != now) state = null;
    });
    return null;
  }

  void open(OpenItem item) => state = item;

  void openBook(BookInfo book) =>
      state = OpenChapter(book, book.chapters.firstOrNull ?? 1);

  void close() => state = null;
}

/// Le slide di ciò che è aperto.
final openSlidesProvider = FutureProvider.autoDispose
    .family<List<LiveSlide>, OpenItem>((ref, item) async {
      final (client, _, _) = ref.watch(_libraryProvider);
      if (client == null) return _never();
      return switch (item) {
        OpenSong(:final id) => (await client.song(id)).slides,
        OpenChapter(:final book, :final number) => (await client.chapter(
          book.id,
          number,
        )).slides,
      };
    });

extension LiveInside on LiveItem {
  /// Dove si trova la slide a schermo dentro [item], se è uno di quei blocchi.
  /// Dopo una modifica sul PC può esserci ancora la versione di prima.
  int? indexIn(OpenItem item, List<LiveSlide> slides) {
    final same = switch (item) {
      OpenSong(:final id) => songId == id,
      OpenChapter(:final book, :final number) =>
        bookId == book.id && chapter == number,
    };
    return same && index < slides.length && slides[index] == slide
        ? index
        : null;
  }
}

final commandsProvider = Provider(Commands.new);

/// I comandi per cambiare ciò che è a schermo.
class Commands {
  Commands(this._ref);

  final Ref _ref;

  LiveState? get _live => _ref.read(linkProvider).live;

  Future<void> _send(Request request) async {
    final client = _ref.read(linkProvider.notifier).client;
    if (client == null) return;
    try {
      await client.send(request);
    } on RequestFailed catch (failed) {
      // Se qualcun altro è arrivato prima, o il PC non risponde, si vede già.
      debugPrint('$failed');
    }
  }

  /// Avanti. Se non c'è niente a schermo comincia da ciò che è aperto.
  Future<void> next() async {
    final live = _live;
    if (live?.live != null) return _send(Request.next(live!.rev));
    final open = _ref.read(openItemProvider);
    if (open != null) await show(open, 0);
  }

  Future<void> previous() async {
    final live = _live;
    if (live?.live != null) await _send(Request.previous(live!.rev));
  }

  Future<void> toggleBlack() async {
    final live = _live;
    if (live?.live != null) await _send(Request.black(on: !live!.black));
  }

  Future<void> clear() => _send(Request.clear());

  Future<void> show(OpenItem item, int index) => _send(switch (item) {
    OpenSong(:final id) => Request.showSong(id, index),
    OpenChapter(:final book, :final number) => Request.showChapter(
      book.id,
      number,
      index,
    ),
  });
}

/// Vero se i tasti volume devono cambiare slide proprio adesso.
final volumeKeysActiveProvider = Provider<bool>(
  (ref) =>
      ref.watch(stageProvider) == Stage.app &&
      ref.watch(sectionProvider) == Section.drive &&
      ref.watch(codeRequestProvider) == CodeRequest.closed,
);
