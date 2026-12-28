import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../layout.dart';
import '../library/import_menu.dart';
import '../state/editor.dart';
import '../state/categories.dart';
import '../state/look.dart';
import '../state/navigation.dart';
import '../state/picks.dart';
import '../state/projection.dart';
import '../state/settings.dart';
import '../state/songs.dart';
import '../state/theme_editor.dart';
import '../widgets/block_list.dart';
import '../widgets/panel_header.dart';
import '../widgets/section_button.dart';
import 'category_choices.dart';
import 'category_list.dart';
import 'picked_songs.dart';
import 'setlist_panel.dart';
import 'song_editor.dart';
import 'song_list.dart';
import 'song_menu.dart';

/// L'elenco dei canti, che si sposta di lato quando se ne apre uno.
class SongsSection extends ConsumerWidget {
  const SongsSection({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final layout = this.layout.forSongs;
    final editing = ref.watch(editorProvider) != null;
    final picking = ref.watch(songPicksProvider.select((p) => p != null));
    // Mentre si scelgono più canti quello aperto non si vede: da scrivania al suo
    // posto ci sono i canti scelti, altrimenti l'elenco riprende tutto il posto.
    final open = ref.watch(openSongProvider) != null && !picking;
    final empty = ref.watch(songCountProvider).value == 0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (layout.categories case final rect?)
          MovingPanel(
            key: const ValueKey('categorie'),
            rect: rect,
            visible: !empty,
            child: IgnorePointer(
              ignoring: editing,
              child: ExcludeFocus(
                excluding: editing,
                child: const Panel(child: _Categories()),
              ),
            ),
          ),
        MovingPanel(
          key: const ValueKey('elenco'),
          rect: layout.list(open: open),
          visible:
              !empty &&
              (layout.fixedList || (!editing && (!layout.narrow || !open))),
          hiddenOffset: const Offset(-60, 0),
          // Mentre si scrive l'elenco si vede, ma non porta via da lì.
          child: IgnorePointer(
            ignoring: editing,
            child: ExcludeFocus(
              excluding: editing,
              child: GrowIn(
                child: Panel(child: SongList(layout: layout)),
              ),
            ),
          ),
        ),
        MovingPanel(
          key: const ValueKey('benvenuto'),
          rect: layout.welcome,
          visible: empty && !editing,
          child: Panel(child: empty ? const _NoSongs() : const SizedBox()),
        ),
        if (layout.fixedList) ...[
          MovingPanel(
            key: const ValueKey('niente'),
            rect: layout.detail,
            visible: !open && !picking && !editing && !empty,
            child: const Panel(child: _NothingOpen()),
          ),
          MovingPanel(
            key: const ValueKey('scelti'),
            rect: layout.detail,
            visible: picking && !editing,
            child: const Panel(child: PickedSongs()),
          ),
        ],
        if (layout.under case final rect?)
          MovingPanel(
            key: const ValueKey('scaletta'),
            rect: rect,
            visible: !editing && !empty,
            child: const Panel(child: SetlistPanel()),
          ),
        MovingPanel(
          key: const ValueKey('canto'),
          rect: layout.detail,
          visible: open && !editing,
          hiddenOffset: const Offset(70, 0),
          child: const Panel(child: _OpenSong()),
        ),
        // Con una chiave: cambiando aspetto ciò che si sta scrivendo resta.
        SongEditorPanels(key: const ValueKey('scrittura'), layout: layout),
        if (layout.sideButtons) ...[
          SectionButton(
            layout: layout,
            left: true,
            target: Section.bible,
            icon: IconPaths.bible,
            label: 'Apri la Bibbia',
          ),
          SectionButton(
            layout: layout,
            left: false,
            target: Section.settings,
            icon: IconPaths.settings,
            label: 'Apri le impostazioni',
          ),
        ],
      ],
    );
  }
}

/// Il riquadro delle categorie, da scrivania.
class _Categories extends ConsumerWidget {
  const _Categories();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DeskBar(
        title: 'Categorie',
        actions: [
          NumberButton(
            icon: IconPaths.add,
            semanticLabel: 'Nuova categoria',
            onTap: () => ref
                .read(categoryRequestProvider.notifier)
                .open(const NamingCategory()),
          ),
        ],
      ),
      const Expanded(child: CategoryList()),
    ],
  );
}

class _NothingOpen extends StatelessWidget {
  const _NothingOpen();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(24),
      child: Text(
        'Scegli un canto dall’elenco. Finché non lo proietti si vede solo qui.',
        textAlign: TextAlign.center,
        style: TextStyles.body.copyWith(color: context.colors.muted),
      ),
    ),
  );
}

class _NoSongs extends ConsumerWidget {
  const _NoSongs();

  @override
  Widget build(BuildContext context, WidgetRef ref) => EmptyState(
    icon: IconPaths.music,
    title: 'Ancora nessun canto',
    text:
        'Importa quelli che hai già, anche una cartella intera, oppure '
        'scrivine uno.',
    actions: [
      AddSongMenu(
        canWrite: false,
        anchor: (context, open) =>
            AppButton(label: 'Importa canti', primary: true, onTap: open),
      ),
      AppButton(
        label: 'Scrivi un canto',
        onTap: ref.read(editorProvider.notifier).create,
      ),
    ],
    note:
        'Puoi anche trascinare i file sulla finestra. Vanno bene TXT, '
        'OpenLyrics, OpenSong e ChordPro.',
  );
}

class _OpenSong extends ConsumerStatefulWidget {
  const _OpenSong();

  @override
  ConsumerState<_OpenSong> createState() => _OpenSongState();
}

class _OpenSongState extends ConsumerState<_OpenSong> {
  /// Resta visibile mentre il pannello si chiude o mentre se ne apre un altro.
  SongDetails? _song;

  @override
  Widget build(BuildContext context) {
    final id = ref.watch(openSongProvider);
    if (id != null) _song = ref.watch(songProvider(id)).value ?? _song;
    final song = _song;
    if (song == null) return const SizedBox();
    final live = ref.watch(liveProvider);
    final slides = ref.watch(settingsProvider.select((s) => s.songsAsSlides));
    final theme = ref.watch(songThemeProvider(song.theme));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeader(
          title: song.title,
          subtitle: _Subtitle(song),
          actions: [
            SongMenu(
              ids: [song.id],
              categories: song.categories.toSet(),
              anchor: (context, open) => NumberButton(
                icon: IconPaths.more,
                semanticLabel: 'Altre azioni sul canto',
                onTap: open,
              ),
            ),
          ],
          closeLabel: 'Chiudi il canto',
          onClose: ref.read(openSongProvider.notifier).close,
        ),
        Expanded(
          child: song.slides.isEmpty
              ? const EmptyMessage('Questo canto non ha testo.')
              : BlockList(
                  key: ValueKey(song.id),
                  slides: song.slides,
                  liveIndex: live?.indexIn(song),
                  black: ref.watch(
                    projectionProvider.select((s) => s.value?.black ?? false),
                  ),
                  grid: ref.watch(
                    settingsProvider.select((s) => s.blocksInGrid),
                  ),
                  slideOf: slides
                      ? (index) => SlideView(
                          songContent(
                            song.slides,
                            index,
                            title: song.title,
                            author: song.author,
                          ),
                          theme: theme,
                        )
                      : null,
                  onTap: (index) => ref
                      .read(projectionCommandsProvider)
                      .toggleSong(song, index),
                ),
        ),
      ],
    );
  }
}

/// L'autore, le categorie, e se vedere il testo o le slide.
class _Subtitle extends ConsumerWidget {
  const _Subtitle(this.song);

  final SongDetails song;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: EdgeInsets.only(top: context.shape(8, 4)),
    child: Wrap(
      spacing: 12,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedSelector(
          options: const {false: 'Testo', true: 'Slide'},
          value: ref.watch(settingsProvider.select((s) => s.songsAsSlides)),
          onChanged: (slides) => ref
              .read(settingsProvider.notifier)
              .change((s) => s.copyWith(songsAsSlides: slides)),
        ),
        Popover(
          width: context.shape(340, 280),
          anchor: (context, open) => AppButton(
            label: categoryNames(song.categories, {
              for (final c
                  in ref.watch(categoriesProvider).value ??
                      const <CategoryItem>[])
                c.id: c.name,
            }),
            compact: true,
            height: 44,
            onTap: open,
          ),
          content: (context, close) => Padding(
            padding: EdgeInsets.all(context.shape(14, 10)),
            child: SongCategoryChoices(
              songs: [song.id],
              categories: song.categories.toSet(),
            ),
          ),
        ),
        AppButton(
          label: 'Tema: ${ref.watch(songThemeProvider(song.theme)).name}',
          compact: true,
          height: 44,
          onTap: () => ref
              .read(themeTargetProvider.notifier)
              .open(SongThemeTarget([song.id])),
        ),
        if (song.author.isNotEmpty)
          Text(
            song.author,
            style: TextStyles.small.copyWith(color: context.colors.muted),
          ),
      ],
    ),
  );
}
