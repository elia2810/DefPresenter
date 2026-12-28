import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'categories.dart';
import 'library.dart';
import 'picks.dart';
import 'projection.dart';
import 'songs.dart';
import 'toast.dart';

/// Il canto che si sta scrivendo, com'era quando si è cominciato.
@immutable
class SongDraft {
  const SongDraft({
    required this.session,
    this.id,
    this.title = '',
    this.author = '',
    this.text = '',
  });

  /// Cambia ogni volta che si apre la scrittura.
  final int session;

  /// `null` se il canto è nuovo.
  final int? id;
  final String title;
  final String author;
  final String text;
}

final editorProvider = NotifierProvider<SongEditor, SongDraft?>(SongEditor.new);

class SongEditor extends Notifier<SongDraft?> {
  int _sessions = 0;

  @override
  SongDraft? build() => null;

  void create() {
    ref.read(songPicksProvider.notifier).stop();
    state = SongDraft(session: ++_sessions);
  }

  void edit(SongDetails song) {
    ref.read(songPicksProvider.notifier).stop();
    state = SongDraft(
      session: ++_sessions,
      id: song.id,
      title: song.title,
      author: song.author,
      text: song.text,
    );
  }

  /// Apre un canto e lo modifica, anche dall'elenco.
  Future<void> editById(int id) async {
    final song = await ref.read(engineProvider).song(id);
    if (song == null) return;
    ref.read(openSongProvider.notifier).open(id);
    edit(song);
  }

  void close() => state = null;

  /// Il canto non c'è più: ciò che si sta scrivendo diventa un canto nuovo.
  void forgetId() {
    final draft = state;
    if (draft?.id == null) return;
    state = SongDraft(
      session: draft!.session,
      title: draft.title,
      author: draft.author,
      text: draft.text,
    );
  }

  /// Salva e apre il canto. In caso di errore si resta nella scrittura.
  Future<void> save({
    required String title,
    required String author,
    required String text,
  }) async {
    final draft = state;
    if (draft == null) return;
    final toast = ref.read(toastProvider.notifier);
    final id = await toast.guard(
      'Non riesco a salvare il canto',
      () => ref
          .read(engineProvider)
          .saveSong(id: draft.id, title: title, author: author, text: text),
    );
    if (id == null) return;
    // Un canto nuovo entra nella categoria aperta.
    final category = ref.read(songGroupProvider).category;
    final library = ref.read(libraryProvider);
    if (draft.id == null && category != null) {
      await library.categorize(category, [id], inside: true);
    } else {
      library.refreshSongs();
    }
    ref.read(openSongProvider.notifier).open(id);
    close();
    if (draft.id != null && ref.read(liveProvider)?.songId == id) {
      toast.show(
        'Canto salvato',
        'A schermo resta la versione di prima, finché non lo riproietti.',
      );
    }
  }
}
