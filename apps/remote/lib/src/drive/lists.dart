import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/drive.dart';
import '../state/link.dart';
import '../state/settings.dart';

/// Canti e libri tra cui scegliere, con la ricerca.
class Lists extends ConsumerWidget {
  const Lists({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final source = ref.watch(sourceProvider);
    final songs = source == Source.songs;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 14, 14, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              SegmentedSelector(
                expand: true,
                options: const {Source.bible: 'Bibbia', Source.songs: 'Canti'},
                value: source,
                onChanged: (to) {
                  FocusManager.instance.primaryFocus?.unfocus();
                  ref.read(sourceProvider.notifier).show(to);
                },
              ),
              // Ogni elenco tiene la sua ricerca.
              IndexedStack(
                index: source.index,
                children: [
                  ExcludeFocus(
                    excluding: songs,
                    child: SearchField(
                      hint: 'Cerca un libro',
                      height: 50,
                      onChanged: ref.read(bookQueryProvider.notifier).set,
                    ),
                  ),
                  ExcludeFocus(
                    excluding: !songs,
                    child: SearchField(
                      hint: 'Titolo o parole',
                      height: 50,
                      onChanged: ref.read(songQueryProvider.notifier).set,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        Expanded(
          child: ClipRect(
            child: PageSlide(
              index: source.index,
              pages: const [_Books(), _Songs()],
            ),
          ),
        ),
      ],
    );
  }
}

const _listPadding = EdgeInsets.fromLTRB(14, 4, 14, 16);

class _Songs extends ConsumerWidget {
  const _Songs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(songsProvider).value;
    final open = ref.watch(openItemProvider);
    final live = ref.watch(linkProvider.select((l) => l.live?.live?.songId));
    if (songs == null) return const SizedBox();
    if (songs.isEmpty) {
      return ref.watch(songQueryProvider).trim().isEmpty
          ? const _Empty(
              'Sul PC non ci sono ancora canti',
              'Si scrivono o si importano dal PC. Appena ci sono, compaiono '
                  'qui.',
            )
          : const _NotFound('Nessun canto trovato.');
    }
    return ListView.separated(
      padding: _listPadding,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: songs.length,
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (context, i) {
        final song = songs[i];
        final item = OpenSong(song.id, song.title, song.author);
        return ListRow(
          title: song.title,
          subtitle: song.author.isEmpty ? null : song.author,
          selected: open == item,
          live: live == song.id,
          onTap: () {
            FocusManager.instance.primaryFocus?.unfocus();
            ref.read(openItemProvider.notifier).open(item);
          },
        );
      },
    );
  }
}

class _Books extends ConsumerWidget {
  const _Books();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all = ref.watch(booksProvider).value;
    final found = ref.watch(foundBooksProvider);
    if (all == null) return const SizedBox();
    if (all.isEmpty) {
      return const _Empty(
        'Sul PC non c’è ancora una Bibbia',
        'Si importa dal PC, in Impostazioni, Libreria.',
      );
    }
    if (found.isEmpty) return const _NotFound('Nessun libro trovato.');
    final asList = ref.watch(settingsProvider.select((s) => s.bibleAsList));
    return asList ? _BookList(found) : _BookTable(found);
  }
}

void _openBook(WidgetRef ref, BookInfo book) {
  FocusManager.instance.primaryFocus?.unfocus();
  ref.read(openItemProvider.notifier).openBook(book);
}

int? _openBookId(WidgetRef ref) => ref.watch(
  openItemProvider.select((o) => o is OpenChapter ? o.book.id : null),
);

class _BookList extends ConsumerWidget {
  const _BookList(this.books);

  final List<BookInfo> books;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = _openBookId(ref);
    final live = ref.watch(linkProvider.select((l) => l.live?.live?.bookId));
    return ListView.separated(
      padding: _listPadding,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: books.length,
      separatorBuilder: (_, _) => const SizedBox(height: 4),
      itemBuilder: (context, i) {
        final book = books[i];
        final chapters = book.chapters.length;
        return ListRow(
          title: book.name,
          trailing: chapters == 1 ? '1 capitolo' : '$chapters capitoli',
          selected: book.id == open,
          live: book.id == live,
          onTap: () => _openBook(ref, book),
        );
      },
    );
  }
}

/// I libri raggruppati, con i colori dei gruppi. Quelli non riconosciuti
/// stanno in fondo.
class _BookTable extends ConsumerWidget {
  const _BookTable(this.books);

  final List<BookInfo> books;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final columns = FormFactor.of(context).isPhone ? 6 : 5;
    final open = _openBookId(ref);
    final groups = [
      for (final group in [...BookGroup.values, null])
        (group, books.where((b) => bookGroup(b.group) == group).toList()),
    ].where((g) => g.$2.isNotEmpty).toList();
    return ListView.separated(
      padding: _listPadding,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: groups.length,
      separatorBuilder: (_, _) => const SizedBox(height: 14),
      itemBuilder: (context, i) {
        final (group, books) = groups[i];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(
                group?.label ?? 'Altri libri',
                style: TextStyles.small.copyWith(color: context.colors.muted),
              ),
            ),
            for (var row = 0; row < books.length; row += columns)
              SizedBox(
                height: 50,
                child: Row(
                  spacing: 6,
                  children: [
                    for (var c = row; c < row + columns; c++)
                      Expanded(
                        child: c >= books.length
                            ? const SizedBox()
                            : BookCell(
                                abbreviation: books[c].abbreviation,
                                name: books[c].name,
                                group: group,
                                selected: books[c].id == open,
                                onTap: () => _openBook(ref, books[c]),
                              ),
                      ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

/// Il gruppo dal nome che usa il protocollo.
BookGroup? bookGroup(String? key) => switch (key) {
  'pentateuch' => BookGroup.pentateuch,
  'history' => BookGroup.history,
  'poetry' => BookGroup.poetry,
  'major_prophets' => BookGroup.majorProphets,
  'minor_prophets' => BookGroup.minorProphets,
  'gospels_and_acts' => BookGroup.gospelsAndActs,
  'paul' => BookGroup.paul,
  'other_letters' => BookGroup.otherLetters,
  _ => null,
};

class _Empty extends StatelessWidget {
  const _Empty(this.title, this.text);

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(26),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyles.strong.copyWith(fontSize: 20, height: 1.25),
          ),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyles.body.copyWith(color: context.colors.muted),
          ),
        ],
      ),
    ),
  );
}

class _NotFound extends StatelessWidget {
  const _NotFound(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 24),
    child: Text(
      text,
      style: TextStyles.body.copyWith(color: context.colors.muted),
    ),
  );
}
