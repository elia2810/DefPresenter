import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../layout.dart';
import '../state/bible.dart';
import '../state/importer.dart';
import '../state/navigation.dart';
import '../state/projection.dart';
import '../state/settings.dart';
import '../widgets/block_list.dart';
import '../widgets/panel_header.dart';
import '../widgets/pane.dart';
import 'bible_text.dart';
import 'book_table.dart';
import 'version_menu.dart';

/// La Bibbia, con la tavola a colori oppure con un elenco uguale ai canti.
class BibleSection extends ConsumerStatefulWidget {
  const BibleSection({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  ConsumerState<BibleSection> createState() => _BibleSectionState();
}

class _BibleSectionState extends ConsumerState<BibleSection> {
  int _visit = 0;

  @override
  Widget build(BuildContext context) {
    ref.listen(sectionProvider, (_, section) {
      if (section == Section.bible) setState(() => _visit++);
    });
    final layout = widget.layout;
    final open = ref.watch(openChapterProvider) != null;
    final asList = ref.watch(settingsProvider.select((s) => s.bibleAsList));
    final empty = ref.watch(biblesProvider).value?.isEmpty ?? false;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (empty)
          MovingPanel(
            key: const ValueKey('vuoto'),
            rect: layout.welcome,
            child: const Pane(child: _NoBibles()),
          )
        else if (asList)
          MovingPanel(
            key: const ValueKey('elenco'),
            rect: layout.list(open: open),
            visible: !layout.singlePane || !open,
            hiddenOffset: const Offset(-60, 0),
            child: const Pane(child: _BookList()),
          )
        else ...[
          MovingPanel(
            key: const ValueKey('tavola'),
            rect: layout.table,
            // Le caselle stanno sulla pagina, senza un riquadro sotto.
            child: context.shape.isFlat
                ? Panel(child: BookTable(visit: _visit))
                : PageArea(child: BookTable(visit: _visit)),
          ),
          if (layout.text case final rect?)
            MovingPanel(
              key: const ValueKey('testo'),
              rect: rect,
              child: const Panel(child: BibleText()),
            ),
        ],
        if (asList && layout.fixedList && !open && !empty)
          MovingPanel(
            key: const ValueKey('niente'),
            rect: layout.detail,
            child: const Panel(child: SizedBox.expand()),
          ),
        if (asList)
          MovingPanel(
            key: const ValueKey('versetti'),
            rect: layout.detail,
            visible: open,
            hiddenOffset: const Offset(70, 0),
            child: const Pane(child: _OpenChapter()),
          ),
      ],
    );
  }
}

class _NoBibles extends ConsumerWidget {
  const _NoBibles();

  @override
  Widget build(BuildContext context, WidgetRef ref) => EmptyState(
    icon: IconPaths.bible,
    title: 'Ancora nessuna Bibbia',
    text:
        'Importa un file XML. Il formato viene riconosciuto da solo: Zefania, '
        'OSIS, OpenSong, Beblia o USFX.',
    actions: [
      AppButton(
        label: 'Importa una Bibbia',
        primary: true,
        onTap: ref.read(importerProvider.notifier).pickBible,
      ),
    ],
    note: 'Puoi anche trascinare il file sulla finestra.',
  );
}

class _BookList extends ConsumerWidget {
  const _BookList();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(booksProvider).value ?? const <BookItem>[];
    final matching = ref.watch(matchingBooksProvider).value;
    final open = ref.watch(openChapterProvider.select((c) => c?.bookId));
    final live = ref.watch(liveProvider.select((l) => l?.bookId));
    final shown = matching == null
        ? books
        : books.where((b) => matching.contains(b.id)).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (context.shape.isDense) const DeskBar(title: 'Libri'),
        // Nella Semplice la ricerca sta accanto ai nomi.
        if (context.shape.isDense)
          Padding(
            padding: context.shape(
              EdgeInsets.zero,
              const EdgeInsets.fromLTRB(10, 0, 10, 8),
              const EdgeInsets.all(8),
            ),
            child: SearchField(
              hint: 'Cerca un libro',
              focusNode: ref.watch(searchFocusProvider(Section.bible)),
              onChanged: ref.read(bookQueryProvider.notifier).set,
            ),
          ),
        Expanded(
          child: shown.isEmpty
              ? const EmptyMessage('Nessun libro trovato.')
              : ListView.separated(
                  padding: const EdgeInsets.only(bottom: 12),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) =>
                      SizedBox(height: context.shape(8, 0)),
                  itemBuilder: (context, i) => ListRow(
                    title: shown[i].name,
                    trailing: chapterCount(shown[i]),
                    selected: shown[i].id == open,
                    live: shown[i].id == live,
                    onTap: () => ref
                        .read(openChapterProvider.notifier)
                        .openBook(shown[i]),
                  ),
                ),
        ),
      ],
    );
  }
}

/// I pulsanti dei capitoli nella vista a elenco, quanti ce ne entrano.
class _Chapters extends ConsumerWidget {
  const _Chapters({required this.book, required this.selected});

  final BookItem book;
  final int? selected;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, constraints) {
      final least = context.shape(48.0, 34.0);
      final count = ((constraints.maxWidth + _gap) / (least + _gap))
          .floor()
          .clamp(1, 40);
      final width = (constraints.maxWidth - _gap * (count - 1)) / count;
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final chapter in book.chapters)
            SizedBox(
              // Un soffio in meno, così l'arrotondamento non manda a capo.
              width: width - 0.01,
              child: NumberButton(
                label: '$chapter',
                semanticLabel: 'Capitolo $chapter',
                selected: chapter == selected,
                onTap: () => ref
                    .read(openChapterProvider.notifier)
                    .openChapter(book.id, chapter),
              ),
            ),
        ],
      );
    },
  );
}

/// Il capitolo aperto dall'elenco, con i capitoli sopra ai versetti.
class _OpenChapter extends ConsumerStatefulWidget {
  const _OpenChapter();

  @override
  ConsumerState<_OpenChapter> createState() => _OpenChapterState();
}

class _OpenChapterState extends ConsumerState<_OpenChapter> {
  /// Resta visibile mentre il pannello si chiude o cambia capitolo.
  ChapterDetails? _chapter;

  @override
  Widget build(BuildContext context) {
    final open = ref.watch(openChapterProvider);
    if (open != null) {
      _chapter = ref.watch(chapterProvider(open)).value ?? _chapter;
    }
    final chapter = _chapter;
    if (chapter == null) return const SizedBox();
    final live = ref.watch(liveProvider);
    final book = (ref.watch(booksProvider).value ?? const <BookItem>[])
        .where((b) => b.id == chapter.bookId)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeader(
          title: chapter.title,
          subtitle: const VersionMenu(),
          closeLabel: 'Chiudi il libro',
          onClose: ref.read(openChapterProvider.notifier).close,
        ),
        if (book != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 156),
            child: SingleChildScrollView(
              key: ValueKey(book.id),
              padding: context.shape(
                const EdgeInsets.only(bottom: 16),
                const EdgeInsets.fromLTRB(12, 2, 12, 10),
              ),
              child: _Chapters(book: book, selected: open?.number),
            ),
          ),
        Expanded(
          child: BlockList(
            key: ValueKey((chapter.bookId, chapter.number)),
            slides: chapter.slides,
            liveIndex: live.isIn(chapter) ? live?.index : null,
            black: ref.watch(
              projectionProvider.select((s) => s.value?.black ?? false),
            ),
            grid: ref.watch(settingsProvider.select((s) => s.blocksInGrid)),
            onTap: (index) => ref
                .read(projectionCommandsProvider)
                .toggleVerse(chapter.bookId, chapter.number, index),
          ),
        ),
      ],
    );
  }
}
