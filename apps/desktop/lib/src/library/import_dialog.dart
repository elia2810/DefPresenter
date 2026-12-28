import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../songs/category_choices.dart';
import '../state/bible.dart';
import '../state/categories.dart';
import '../state/importer.dart';
import '../text.dart';

/// La finestra dell'importazione, secondo il passo in cui si è.
class ImportDialog extends ConsumerWidget {
  const ImportDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final step = ref.watch(importerProvider);
    final importer = ref.read(importerProvider.notifier);
    return switch (step) {
      null => const SizedBox(),
      ReadingFiles(:final progress) => _Reading(progress),
      ReviewingSongs() => ModalLayer(
        key: const ValueKey('canti'),
        label: 'Importa canti',
        maxWidth: 780,
        onDismiss: importer.cancel,
        child: _Songs(step),
      ),
      ReportingFailures() => ModalLayer(
        key: const ValueKey('esito'),
        label: 'Importazione finita',
        maxWidth: 600,
        onDismiss: importer.skipSongs,
        child: _Failures(step),
      ),
      ReviewingBible() => ModalLayer(
        key: ValueKey(step.index),
        label: 'Importa una Bibbia',
        onDismiss: importer.cancel,
        child: _Bible(step),
      ),
    };
  }
}

/// Compare solo se la lettura dura abbastanza da accorgersene.
class _Reading extends ConsumerStatefulWidget {
  const _Reading(this.progress);

  final ImportProgress progress;

  @override
  ConsumerState<_Reading> createState() => _ReadingState();
}

class _ReadingState extends ConsumerState<_Reading> {
  late final Timer _timer;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _timer = Timer(
      const Duration(milliseconds: 300),
      () => setState(() => _shown = true),
    );
  }

  @override
  void dispose() {
    _timer.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return const SizedBox();
    final cancel = ref.read(importerProvider.notifier).cancel;
    return ModalLayer(
      label: 'Lettura dei file',
      maxWidth: 480,
      onDismiss: cancel,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Row(
          spacing: 12,
          children: [
            Expanded(child: Text(_progress('Leggo i file', widget.progress))),
            AppButton(label: 'Annulla', onTap: cancel),
          ],
        ),
      ),
    );
  }
}

String _progress(String what, ImportProgress progress) => progress.total > 1
    ? '$what, ${formatCount(progress.done)} di ${formatCount(progress.total)}…'
    : '$what…';

class _Heading extends StatelessWidget {
  const _Heading(this.title, this.detail);

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Semantics(header: true, child: Text(title, style: TextStyles.title)),
      Text(
        detail,
        style: TextStyles.body.copyWith(color: context.colors.muted),
      ),
    ],
  );
}

class _Songs extends ConsumerWidget {
  const _Songs(this.step);

  final ReviewingSongs step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final importer = ref.read(importerProvider.notifier);
    final duplicates = step.count(ImportStatus.different);
    final nothing = step.entering == 0 && duplicates == 0;
    // Quelli che ci sono già si possono ancora mettere in una categoria.
    final known = step.count(ImportStatus.same) > 0;
    final saving = step.saving;
    final names = {
      for (final c
          in ref.watch(categoriesProvider).value ?? const <CategoryItem>[])
        c.name,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 14),
          child: _Heading(
            !nothing
                ? 'Controlla prima di importare'
                : known
                ? 'Li hai già tutti'
                : 'Niente da importare',
            _summary(),
          ),
        ),
        Flexible(
          child: ListView.separated(
            shrinkWrap: step.songs.length < 30,
            padding: const EdgeInsets.fromLTRB(24, 2, 24, 16),
            itemCount: step.songs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => _SongRow(
              song: step.songs[i],
              choice: step.choices[i],
              onChoice: saving != null ? null : (c) => importer.choose(i, c),
            ),
          ),
        ),
        if (!nothing || known)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 14, 24, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                Text(
                  known
                      ? 'Metti nelle categorie anche quelli che hai già'
                      : 'Metti nelle categorie',
                  style: TextStyles.medium,
                ),
                // Con tante categorie si scorre: i canti devono restare in vista.
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 156),
                  child: SingleChildScrollView(
                    child: CategoryChoices(
                      enabled: saving == null,
                      isOn: (c) => step.categories.contains(c.name),
                      onToggle: (c) => importer.toggleCategory(c.name),
                      pending: [
                        for (final name in step.categories)
                          if (!names.contains(name)) name,
                      ],
                      onCreate: importer.toggleCategory,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 12,
            runSpacing: 12,
            children: [
              if (saving != null)
                Text(_progress('Importo i canti', saving))
              else if (duplicates > 1)
                Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 12,
                  children: [
                    AppSwitch(
                      value: step.sameForAll,
                      semanticLabel: 'Stessa scelta per tutti i doppioni',
                      onChanged: importer.setSameForAll,
                    ),
                    // Il nome lo dice già l'interruttore.
                    ExcludeSemantics(
                      child: Text(
                        'Stessa scelta per tutti i doppioni',
                        style: TextStyles.small,
                      ),
                    ),
                  ],
                )
              else
                const SizedBox(),
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 10,
                children: nothing && !known
                    ? [
                        AppButton(
                          label: 'Chiudi',
                          primary: true,
                          onTap: importer.skipSongs,
                        ),
                      ]
                    : [
                        AppButton(label: 'Annulla', onTap: importer.cancel),
                        AppButton(
                          label: nothing
                              ? 'Metti in categoria'
                              : 'Importa '
                                    '${countOf(step.entering, 'canto', 'canti')}',
                          primary: true,
                          onTap: saving != null || !step.canSave
                              ? null
                              : importer.saveSongs,
                        ),
                      ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// "Cartella «Canti», 7 file. 3 nuovi, 1 già presente, 1 non leggibile."
  String _summary() {
    final files = '${formatCount(step.songs.length)} file';
    final parts = [
      for (final (status, one, many) in const [
        (ImportStatus.new_, 'nuovo', 'nuovi'),
        (ImportStatus.same, 'già presente', 'già presenti'),
        (ImportStatus.different, 'da decidere', 'da decidere'),
        (ImportStatus.failed, 'non leggibile', 'non leggibili'),
      ])
        if (step.count(status) case final n when n > 0) countOf(n, one, many),
    ];
    final source = step.source.isEmpty ? files : '${step.source}, $files';
    return '$source. ${parts.join(', ')}.';
  }
}

class _SongRow extends StatelessWidget {
  const _SongRow({
    required this.song,
    required this.choice,
    required this.onChoice,
  });

  final ImportSong song;
  final DuplicateChoice choice;
  final ValueChanged<DuplicateChoice>? onChoice;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    Widget status(String text, Color color) => Padding(
      padding: const EdgeInsets.only(right: 8),
      child: Text(text, style: TextStyles.label.copyWith(color: color)),
    );
    return InfoRow(
      title: song.title,
      detail: importSongDetail(song),
      stackBelow: 520,
      trailing: [
        switch (song.status) {
          ImportStatus.new_ => status('Nuovo', colors.highlight),
          ImportStatus.same => status('Si salta', colors.muted),
          ImportStatus.failed => status('Non entra', colors.muted),
          ImportStatus.different => SegmentedSelector(
            onCard: true,
            options: const {
              DuplicateChoice.keepBoth: 'Tieni entrambi',
              DuplicateChoice.replace: 'Sostituisci',
              DuplicateChoice.skip: 'Salta',
            },
            value: choice,
            onChanged: (c) => onChoice?.call(c),
          ),
        },
      ],
    );
  }
}

/// "tre.xml, OpenLyrics, 6 slide" oppure perché il file non entra.
String importSongDetail(ImportSong song) => [
  // Il nome di un file che non entra è già il titolo.
  if (song.status != ImportStatus.failed)
    [
      song.file,
      if (song.format.isNotEmpty) song.format,
      switch (song.status) {
        ImportStatus.same => 'identico a quello che hai',
        ImportStatus.different => 'stesso titolo ma testo diverso',
        _ => '${song.slides} slide',
      },
    ].join(', '),
  ...song.notes,
].join('\n');

class _Failures extends ConsumerWidget {
  const _Failures(this.step);

  final ReportingFailures step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final result = step.result;
    final parts = [
      countOf(result.added, 'canto aggiunto', 'canti aggiunti'),
      if (result.replaced > 0)
        countOf(result.replaced, 'sostituito', 'sostituiti'),
      if (result.skipped > 0) countOf(result.skipped, 'saltato', 'saltati'),
    ];
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 14),
          child: _Heading('Importazione finita', '${parts.join(', ')}.'),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
          child: Text(
            step.failed.length == 1 ? 'Non è entrato' : 'Non sono entrati',
            style: TextStyles.medium,
          ),
        ),
        Flexible(
          child: ListView.separated(
            shrinkWrap: step.failed.length < 30,
            padding: const EdgeInsets.symmetric(horizontal: 24),
            itemCount: step.failed.length,
            separatorBuilder: (_, _) => const SizedBox(height: 8),
            itemBuilder: (context, i) => InfoRow(
              title: step.failed[i].title,
              detail: importSongDetail(step.failed[i]),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 14, 24, 20),
          child: Align(
            alignment: Alignment.centerRight,
            child: AppButton(
              label: 'Chiudi',
              primary: true,
              onTap: ref.read(importerProvider.notifier).skipSongs,
            ),
          ),
        ),
      ],
    );
  }
}

class _Bible extends ConsumerStatefulWidget {
  const _Bible(this.step);

  final ReviewingBible step;

  @override
  ConsumerState<_Bible> createState() => _BibleState();
}

class _BibleState extends ConsumerState<_Bible> {
  late final _name = TextEditingController(text: widget.step.bible.name);
  late final _short = TextEditingController(
    text: widget.step.bible.abbreviation,
  );

  @override
  void dispose() {
    _name.dispose();
    _short.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final bible = widget.step.bible;
    final saving = widget.step.saving;
    final importer = ref.read(importerProvider.notifier);
    final present = ref.watch(biblesProvider).value ?? const [];
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: ListenableBuilder(
        listenable: _name,
        builder: (context, _) {
          final name = _name.text.trim().toLowerCase();
          final known = present.any((b) => b.name.toLowerCase() == name);
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 16,
            children: [
              _Heading(
                'Controlla prima di importare',
                '${bible.file}, formato ${bible.format}',
              ),
              Row(
                spacing: 12,
                children: [
                  Expanded(
                    flex: 3,
                    child: AppField(label: 'Nome', controller: _name),
                  ),
                  Expanded(
                    child: AppField(label: 'Sigla', controller: _short),
                  ),
                ],
              ),
              Row(
                spacing: 8,
                children: [
                  _Count(bible.books, 'libro', 'libri'),
                  _Count(bible.chapters, 'capitolo', 'capitoli'),
                  _Count(bible.verses, 'versetto', 'versetti'),
                ],
              ),
              if (known || bible.problems.isNotEmpty)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 8,
                  children: [
                    Text('Da sapere', style: TextStyles.medium),
                    if (known)
                      const InfoRow(
                        title: 'Hai già una Bibbia con questo nome',
                        detail: 'Restano tutte e due, puoi cambiarle il nome',
                      ),
                    for (final problem in bible.problems)
                      InfoRow(
                        title: problem.title,
                        detail: problem.consequence,
                      ),
                  ],
                ),
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: Text(
                      saving == null
                          ? ''
                          : _progress('Importo i libri', saving),
                    ),
                  ),
                  AppButton(label: 'Annulla', onTap: importer.cancel),
                  AppButton(
                    label: 'Importa la Bibbia',
                    primary: true,
                    onTap: saving != null || name.isEmpty
                        ? null
                        : () => importer.saveBible(_name.text, _short.text),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _Count extends StatelessWidget {
  const _Count(this.count, this.one, this.many);

  final int count;
  final String one;
  final String many;

  @override
  Widget build(BuildContext context) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      decoration: BoxDecoration(
        color: context.colors.card,
        borderRadius: BorderRadius.circular(context.shape.card),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            formatCount(count),
            style: TextStyles.strong.copyWith(fontSize: 26, height: 1.2),
          ),
          Text(
            count == 1 ? one : many,
            style: TextStyles.small.copyWith(color: context.colors.muted),
          ),
        ],
      ),
    ),
  );
}
