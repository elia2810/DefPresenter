import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../layout.dart';
import '../library/import_menu.dart';
import '../state/editor.dart';
import '../state/library.dart';
import '../state/look.dart';
import '../state/navigation.dart';
import '../state/projection.dart';
import '../state/settings.dart';
import '../state/songs.dart';
import '../widgets/block_list.dart';
import '../widgets/panel_header.dart';
import '../widgets/section_button.dart';
import 'song_editor.dart';

/// L'elenco dei canti, che si sposta di lato quando se ne apre uno.
class SongsSection extends ConsumerWidget {
  const SongsSection({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editing = ref.watch(editorProvider) != null;
    final open = ref.watch(openSongProvider) != null;
    final empty = ref.watch(songCountProvider).value == 0;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        MovingPanel(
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
              child: const GrowIn(child: Panel(child: _SongList())),
            ),
          ),
        ),
        MovingPanel(
          rect: layout.welcome,
          visible: empty && !editing,
          child: Panel(child: empty ? const _NoSongs() : const SizedBox()),
        ),
        if (layout.fixedList)
          MovingPanel(
            rect: layout.detail,
            visible: !open && !editing && !empty,
            child: const Panel(child: _NothingOpen()),
          ),
        MovingPanel(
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

class _SongList extends ConsumerStatefulWidget {
  const _SongList();

  @override
  ConsumerState<_SongList> createState() => _SongListState();
}

class _SongListState extends ConsumerState<_SongList> {
  final _opened = Stopwatch()..start();

  /// All'apertura le righe entrano una dopo l'altra. Dopo, quelle che compaiono
  /// scorrendo o cercando sono già al loro posto.
  bool get _entering => _opened.elapsedMilliseconds < 1500;

  @override
  Widget build(BuildContext context) {
    final songs = ref.watch(songsProvider);
    final open = ref.watch(openSongProvider);
    final live = ref.watch(liveProvider.select((l) => l?.songId));
    final found = songs.value;
    final shape = context.shape;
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
        if (shape.isDesk) DeskBar(title: 'Elenco', actions: [add]),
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
          child: switch (found) {
            null => EmptyMessage(songs.hasError ? '${songs.error}' : ''),
            [] => const EmptyMessage('Nessun canto trovato.'),
            _ => ListView.separated(
              padding: shape(
                const EdgeInsets.fromLTRB(20, 4, 20, 20),
                EdgeInsets.zero,
              ),
              itemCount: found.length,
              separatorBuilder: (_, _) => SizedBox(height: shape(4, 0)),
              itemBuilder: (context, i) => RiseIn(
                key: ValueKey(found[i].id),
                index: i,
                delay: const Duration(milliseconds: 350),
                animate: _entering,
                child: _SongMenu(
                  id: found[i].id,
                  alignEnd: false,
                  anchor: (context, menu) => ListRow(
                    title: found[i].title,
                    subtitle: found[i].author.isEmpty ? null : found[i].author,
                    selected: found[i].id == open,
                    live: found[i].id == live,
                    onTap: () =>
                        ref.read(openSongProvider.notifier).open(found[i].id),
                    // Il canto resta quello aperto: il menu è di questa riga.
                    onSecondaryTap: menu,
                  ),
                ),
              ),
            ),
          },
        ),
      ],
    );
  }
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PanelHeader(
          title: song.title,
          subtitle: _Subtitle(song.author),
          actions: [
            _SongMenu(
              id: song.id,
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
                  slideStyle:
                      ref.watch(settingsProvider.select((s) => s.songsAsSlides))
                      ? ref.watch(songStyleProvider)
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

/// L'autore, e se vedere il testo o le slide.
class _Subtitle extends ConsumerWidget {
  const _Subtitle(this.author);

  final String author;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Padding(
    padding: EdgeInsets.only(top: context.shape(8, 4)),
    child: Wrap(
      spacing: 12,
      runSpacing: 8,
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        SegmentedSelector(
          options: const {false: 'Testo', true: 'Slide'},
          value: ref.watch(settingsProvider.select((s) => s.songsAsSlides)),
          onChanged: (slides) => ref
              .read(settingsProvider.notifier)
              .change((s) => s.copyWith(songsAsSlides: slides)),
        ),
        if (author.isNotEmpty)
          Text(
            author,
            style: TextStyles.small.copyWith(color: context.colors.muted),
          ),
      ],
    ),
  );
}

/// Cosa si può fare con un canto, aperto o solo in elenco.
class _SongMenu extends ConsumerWidget {
  const _SongMenu({
    required this.id,
    this.alignEnd = true,
    required this.anchor,
  });

  final int id;
  final bool alignEnd;
  final Widget Function(BuildContext context, VoidCallback open) anchor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider.select((l) => l?.songId == id));
    return ActionMenu(
      width: context.shape(300, 220),
      alignEnd: alignEnd,
      anchor: anchor,
      actions: [
        MenuAction(
          label: 'Modifica',
          onSelected: () => ref.read(editorProvider.notifier).editById(id),
        ),
        MenuAction(
          label: 'Duplica',
          onSelected: () => ref.read(libraryProvider).duplicateSong(id),
        ),
        MenuAction(
          label: 'Elimina…',
          confirmation: Confirmation(
            title: 'Eliminare questo canto?',
            detail: live
                ? 'Non si può annullare. A schermo resta finché non lo togli.'
                : 'Non si può annullare.',
            action: 'Elimina',
          ),
          onSelected: () => ref.read(libraryProvider).deleteSong(id),
        ),
      ],
    );
  }
}
