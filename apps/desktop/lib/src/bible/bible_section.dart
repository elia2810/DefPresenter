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
import '../widgets/section_button.dart';
import 'book_grid.dart';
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
            rect: layout.list(open: false),
            child: const Panel(child: _NoBibles()),
          )
        else if (asList)
          MovingPanel(
            key: const ValueKey('elenco'),
            rect: layout.list(open: open),
            visible: !layout.narrow || !open,
            hiddenOffset: const Offset(-60, 0),
            child: const Panel(child: _BookList()),
          )
        else ...[
          MovingPanel(
            key: const ValueKey('tavola'),
            rect: layout.full,
            visible: !open,
            hiddenScale: 0.92,
            child: Panel(child: BookTable(visit: _visit)),
          ),
          MovingPanel(
            key: const ValueKey('capitoli'),
            rect: layout.chapters,
            visible: open,
            hiddenOffset: const Offset(-50, 0),
            child: Panel(child: _BookCard(compact: layout.narrow)),
          ),
        ],
        MovingPanel(
          key: const ValueKey('versetti'),
          rect: asList ? layout.detail : layout.verses,
          visible: open,
          hiddenOffset: const Offset(70, 0),
          child: Panel(child: _OpenChapter(showChapters: asList)),
        ),
        SectionButton(
          layout: layout,
          left: false,
          target: Section.songs,
          icon: IconPaths.music,
          label: 'Torna ai canti',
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
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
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
                  padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
                  itemCount: shown.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 4),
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

/// Il libro aperto dalla tavola: una grande casella e i suoi capitoli.
class _BookCard extends ConsumerStatefulWidget {
  const _BookCard({required this.compact});

  final bool compact;

  @override
  ConsumerState<_BookCard> createState() => _BookCardState();
}

class _BookCardState extends ConsumerState<_BookCard> {
  NumberedBook? _last;

  @override
  Widget build(BuildContext context) {
    final open = ref.watch(openChapterProvider);
    final books = ref.watch(booksProvider).value ?? const <BookItem>[];
    final index = books.indexWhere((b) => b.id == open?.bookId);
    if (index >= 0) _last = (number: index + 1, book: books[index]);
    final last = _last;
    if (last == null) return const SizedBox();
    final (:number, :book) = last;
    final colors = context.colors;
    final group = groupOf(book);
    final ink = group == null ? colors.ink : colors.bookInk;
    final small = TextStyles.small.copyWith(color: ink);

    return Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          if (!widget.compact)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
              decoration: BoxDecoration(
                color: group == null ? colors.cardHover : colors.book(group),
                borderRadius: BorderRadius.circular(Metrics.blockRadius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('$number', style: small),
                      Text(chapterCount(book), style: small),
                    ],
                  ),
                  const SizedBox(height: 22),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      book.abbreviation,
                      style: TextStyles.strong.copyWith(
                        fontSize: 56,
                        height: 1,
                        color: ink,
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    book.name,
                    style: TextStyles.body.copyWith(fontSize: 18, color: ink),
                  ),
                ],
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey(book.id),
              padding: const EdgeInsets.all(3),
              child: _Chapters(
                book: book,
                selected: open?.number,
                columns: widget.compact ? null : 5,
              ),
            ),
          ),
          NumberButton(
            label: 'Torna alla tavola',
            height: 48,
            onTap: ref.read(openChapterProvider.notifier).close,
          ),
        ],
      ),
    );
  }
}

/// I pulsanti dei capitoli. Senza [columns] ce ne stanno quanti ce ne entrano.
class _Chapters extends ConsumerWidget {
  const _Chapters({required this.book, required this.selected, this.columns});

  final BookItem book;
  final int? selected;
  final int? columns;

  static const _gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, constraints) {
      final count =
          columns ??
          ((constraints.maxWidth + _gap) / (48 + _gap)).floor().clamp(1, 40);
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
                onTap: () =>
                    ref.read(openChapterProvider.notifier).openChapter(chapter),
              ),
            ),
        ],
      );
    },
  );
}

class _OpenChapter extends ConsumerStatefulWidget {
  const _OpenChapter({required this.showChapters});

  /// Nella vista a elenco i capitoli stanno qui, sopra ai versetti.
  final bool showChapters;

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
    final isLive =
        live?.bookId == chapter.bookId && live?.chapter == chapter.number;
    final book = (ref.watch(booksProvider).value ?? const <BookItem>[])
        .where((b) => b.id == chapter.bookId)
        .firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeader(
          title: chapter.title,
          subtitle: const VersionMenu(small: true),
          closeLabel: 'Chiudi il libro',
          onClose: ref.read(openChapterProvider.notifier).close,
        ),
        if (widget.showChapters && book != null)
          ConstrainedBox(
            constraints: const BoxConstraints(maxHeight: 156),
            child: SingleChildScrollView(
              key: ValueKey(book.id),
              padding: const EdgeInsets.fromLTRB(24, 3, 24, 12),
              child: _Chapters(book: book, selected: open?.number),
            ),
          ),
        Expanded(
          child: BlockList(
            key: ValueKey((chapter.bookId, chapter.number)),
            slides: chapter.slides,
            liveIndex: isLive ? live?.index : null,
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
