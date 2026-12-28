import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'bible.dart';
import 'categories.dart';
import 'editor.dart';
import 'file_picker.dart';
import 'look.dart';
import 'picks.dart';
import 'setlist.dart';
import 'settings.dart';
import 'songs.dart';
import 'toast.dart';

final libraryProvider = Provider(LibraryActions.new);

/// Ciò che cambia la libreria, a parte scrivere un canto e importare.
class LibraryActions {
  LibraryActions(this._ref);

  final Ref _ref;

  Engine get _engine => _ref.read(engineProvider);
  ToastController get _toast => _ref.read(toastProvider.notifier);

  void refreshSongs() => _ref
    ..invalidate(songsProvider)
    ..invalidate(songCountProvider)
    ..invalidate(songProvider)
    ..invalidate(categoriesProvider)
    ..invalidate(setlistProvider)
    ..invalidate(themeUsesProvider);

  void refreshBibles() => _ref
    ..invalidate(biblesProvider)
    ..invalidate(activeBibleProvider);

  Future<void> duplicateSong(int id) async {
    final copy = await _toast.guard(
      'Non riesco a duplicare il canto',
      () => _engine.duplicateSong(id),
    );
    if (copy == null) return;
    refreshSongs();
    _ref.read(openSongProvider.notifier).open(copy);
  }

  Future<void> deleteSongs(List<int> ids) => _toast.guard(
    ids.length == 1
        ? 'Non riesco a eliminare il canto'
        : 'Non riesco a eliminare i canti',
    () async {
      try {
        for (final id in ids) {
          await _engine.deleteSong(id);
        }
      } finally {
        if (ids.contains(_ref.read(openSongProvider))) {
          _ref.read(openSongProvider.notifier).close();
        }
        _ref.read(songPicksProvider.notifier).stop();
        refreshSongs();
      }
    },
  );

  /// Crea una categoria, o ritrova quella che si chiama già così, e ci mette i
  /// canti. Restituisce il suo id.
  Future<int?> addCategory(String name, [List<int> songs = const []]) =>
      _toast.guard('Non riesco a creare la categoria', () async {
        final id = await _engine.addCategory(name);
        if (songs.isNotEmpty) {
          await _engine.categorize(id, songs, inside: true);
        }
        refreshSongs();
        return id;
      });

  /// Falso se non ci riesce, per esempio perché il nome è già usato.
  Future<bool> renameCategory(int id, String name) async {
    final done = await _toast.guard('Non riesco a cambiare il nome', () async {
      await _engine.renameCategory(id, name);
      return true;
    });
    refreshSongs();
    return done ?? false;
  }

  Future<void> deleteCategory(int id) =>
      _toast.guard('Non riesco a eliminare la categoria', () async {
        await _engine.deleteCategory(id);
        if (_ref.read(songGroupProvider).category == id) {
          _ref.read(songGroupProvider.notifier).show(SongGroup.all);
        }
        refreshSongs();
      });

  /// Mette i canti in una categoria, o li toglie.
  Future<void> categorize(int id, List<int> songs, {required bool inside}) =>
      _toast.guard('Non riesco a cambiare la categoria', () async {
        await _engine.categorize(id, songs, inside: inside);
        refreshSongs();
      });

  Future<void> deleteBible(int id) =>
      _toast.guard('Non riesco a rimuovere la Bibbia', () async {
        final books = await _engine.books(id);
        await _engine.deleteBible(id);
        final open = _ref.read(openChapterProvider)?.bookId;
        if (books.any((b) => b.id == open)) {
          _ref.read(openChapterProvider.notifier).close();
        }
        refreshBibles();
      });

  Future<void> saveCopy() =>
      _toast.guard('Non riesco a salvare la copia', () async {
        final day = DateTime.now().toIso8601String().split('T').first;
        final path = await _ref.read(filePickerProvider).saveCopy(day);
        if (path == null) return;
        await _engine.exportLibrary(path);
        _toast.show('Copia salvata', path);
      });

  /// Chiede il file e sostituisce tutto. Va chiamata dopo la conferma.
  Future<void> restoreCopy() =>
      _toast.guard('Non riesco a ripristinare la copia', () async {
        final path = await _ref.read(filePickerProvider).openCopy();
        if (path == null) return;
        await _engine.restoreLibrary(path);
        // Gli stessi numeri possono indicare canti e libri diversi.
        _ref.read(openSongProvider.notifier).close();
        _ref.read(songGroupProvider.notifier).show(SongGroup.all);
        _ref.read(songPicksProvider.notifier).stop();
        _ref.read(openChapterProvider.notifier).close();
        _ref.read(editorProvider.notifier).forgetId();
        refreshSongs();
        refreshBibles();
        await _ref.read(settingsProvider.notifier).reload();
        _toast.show('Libreria ripristinata', 'Canti, Bibbie e impostazioni.');
      });
}
