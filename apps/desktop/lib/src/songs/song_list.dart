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

  @override
  Widget build(BuildContext context) {
    final layout = widget.layout;
    final shape = context.shape;
    final category = ref.watch(openCategoryProvider);
    final categories =
        ref.watch(categoriesProvider).value ?? const <CategoryItem>[];
    // Con il suo riquadro la scaletta non serve anche qui.
    final setlistHere = layout.under == null;
    final setlist =
        setlistHere && ref.watch(songGroupProvider.select((g) => g.isSetlist));
    final picking =
        !layout.fixedList &&
        ref.watch(songPicksProvider.select((picks) => picks != null));
    final songs = Expanded(
      child: setlist ? const SetlistView() : _songs(context, category),
    );
    if (!shape.isDense) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          _groups(context, category, setlist: setlist, here: setlistHere),
          songs,
          if (picking) const PicksBar(),
        ],
      );
    }
    final menu =
        layout.categories == null && (setlistHere || categories.isNotEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskBar(
          title: setlist ? 'Scaletta' : ref.watch(groupTitleProvider),
          actions: [
            if (category != null) _more(category),
            AddSongMenu(
              anchor: (context, open) => NumberButton(
                icon: IconPaths.add,
                semanticLabel: 'Aggiungi un canto',
                onTap: open,
              ),
            ),
          ],
        ),
        Padding(
          padding: shape(
            EdgeInsets.zero,
            const EdgeInsets.fromLTRB(10, 0, 10, 8),
            const EdgeInsets.all(8),
          ),
          child: SearchField(
            hint: 'Titolo o parole',
            focusNode: ref.watch(searchFocusProvider(Section.songs)),
            onChanged: ref.read(songQueryProvider.notifier).set,
          ),
        ),
        if (menu)
          Padding(
            padding: shape(
              EdgeInsets.zero,
              const EdgeInsets.fromLTRB(10, 0, 10, 8),
              const EdgeInsets.fromLTRB(8, 0, 8, 8),
            ),
            child: Row(
              spacing: 8,
              children: [
                Expanded(child: GroupMenu(setlist: setlistHere)),
                if (setlist) const ClearSetlistButton(),
              ],
            ),
          ),
        songs,
        if (picking) const PicksBar(),
      ],
    );
  }

  /// Nella Semplice le categorie sono in fila sopra ai canti, con ciò che si può
  /// fare a destra.
  Widget _groups(
    BuildContext context,
    CategoryItem? category, {
    required bool setlist,
    required bool here,
  }) {
    if (ref.watch(songPicksProvider) != null) {
      return SizedBox(
        height: Metrics.touch,
        child: Align(
          alignment: Alignment.centerLeft,
          child: Text('Scegli i canti', style: TextStyles.heading),
        ),
      );
    }
    final actions = [
      if (setlist)
        const ClearSetlistButton()
      else ...[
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
    ];
    if (widget.layout.narrow) {
      return CategoryChips(setlist: here, after: actions);
    }
    return Row(
      spacing: 8,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: CategoryChips(setlist: here)),
        ...actions,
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

  void _fill(int category) => ref
      .read(categoryRequestProvider.notifier)
      .open(FillingCategory(category));

  Widget _songs(BuildContext context, CategoryItem? category) {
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
            padding: EdgeInsets.symmetric(horizontal: shape(0, 16, 12)),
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
    Widget row(int i) => RiseIn(
      key: ValueKey(found[i].id),
      index: i,
      animate: _entering,
      child: _SongRow(
        song: found[i],
        listed: found,
        stays: !widget.layout.fixedList,
      ),
    );
    if (shape.isDense) {
      return ListView.builder(
        padding: const EdgeInsets.only(bottom: 8),
        itemCount: found.length,
        itemBuilder: (context, i) => row(i),
      );
    }
    return LayoutBuilder(
      builder: (context, constraints) => GridView.builder(
        padding: const EdgeInsets.only(bottom: 12),
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
          crossAxisCount: constraints.maxWidth >= 640 ? 2 : 1,
          crossAxisSpacing: 12,
          mainAxisSpacing: 10,
          // Cresce con le scritte ingrandite da Windows.
          mainAxisExtent: MediaQuery.textScalerOf(context).scale(44) + 24,
        ),
        itemCount: found.length,
        itemBuilder: (context, i) => row(i),
      ),
    );
  }
}

class _SongRow extends ConsumerWidget {
  const _SongRow({
    required this.song,
    required this.listed,
    required this.stays,
  });

  final SongItem song;

  /// Tutto l'elenco, per scegliere più canti di fila.
  final List<SongItem> listed;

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
          wraps: false,
          subtitle: song.author.isEmpty ? null : song.author,
          selected: picks == null || stays
              ? picks == null && ref.watch(openSongProvider) == id
              : picked,
          live: ref.watch(liveProvider.select((l) => l?.songId)) == id,
          marks: [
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
