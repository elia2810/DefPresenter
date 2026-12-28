import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/bible.dart';
import '../state/navigation.dart';
import '../state/projection.dart';
import 'book_group.dart';
import 'cell_pages.dart';
import 'number_grid.dart';

/// La tavola: tutti i libri, sotto i capitoli del libro scelto e i versetti del
/// capitolo scelto.
///
/// Un clic sceglie, un doppio clic su un versetto lo proietta.
class BookTable extends ConsumerWidget {
  const BookTable({super.key, required this.visit});

  /// Cambia ogni volta che si torna alla Bibbia: le caselle rientrano.
  final int visit;

  static const _columns = 11;
  static const _space = 10.0;

  /// Libri, capitoli e versetti non diventano più bassi di così.
  static const _leastBook = 28.0;
  static const _leastNumbers = 2 * 34 + CellPages.gap;

  /// Con pochi libri le caselle non diventano enormi.
  static const _mostBook = 72.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final books = ref.watch(booksProvider).value ?? const <BookItem>[];
    if (books.isEmpty) return const SizedBox();
    final rows = (books.length / _columns).ceil();
    double booksHeight(double cell) => rows * (cell + CellPages.gap);

    final desk = context.shape.isDesk;
    final edge = context.shape(14.0, 4.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (desk)
          const _Heading()
        else
          const Padding(
            padding: EdgeInsets.fromLTRB(14, 14, 14, _space),
            child: _Heading(),
          ),
        Expanded(
          child: Padding(
            padding: EdgeInsets.fromLTRB(edge, desk ? edge : 0, edge, edge),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final least = booksHeight(_leastBook) + _space + _leastNumbers;
                final height = math.max(constraints.maxHeight, least);
                final top = (height * 0.53).clamp(
                  booksHeight(_leastBook),
                  booksHeight(_mostBook),
                );
                final bookCell = Size(
                  constraints.maxWidth / _columns - CellPages.gap,
                  top / rows - CellPages.gap,
                );
                final table = SizedBox(
                  height: height,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: _space,
                    children: [
                      SizedBox(
                        height: top,
                        child: CellGrid(
                          columns: _columns,
                          rows: rows,
                          at: (i) => i < books.length
                              ? _book(ref, books[i], i, bookCell)
                              : const SizedBox(),
                        ),
                      ),
                      const Expanded(child: _Numbers()),
                    ],
                  ),
                );
                // Se la finestra è bassa la tavola si scorre.
                return height > constraints.maxHeight
                    ? SingleChildScrollView(child: table)
                    : table;
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _book(WidgetRef ref, BookItem book, int index, Size cell) => RiseIn(
    key: ValueKey((visit, book.id)),
    delay: Duration(
      milliseconds: 80 + index ~/ _columns * 40 + index % _columns * 15,
    ),
    child: Consumer(
      builder: (context, ref, _) => GridCell(
        label: book.abbreviation,
        // Il nome intero solo dove si legge.
        name: cell.width >= 62 && cell.height >= 38 ? book.name : null,
        semanticLabel: book.name,
        group: groupOf(book),
        shade: CellShade.book,
        fontSize: cell.width >= 62 ? 20 : 16,
        selected: ref.watch(
          shownChapterProvider.select((c) => c?.bookId == book.id),
        ),
        dimmed: ref.watch(
          matchingBooksProvider.select(
            (found) => !(found.value?.contains(book.id) ?? true),
          ),
        ),
        onTap: () => ref.read(openChapterProvider.notifier).openBook(book),
      ),
    ),
  );
}

/// Cosa è scelto, e la ricerca di un libro.
class _Heading extends ConsumerWidget {
  const _Heading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slide = ref.watch(selectedSlideProvider);
    final chapter = ref.watch(shownDetailsProvider);
    if (context.shape.isDesk) {
      return DeskBar(
        title: slide?.reference ?? chapter?.title ?? '',
        actions: [
          SizedBox(
            width: 220,
            child: SearchField(
              hint: 'Cerca un libro',
              focusNode: ref.watch(searchFocusProvider(Section.bible)),
              onChanged: ref.read(bookQueryProvider.notifier).set,
            ),
          ),
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        spacing: 12,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(left: 6),
              child: Semantics(
                header: true,
                child: Text(
                  slide?.reference ?? chapter?.title ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyles.strong.copyWith(fontSize: 24, height: 1.2),
                ),
              ),
            ),
          ),
          SizedBox(
            width: math.min(270, constraints.maxWidth * 0.45),
            child: SearchField(
              hint: 'Cerca un libro',
              height: 48,
              focusNode: ref.watch(searchFocusProvider(Section.bible)),
              onChanged: ref.read(bookQueryProvider.notifier).set,
            ),
          ),
        ],
      ),
    );
  }
}

/// I capitoli a sinistra e i versetti a destra, con il colore del libro.
class _Numbers extends ConsumerWidget {
  const _Numbers();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(shownChapterProvider);
    final books = ref.watch(booksProvider).value ?? const <BookItem>[];
    final book = books.where((b) => b.id == shown?.bookId).firstOrNull;
    final chapter = ref.watch(shownDetailsProvider);
    if (shown == null || book == null) return const SizedBox();
    final group = groupOf(book);
    final slides = chapter?.slides ?? const <SlideData>[];
    final selected = ref.watch(selectedVerseProvider);
    final live = ref.watch(liveProvider);
    final liveIndex = chapter != null && live.isIn(chapter)
        ? live!.index
        : null;
    final commands = ref.watch(projectionCommandsProvider);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Expanded(
          child: NumberGrid(
            key: ValueKey(book.id),
            name: 'Capitoli',
            count: book.chapters.length,
            focus: book.chapters.indexOf(shown.number),
            cell: (i, fontSize) {
              final number = book.chapters[i];
              return GridCell(
                key: ValueKey(number),
                label: '$number',
                semanticLabel: 'Capitolo $number',
                group: group,
                shade: CellShade.chapter,
                fontSize: fontSize,
                selected: number == shown.number,
                onTap: () => ref
                    .read(openChapterProvider.notifier)
                    .openChapter(book.id, number),
              );
            },
          ),
        ),
        Expanded(
          child: NumberGrid(
            key: ValueKey((chapter?.bookId, chapter?.number)),
            name: 'Versetti',
            count: slides.length,
            focus: liveIndex ?? selected,
            leastColumns: 6,
            cell: (i, fontSize) => GridCell(
              key: ValueKey(i),
              label: verseNumber(slides[i]),
              semanticLabel: slides[i].label,
              group: group,
              shade: CellShade.verse,
              fontSize: fontSize,
              selected: i == selected,
              live: i == liveIndex,
              onTap: () => ref.read(selectedVerseProvider.notifier).select(i),
              onDoubleTap: () => commands.showVerse(chapter!, i),
            ),
          ),
        ),
      ],
    );
  }
}
