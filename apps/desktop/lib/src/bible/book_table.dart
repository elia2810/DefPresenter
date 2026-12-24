import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/bible.dart';
import '../state/navigation.dart';
import '../widgets/panel_header.dart';
import 'book_grid.dart';
import 'version_menu.dart';

/// La tavola dei libri, con i colori dei gruppi.
class BookTable extends ConsumerStatefulWidget {
  const BookTable({super.key, required this.visit});

  /// Cambia ogni volta che si torna alla Bibbia: le caselle rientrano.
  final int visit;

  @override
  ConsumerState<BookTable> createState() => _BookTableState();
}

class _BookTableState extends ConsumerState<BookTable> {
  BookItem? _hovered;

  @override
  Widget build(BuildContext context) {
    final books = ref.watch(booksProvider).value ?? const <BookItem>[];
    final colors = context.colors;
    final hovered = _hovered;
    return LayoutBuilder(
      builder: (context, constraints) {
        final search = SearchField(
          hint: 'Cerca un libro',
          height: 48,
          focusNode: ref.watch(searchFocusProvider(Section.bible)),
          onChanged: ref.read(bookQueryProvider.notifier).set,
        );
        final heading = Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              hovered?.name ?? 'Scegli un libro',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyles.strong.copyWith(fontSize: 26, height: 1.2),
            ),
            Text(
              hovered != null
                  ? chapterCount(hovered)
                  : books.length == 1
                  ? '1 libro'
                  : '${books.length} libri',
              style: TextStyles.small.copyWith(color: colors.muted),
            ),
          ],
        );
        final roomy = constraints.maxWidth >= 720;
        return Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                spacing: 12,
                children: [
                  Expanded(child: heading),
                  ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 260),
                    child: const VersionMenu(),
                  ),
                  if (roomy) SizedBox(width: 280, child: search),
                ],
              ),
              if (!roomy)
                Padding(padding: const EdgeInsets.only(top: 12), child: search),
              const SizedBox(height: 4),
              Expanded(
                child: books.isEmpty
                    ? const EmptyMessage('Ancora nessuna Bibbia.')
                    : _grid(books),
              ),
            ],
          ),
        );
      },
    );
  }

  static const _gap = 6.0;
  static const _titleHeight = 44.0;
  static const _minCell = Size(60, 52);

  /// Con pochi libri le caselle non diventano enormi.
  static const _maxCell = Size(116, 116);

  Widget _grid(List<BookItem> books) {
    final grid = BookGrid.of(books);
    final matching = ref.watch(matchingBooksProvider).value;
    final open = ref.watch(openChapterProvider.select((c) => c?.bookId));
    return LayoutBuilder(
      builder: (context, constraints) {
        double fit(double space, int count, double least, double most) =>
            ((space - _gap * (count - 1)) / count).clamp(least, most);
        final width = fit(
          constraints.maxWidth,
          grid.columnCount,
          _minCell.width,
          _maxCell.width,
        );
        final height = fit(
          constraints.maxHeight - _titleHeight - _gap,
          grid.rowCount,
          _minCell.height,
          _maxCell.height,
        );
        final total = Size(
          grid.columnCount * (width + _gap) - _gap,
          _titleHeight + grid.rowCount * (height + _gap),
        );
        double left(int column) => column * (width + _gap);
        double top(int row) => _titleHeight + _gap + row * (height + _gap);

        final content = SizedBox.fromSize(
          size: total,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              for (final group in grid.groups)
                Positioned(
                  left: left(group.column) + 2,
                  width: left(group.columns.length) - _gap - 4,
                  bottom:
                      total.height -
                      top(grid.rowCount - group.height) +
                      _gap +
                      2,
                  child: Text(
                    group.label,
                    style: TextStyles.body.copyWith(
                      fontSize: 13,
                      height: 1.2,
                      color: context.colors.muted,
                    ),
                  ),
                ),
              for (final group in grid.groups)
                for (final (c, column) in group.columns.indexed)
                  for (final (r, (:number, :book)) in column.indexed)
                    Positioned(
                      key: ValueKey((widget.visit, book.id)),
                      left: left(group.column + c),
                      top: top(grid.rowCount - column.length + r),
                      width: width,
                      height: height,
                      child: RiseIn(
                        delay: Duration(
                          milliseconds: 120 + (group.column + c) * 35 + r * 20,
                        ),
                        child: BookCell(
                          number: number,
                          abbreviation: book.abbreviation,
                          name: book.name,
                          group: group.group,
                          selected: book.id == open,
                          dimmed: !(matching?.contains(book.id) ?? true),
                          onHover: (value) =>
                              setState(() => _hovered = value ? book : null),
                          onTap: () => ref
                              .read(openChapterProvider.notifier)
                              .openBook(book),
                        ),
                      ),
                    ),
            ],
          ),
        );
        // Se la finestra è piccola la tavola si scorre invece di stringersi.
        return SingleChildScrollView(
          clipBehavior: Clip.none,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            clipBehavior: Clip.none,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minWidth: constraints.maxWidth,
                minHeight: math.min(constraints.maxHeight, total.height),
              ),
              child: Align(
                alignment: Alignment.topCenter,
                widthFactor: 1,
                heightFactor: 1,
                child: content,
              ),
            ),
          ),
        );
      },
    );
  }
}
