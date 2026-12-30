import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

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
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 8,
          children: [
            TitleStrip<Source>(
              second: true,
              titles: {for (final s in Source.values) s: s.label},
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
                  excluding: !songs,
                  child: SearchField(
                    hint: 'Titolo o parole',
                    height: 50,
                    onChanged: ref.read(songQueryProvider.notifier).set,
                  ),
                ),
                ExcludeFocus(
                  excluding: songs,
                  child: SearchField(
                    hint: 'Cerca un libro',
                    height: 50,
                    onChanged: ref.read(bookQueryProvider.notifier).set,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 10),
        Expanded(
          child: ClipRect(
            child: PageSlide(
              index: source.index,
              pages: const [_Songs(), _Books()],
            ),
          ),
        ),
      ],
    );
  }
}

const _listPadding = EdgeInsets.only(bottom: 14);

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
      separatorBuilder: (_, _) => const SizedBox(height: 8),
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
        'Si importa dal PC, in Impostazioni, Canti e Bibbia.',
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
      separatorBuilder: (_, _) => const SizedBox(height: 8),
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

/// I libri con i colori dei gruppi, nell'ordine della Bibbia.
class _BookTable extends ConsumerWidget {
  const _BookTable(this.books);

  final List<BookInfo> books;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = _openBookId(ref);
    return GridView.builder(
      padding: _listPadding,
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 5,
        mainAxisSpacing: 6,
        crossAxisSpacing: 6,
        mainAxisExtent: MediaQuery.textScalerOf(context).scale(36) + 22,
      ),
      itemCount: books.length,
      itemBuilder: (context, i) => BookCell(
        abbreviation: books[i].abbreviation,
        name: books[i].name,
        showName: true,
        group: bookGroup(books[i].group),
        selected: books[i].id == open,
        onTap: () => _openBook(ref, books[i]),
      ),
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
    padding: const EdgeInsets.symmetric(vertical: 20),
    child: Text(
      text,
      style: TextStyles.body.copyWith(color: context.colors.muted),
    ),
  );
}
