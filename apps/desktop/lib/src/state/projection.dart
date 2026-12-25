import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'bible.dart';
import 'editor.dart';
import 'navigation.dart';
import 'songs.dart';

/// Cosa è in proiezione. Lo stato vero sta nel motore: qui arriva e basta.
final projectionProvider = StreamProvider<ProjectionState>(
  (ref) => ref.watch(engineProvider).states(),
);

final liveProvider = Provider<LiveContent?>(
  (ref) => ref.watch(projectionProvider).value?.live,
);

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

  /// Avanti. Se non c'è niente a schermo, comincia da ciò che è aperto.
  Future<void> next() async {
    final state = _state;
    if (state == null) return;
    if (state.live != null) {
      await _engine.next(state.rev);
      return;
    }
    switch (_ref.read(sectionProvider)) {
      case Section.songs:
        // Mentre si scrive, il canto aperto non si vede.
        if (_ref.read(editorProvider) != null) return;
        final id = _ref.read(openSongProvider);
        if (id != null) await _engine.showSong(id, 0);
      case Section.bible:
        final open = _ref.read(openChapterProvider);
        if (open != null) {
          await _engine.showChapter(open.bookId, open.number, 0);
        }
      case Section.settings:
        break;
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

  Future<void> clear() => _engine.clear();

  /// Riapre nella sua sezione ciò che è in proiezione.
  Future<void> openLive() async {
    final live = _state?.live;
    if (live == null) return;
    final section = _ref.read(sectionProvider.notifier);
    if (live.songId case final id?) {
      if (_ref.read(editorProvider) != null) return section.goTo(Section.songs);
      _ref.read(openSongProvider.notifier).open(id);
      section.goTo(Section.songs);
    } else if ((live.bookId, live.chapter) case (final book?, final chapter?)) {
      await _ref.read(openChapterProvider.notifier).openAnywhere(book, chapter);
      section.goTo(Section.bible);
    }
  }
}
