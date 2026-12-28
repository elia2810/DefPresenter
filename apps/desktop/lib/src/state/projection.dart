import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'bible.dart';
import 'editor.dart';
import 'navigation.dart';
import 'picks.dart';
import 'setlist.dart';
import 'songs.dart';

/// Cosa è in proiezione. Lo stato vero sta nel motore: qui arriva e basta.
final projectionProvider = StreamProvider<ProjectionState>(
  (ref) => ref.watch(engineProvider).states(),
);

final liveProvider = Provider<LiveContent?>(
  (ref) => ref.watch(projectionProvider).value?.live,
);

extension MaybeLive on LiveContent? {
  /// Vero se a schermo c'è un versetto di questo capitolo.
  bool isIn(ChapterDetails chapter) {
    final live = this;
    return live != null &&
        live.bookId == chapter.bookId &&
        live.chapter == chapter.number;
  }
}

extension LiveContentParts on LiveContent {
  SlideData get slide => slides[index];
  SlideData? get next => index + 1 < slides.length ? slides[index + 1] : null;

  /// Dove si trova la slide a schermo dentro [song], se è uno di quei blocchi.
  /// Dopo una modifica a schermo può esserci ancora la versione di prima.
  int? indexIn(SongDetails song) =>
      songId == song.id &&
          index < song.slides.length &&
          song.slides[index] == slide
      ? index
      : null;
}

/// Da dove si comincia quando non c'è niente a schermo.
typedef Start = ({String label, Future<void> Function() show});

/// Ciò che è aperto: il versetto scelto, o la prima slide. `null` se non c'è
/// niente da proiettare.
final startProvider = Provider<Start?>((ref) {
  final engine = ref.watch(engineProvider);
  switch (ref.watch(sectionProvider)) {
    case Section.songs:
      final id = ref.watch(openSongProvider);
      // Mentre si scrive, il canto aperto non si vede.
      if (id == null ||
          ref.watch(editorProvider) != null ||
          ref.watch(songPicksProvider) != null) {
        return null;
      }
      final slides = ref.watch(songProvider(id)).value?.slides;
      if (slides == null || slides.isEmpty) return null;
      return (label: slides.first.label, show: () => engine.showSong(id, 0));
    case Section.bible:
      final chapter = ref.watch(shownDetailsProvider);
      final index = ref.watch(selectedVerseProvider) ?? 0;
      if (chapter == null || index >= chapter.slides.length) return null;
      final verse = chapter.slides[index];
      return (
        label: verse.reference ?? verse.label,
        show: () => engine.showChapter(chapter.bookId, chapter.number, index),
      );
    case Section.settings || Section.themes:
      return null;
  }
});

/// Il canto che in scaletta viene dopo quello a schermo, quando si è all'ultima
/// slide. Mentre si scrive un canto non c'è: aprirne un altro porterebbe via.
final afterInSetlistProvider = Provider<SongItem?>((ref) {
  final live = ref.watch(liveProvider);
  if (live?.songId == null || live?.next != null) return null;
  if (ref.watch(editorProvider) != null) return null;
  final setlist = ref.watch(setlistProvider).value ?? const [];
  final index = setlist.indexWhere((song) => song.id == live?.songId);
  return index < 0 ? null : setlist.elementAtOrNull(index + 1);
});

/// Vero se il canto con questo id è aperto e si vede.
bool _isShown(Ref ref, int id) =>
    ref.watch(sectionProvider) == Section.songs &&
    ref.watch(openSongProvider) == id &&
    ref.watch(songPicksProvider) == null;

/// Cosa fa il pulsante "Avanti" adesso.
typedef NextStep = ({String title, String detail, bool enabled});

final nextStepProvider = Provider<NextStep>((ref) {
  final live = ref.watch(liveProvider);
  if (live == null) {
    final start = ref.watch(startProvider);
    return (
      title: 'Proietta',
      detail: start?.label ?? 'Niente di aperto',
      enabled: start != null,
    );
  }
  if (live.next case final next?) {
    return (title: 'Avanti', detail: next.label, enabled: true);
  }
  if (ref.watch(afterInSetlistProvider) case final after?) {
    return (
      title: _isShown(ref, after.id) ? 'Proietta' : 'Apri',
      detail: after.title,
      enabled: true,
    );
  }
  return (
    title: 'Fine',
    detail: live.songId != null ? 'del canto' : 'del capitolo',
    enabled: false,
  );
});

final projectionCommandsProvider = Provider(ProjectionCommands.new);

/// I comandi della regia.
class ProjectionCommands {
  ProjectionCommands(this._ref);

  final Ref _ref;

  Engine get _engine => _ref.read(engineProvider);
  ProjectionState? get _state => _ref.read(projectionProvider).value;

  /// Proietta una slide del canto. Se è già a schermo, la toglie.
  Future<void> toggleSong(SongDetails song, int index) async {
    if (_state?.live?.indexIn(song) == index) {
      await _engine.clear();
    } else {
      await _engine.showSong(song.id, index);
    }
  }

  Future<void> toggleVerse(int bookId, int chapter, int index) async {
    final live = _state?.live;
    if (live?.bookId == bookId &&
        live?.chapter == chapter &&
        live?.index == index) {
      await _engine.clear();
    } else {
      await _engine.showChapter(bookId, chapter, index);
    }
  }

  Future<void> showVerse(ChapterDetails chapter, int index) =>
      _engine.showChapter(chapter.bookId, chapter.number, index);

  /// Avanti. Se non c'è niente a schermo, comincia da ciò che è aperto.
  ///
  /// Alla fine di un canto in scaletta apre quello dopo, senza proiettarlo: a
  /// schermo resta l'ultima slide finché non si preme di nuovo.
  Future<void> next() async {
    final state = _state;
    if (state == null) return;
    if (state.live != null) {
      final after = _ref.read(afterInSetlistProvider);
      if (after == null) {
        await _engine.next(state.rev);
      } else if (_ref.read(sectionProvider) == Section.songs &&
          _ref.read(openSongProvider) == after.id &&
          _ref.read(songPicksProvider) == null) {
        await _engine.showSong(after.id, 0);
      } else {
        _openSong(after.id);
      }
    } else {
      await _ref.read(startProvider)?.show();
    }
  }

  Future<void> previous() async {
    final state = _state;
    if (state?.live != null) await _engine.previous(state!.rev);
  }

  Future<void> toggleBlack() async {
    final state = _state;
    if (state?.live != null) await _engine.setBlack(!state!.black);
  }

  /// Finisce la presentazione.
  Future<void> clear() async {
    if (_state?.live != null) await _engine.clear();
  }

  void _openSong(int id) {
    _ref.read(openSongProvider.notifier).open(id);
    _ref.read(sectionProvider.notifier).goTo(Section.songs);
  }

  /// Riapre nella sua sezione ciò che è in proiezione.
  Future<void> openLive() async {
    final live = _state?.live;
    if (live == null) return;
    final section = _ref.read(sectionProvider.notifier);
    if (live.songId case final id?) {
      if (_ref.read(editorProvider) != null) return section.goTo(Section.songs);
      _openSong(id);
    } else if ((live.bookId, live.chapter) case (final book?, final chapter?)) {
      await _ref.read(openChapterProvider.notifier).openAnywhere(book, chapter);
      section.goTo(Section.bible);
    }
  }
}
