import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import '../text.dart';
import 'categories.dart';
import 'file_picker.dart';
import 'library.dart';
import 'toast.dart';

/// A che punto è un'importazione.
sealed class ImportStep {
  const ImportStep();
}

/// Si leggono i file.
class ReadingFiles extends ImportStep {
  const ReadingFiles(this.progress);

  final ImportProgress progress;
}

/// Si mostrano i canti trovati, e si decide cosa fare dei doppioni.
class ReviewingSongs extends ImportStep {
  const ReviewingSongs({
    required this.source,
    required this.songs,
    required this.choices,
    this.categories = const [],
    this.sameForAll = false,
    this.saving,
  });

  /// Per esempio "Cartella «Canti»". Vuoto se sono file sciolti.
  final String source;
  final List<ImportSong> songs;

  /// Una per canto. Conta solo per i doppioni.
  final List<DuplicateChoice> choices;
  final bool sameForAll;

  /// I nomi delle categorie in cui metterli, anche di quelle da creare.
  final List<String> categories;

  /// C'è mentre si salva.
  final ImportProgress? saving;

  int count(ImportStatus status) =>
      songs.where((s) => s.status == status).length;

  /// Quanti canti entreranno.
  int get entering {
    var total = 0;
    for (final (i, song) in songs.indexed) {
      if (song.status == ImportStatus.new_ ||
          (song.status == ImportStatus.different &&
              choices[i] != DuplicateChoice.skip)) {
        total++;
      }
    }
    return total;
  }

  /// C'è qualcosa da fare: anche solo mettere in una categoria canti che ci
  /// sono già.
  bool get canSave =>
      entering > 0 || (categories.isNotEmpty && count(ImportStatus.same) > 0);

  ReviewingSongs copyWith({
    List<DuplicateChoice>? choices,
    List<String>? categories,
    bool? sameForAll,
    ImportProgress? saving,
  }) => ReviewingSongs(
    source: source,
    songs: songs,
    choices: choices ?? this.choices,
    categories: categories ?? this.categories,
    sameForAll: sameForAll ?? this.sameForAll,
    saving: saving,
  );
}

/// Canti salvati, ma qualche file non è entrato: si dice quali e perché.
class ReportingFailures extends ImportStep {
  const ReportingFailures(this.result, this.failed);

  final ImportResult result;
  final List<ImportSong> failed;
}

/// Si mostra una Bibbia trovata.
class ReviewingBible extends ImportStep {
  const ReviewingBible(this.index, this.bible, {this.saving});

  final int index;
  final ImportBible bible;
  final ImportProgress? saving;
}

final importerProvider = NotifierProvider<Importer, ImportStep?>(Importer.new);

/// Porta un'importazione dai file scelti alla libreria, un passo alla volta.
/// Prima i canti, poi ogni Bibbia.
class Importer extends Notifier<ImportStep?> {
  FileImport? _job;
  ImportPreview? _preview;
  Timer? _ticker;

  /// Cosa è entrato finora, e dove.
  ImportResult? _songs;
  List<String> _categories = const [];
  final _bibles = <String>[];

  @override
  ImportStep? build() {
    ref.onDispose(() => _ticker?.cancel());
    return null;
  }

  ToastController get _toast => ref.read(toastProvider.notifier);

  Future<void> pickSongs() async =>
      start(await ref.read(filePickerProvider).songs());

  Future<void> pickFolder() async =>
      start([?await ref.read(filePickerProvider).folder()]);

  Future<void> pickBible() async =>
      start([?await ref.read(filePickerProvider).bible()]);

  /// Legge [paths], file o cartelle. Il contenuto si riconosce da solo.
  Future<void> start(List<String> paths) async {
    if (state != null || paths.isEmpty) return;
    _songs = null;
    _bibles.clear();
    state = const ReadingFiles(ImportProgress(done: 0, total: 0));
    try {
      final job = await ref.read(engineProvider).newImport();
      _job = job;
      _watch(() => state = ReadingFiles(job.progress));
      final preview = await job.read(paths);
      _ticker?.cancel();
      if (preview == null) return _finish();
      if (preview.songs.isEmpty && preview.bibles.isEmpty) {
        _toast.show('Niente da importare', 'La cartella è vuota.');
        return _finish();
      }
      _preview = preview;
      if (preview.songs.isEmpty) return _reviewBible(0);
      state = ReviewingSongs(
        source: _source(paths),
        songs: preview.songs,
        choices: List.filled(preview.songs.length, DuplicateChoice.keepBoth),
        categories: [?ref.read(openCategoryProvider)?.name],
      );
    } on Object catch (error) {
      _fail(error);
    }
  }

  void choose(int index, DuplicateChoice choice) {
    final step = state;
    if (step is! ReviewingSongs) return;
    state = step.copyWith(
      choices: step.sameForAll
          ? List.filled(step.songs.length, choice)
          : [
              for (final (i, old) in step.choices.indexed)
                i == index ? choice : old,
            ],
    );
  }

  /// Mette i canti anche in questa categoria, o ci ripensa.
  void toggleCategory(String name) {
    final step = state;
    if (step is! ReviewingSongs) return;
    state = step.copyWith(
      categories: step.categories.contains(name)
          ? [
              for (final other in step.categories)
                if (other != name) other,
            ]
          : [...step.categories, name],
    );
  }

  /// Accendendolo, tutti i doppioni prendono la scelta del primo.
  void setSameForAll(bool same) {
    final step = state;
    if (step is! ReviewingSongs) return;
    final first = step.songs.indexWhere(
      (s) => s.status == ImportStatus.different,
    );
    state = step.copyWith(
      sameForAll: same,
      choices: same && first >= 0
          ? List.filled(step.songs.length, step.choices[first])
          : null,
    );
  }

  Future<void> saveSongs() async {
    final step = state;
    final job = _job;
    if (step is! ReviewingSongs || step.saving != null || job == null) return;
    if (!step.canSave) return;
    state = step.copyWith(
      saving: ImportProgress(done: 0, total: step.entering),
    );
    try {
      _watch(() => state = step.copyWith(saving: job.progress));
      final result = await job.saveSongs(step.choices, step.categories);
      _ticker?.cancel();
      if (result == null) return _finish();
      _songs = result;
      _categories = step.categories;
      ref.read(libraryProvider).refreshSongs();
      final failed = [
        for (final s in step.songs)
          if (s.status == ImportStatus.failed) s,
      ];
      if (failed.isEmpty) return _reviewBible(0);
      state = ReportingFailures(result, failed);
    } on Object catch (error) {
      _fail(error);
    }
  }

  /// Passa oltre senza salvare i canti, o dopo aver letto cosa non è entrato.
  void skipSongs() => _reviewBible(0);

  Future<void> saveBible(String name, String abbreviation) async {
    final step = state;
    final job = _job;
    if (step is! ReviewingBible || step.saving != null || job == null) return;
    void show(ImportProgress progress) =>
        state = ReviewingBible(step.index, step.bible, saving: progress);
    show(const ImportProgress(done: 0, total: 0));
    try {
      _watch(() => show(job.progress));
      final id = await job.saveBible(step.index, name, abbreviation);
      _ticker?.cancel();
      if (id == null) return _finish();
      _bibles.add(name.trim());
      ref.read(libraryProvider).refreshBibles();
      _reviewBible(step.index + 1);
    } on Object catch (error) {
      _fail(error);
    }
  }

  /// Ferma tutto. Ciò che si stava salvando non resta a metà.
  void cancel() {
    final saving = switch (state) {
      ReadingFiles() => true,
      ReviewingSongs(:final saving) ||
      ReviewingBible(:final saving) => saving != null,
      _ => false,
    };
    _job?.cancel();
    // Se il lavoro è in corso, si chiude quando si ferma davvero.
    if (!saving) _finish();
  }

  void _reviewBible(int index) {
    final bibles = _preview?.bibles ?? const [];
    if (index < bibles.length) {
      state = ReviewingBible(index, bibles[index]);
    } else {
      _finish();
    }
  }

  void _finish() {
    _ticker?.cancel();
    _job = null;
    _preview = null;
    state = null;
    final songs = _songs;
    final entered = [
      if (songs != null && songs.added > 0)
        '${countOf(songs.added, 'canto', 'canti')} in più',
      if (songs != null && songs.replaced > 0)
        countOf(songs.replaced, 'canto sostituito', 'canti sostituiti'),
      ..._bibles,
    ];
    final into = _categories.map((name) => '«$name»').join(' e ');
    if (songs != null && into.isNotEmpty) {
      _toast.show(
        'Importazione finita',
        [
          ...entered.isEmpty ? ['Li avevi già tutti'] : entered,
          'canti messi in $into',
        ].join(', '),
      );
    } else if (entered.isNotEmpty) {
      _toast.show(
        'Importazione finita',
        '${entered.join(', ')}. Tutto è già cercabile e pronto da proiettare.',
      );
    }
    _songs = null;
    _categories = const [];
    _bibles.clear();
  }

  void _fail(Object error) {
    _finish();
    _toast.show('Importazione non riuscita', '$error');
  }

  void _watch(VoidCallback update) {
    _ticker?.cancel();
    _ticker = Timer.periodic(
      const Duration(milliseconds: 100),
      (_) => update(),
    );
  }

  static String _source(List<String> paths) {
    if (paths.length != 1 || !FileSystemEntity.isDirectorySync(paths.single)) {
      return '';
    }
    return 'Cartella «${fileName(paths.single)}»';
  }
}
