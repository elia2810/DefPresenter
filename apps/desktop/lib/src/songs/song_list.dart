import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../layout.dart';
import '../library/import_menu.dart';
import '../state/categories.dart';
import '../state/navigation.dart';
import '../state/picks.dart';
import '../state/projection.dart';
import '../state/setlist.dart';
import '../state/songs.dart';
import '../widgets/panel_header.dart';
import 'category_list.dart';
import 'picked_songs.dart';
import 'setlist_panel.dart';
import 'song_drag.dart';
import 'song_menu.dart';

/// L'elenco dei canti, con la ricerca e le categorie.
class SongList extends ConsumerStatefulWidget {
  const SongList({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  ConsumerState<SongList> createState() => _SongListState();
}

class _SongListState extends ConsumerState<SongList> {
  final _opened = Stopwatch()..start();

  /// All'apertura le righe entrano una dopo l'altra. Dopo, quelle che compaiono
  /// scorrendo o cercando sono già al loro posto.
  bool get _entering => _opened.elapsedMilliseconds < 1500;

  /// Sotto questa larghezza la colonna delle categorie diventa un menu.
  static const _roomForColumn = 620.0;
  static const _column = 218.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => _content(
      context,
      column: !context.shape.isDesk && constraints.maxWidth >= _roomForColumn,
    ),
  );

  /// [column] dice se le categorie stanno qui, accanto ai canti.
  Widget _content(BuildContext context, {required bool column}) {
    final layout = widget.layout;
    final shape = context.shape;
    final category = ref.watch(openCategoryProvider);
    final categories =
        ref.watch(categoriesProvider).value ?? const <CategoryItem>[];
    // Con il suo riquadro la scaletta non serve anche qui.
    final setlistHere = layout.under == null;
    final setlist =
        setlistHere && ref.watch(songGroupProvider.select((g) => g.isSetlist));
    final menu =
        !column &&
        layout.categories == null &&
        (setlistHere || categories.isNotEmpty);
    final picking =
        !layout.fixedList &&
        ref.watch(songPicksProvider.select((picks) => picks != null));

    final search = SearchField(
      hint: 'Titolo o parole',
      focusNode: ref.watch(searchFocusProvider(Section.songs)),
      onChanged: ref.read(songQueryProvider.notifier).set,
    );
    final add = AddSongMenu(
      anchor: (context, open) => AppButton(
        icon: IconPaths.add,
        semanticLabel: 'Aggiungi un canto',
        height: 52,
        onTap: open,
      ),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shape.isDesk)
          DeskBar(
            title: setlist ? 'Scaletta' : ref.watch(groupTitleProvider),
            actions: [if (category != null) _more(category), add],
          ),
        Padding(
          padding: shape(
            const EdgeInsets.fromLTRB(20, 20, 20, 12),
            const EdgeInsets.all(8),
          ),
          child: shape.isDesk
              ? search
              : Row(
                  spacing: 8,
                  children: [
                    Expanded(child: search),
                    add,
                  ],
                ),
        ),
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (column)
                SizedBox(
                  width: _column,
                  child: CategoryList(setlist: setlistHere),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    if (menu)
                      Padding(
                        padding: shape(
                          const EdgeInsets.fromLTRB(20, 0, 20, 8),
                          const EdgeInsets.fromLTRB(8, 0, 8, 8),
                        ),
                        child: Row(
                          spacing: 8,
                          children: [
                            Expanded(child: GroupMenu(setlist: setlistHere)),
                            if (setlist)
                              const ClearSetlistButton()
                            else if (category != null && !shape.isDesk)
                              _more(category),
                          ],
                        ),
                      ),
                    if (column)
                      _heading(
                        context,
                        category,
                        picking: picking,
                        setlist: setlist,
                      ),
                    Expanded(
                      child: setlist
                          ? const SetlistView()
                          : _songs(context, category, wide: column),
                    ),
                    if (picking) const PicksBar(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _more(CategoryItem category) => CategoryMenu(
    category: category,
    anchor: (context, open) => NumberButton(
      icon: IconPaths.more,
      semanticLabel: 'Altre azioni sulla categoria',
      onTap: open,
    ),
  );

  Widget _heading(
    BuildContext context,
    CategoryItem? category, {
    required bool picking,
    required bool setlist,
  }) => Padding(
    padding: const EdgeInsets.fromLTRB(20, 0, 20, 10),
    child: Row(
      spacing: 8,
      children: [
        // Alta come i pulsanti anche quando non ci sono.
        const SizedBox(height: Metrics.touch),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              picking
                  ? 'Scegli i canti'
                  : setlist
                  ? 'Scaletta'
                  : ref.watch(groupTitleProvider),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyles.heading,
            ),
          ),
        ),
        if (setlist)
          const ClearSetlistButton()
        else if (!picking) ...[
          if (category != null) ...[
            NumberButton(
              label: 'Aggiungi canti',
              onTap: () => _fill(category.id),
            ),
            _more(category),
          ],
          NumberButton(
            label: 'Seleziona',
            onTap: ref.read(songPicksProvider.notifier).start,
          ),
        ],
      ],
    ),
  );

  void _fill(int category) => ref
      .read(categoryRequestProvider.notifier)
      .open(FillingCategory(category));

  Widget _songs(
    BuildContext context,
    CategoryItem? category, {
    required bool wide,
  }) {
    final shape = context.shape;
    final songs = ref.watch(songsProvider);
    final found = songs.value;
    if (found == null) {
      return EmptyMessage(songs.hasError ? '${songs.error}' : '');
    }
    if (found.isEmpty) {
      if (category == null || ref.watch(songQueryProvider).trim().isNotEmpty) {
        return const EmptyMessage('Nessun canto trovato.');
      }
      return ListView(
        children: [
          const EmptyMessage(
            'Qui non c’è ancora nessun canto. Aggiungili, oppure trascinali '
            'sul nome della categoria.',
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: shape(36, 12)),
            child: Align(
              alignment: Alignment.centerLeft,
              child: AppButton(
                label: 'Aggiungi canti',
                primary: true,
                onTap: () => _fill(category.id),
              ),
            ),
          ),
        ],
      );
    }
    return ListView.separated(
      padding: shape(const EdgeInsets.fromLTRB(20, 4, 20, 20), EdgeInsets.zero),
      itemCount: found.length,
      separatorBuilder: (_, _) => SizedBox(height: shape(4, 0)),
      itemBuilder: (context, i) => RiseIn(
        key: ValueKey(found[i].id),
        index: i,
        delay: const Duration(milliseconds: 350),
        animate: _entering,
        child: _SongRow(
          song: found[i],
          listed: found,
          wide: wide,
          stays: !widget.layout.fixedList,
        ),
      ),
    );
  }
}

class _SongRow extends ConsumerWidget {
  const _SongRow({
    required this.song,
    required this.listed,
    required this.wide,
    required this.stays,
  });

  final SongItem song;

  /// Tutto l'elenco, per scegliere più canti di fila.
  final List<SongItem> listed;

  /// C'è posto per i nomi delle categorie.
  final bool wide;

  /// Mentre si scelgono più canti ogni riga ha la sua casella.
  final bool stays;

  void _tap(WidgetRef ref) {
    final keyboard = HardwareKeyboard.instance;
    final picked = ref
        .read(songPicksProvider.notifier)
        .click(
          song.id,
          [for (final other in listed) other.id],
          add: keyboard.isControlPressed,
          range: keyboard.isShiftPressed,
          stays: stays,
        );
    if (!picked) ref.read(openSongProvider.notifier).open(song.id);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = song.id;
    final picks = ref.watch(songPicksProvider);
    final picked = picks?.contains(id) ?? false;
    // Con più canti scelti, menu e trascinamento valgono per tutti.
    final ids = picked && picks!.length > 1 ? picks : [id];
    final place = ref.watch(setlistIdsProvider.select((s) => s.indexOf(id)));
    final opened = ref.watch(songGroupProvider.select((g) => g.category));
    // Quella aperta la dice già il titolo.
    final categories = [
      for (final c
          in ref.watch(categoriesProvider).value ?? const <CategoryItem>[])
        if (c.id != opened && song.categories.contains(c.id)) c,
    ];
    return DraggableSong(
      ids: ids,
      title: song.title,
      sideways: true,
      child: SongMenu(
        ids: ids,
        categories: ids.length == 1
            ? song.categories.toSet()
            : ref.watch(pickedCategoriesProvider),
        alignEnd: false,
        anchor: (context, menu) => ListRow(
          leading: stays && picks != null ? CheckMark(picked) : null,
          title: song.title,
          subtitle: song.author.isEmpty ? null : song.author,
          selected: picks == null || stays
              ? picks == null && ref.watch(openSongProvider) == id
              : picked,
          live: ref.watch(liveProvider.select((l) => l?.songId)) == id,
          marks: wide
              ? [
                  for (final c in categories.take(2)) _CategoryName(c),
                  if (categories.length > 2)
                    Text(
                      '+${categories.length - 2}',
                      style: TextStyles.small.copyWith(
                        color: context.colors.muted,
                      ),
                    ),
                ]
              : [
                  for (final c in categories.take(4))
                    Semantics(label: c.name, child: CategoryMark(c.color)),
                ],
          action: stays && picks != null
              ? null
              : RowAction(
                  icon: place < 0 ? IconPaths.add : IconPaths.check,
                  active: place >= 0,
                  semanticLabel: place < 0
                      ? 'Aggiungi alla scaletta: ${song.title}'
                      : 'È in scaletta, toglilo: ${song.title}',
                  onTap: () => ref.read(setlistProvider.notifier).toggle(id),
                ),
          onTap: () => _tap(ref),
          // Il canto resta quello aperto: il menu è di questa riga.
          onSecondaryTap: menu,
        ),
      ),
    );
  }
}

class _CategoryName extends StatelessWidget {
  const _CategoryName(this.category);

  final CategoryItem category;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(maxWidth: 136),
    padding: const EdgeInsets.only(left: 6),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        CategoryMark(category.color),
        Flexible(
          child: Text(
            category.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyles.small.copyWith(color: context.colors.muted),
          ),
        ),
      ],
    ),
  );
}
