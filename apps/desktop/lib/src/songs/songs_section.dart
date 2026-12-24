import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../layout.dart';
import '../library/import_menu.dart';
import '../state/editor.dart';
import '../state/library.dart';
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
          visible: !editing && !empty && (!layout.narrow || !open),
          hiddenOffset: const Offset(-60, 0),
          child: const GrowIn(child: Panel(child: _SongList())),
        ),
        MovingPanel(
          rect: layout.list(open: false),
          visible: empty && !editing,
          child: Panel(child: empty ? const _NoSongs() : const SizedBox()),
        ),
        MovingPanel(
          rect: layout.detail,
          visible: open && !editing,
          hiddenOffset: const Offset(70, 0),
          child: const Panel(child: _OpenSong()),
        ),
        SongEditorPanels(layout: layout),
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
    );
  }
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: SearchField(
                  hint: 'Titolo o parole',
                  focusNode: ref.watch(searchFocusProvider(Section.songs)),
                  onChanged: ref.read(songQueryProvider.notifier).set,
                ),
              ),
              AddSongMenu(
                anchor: (context, open) => AppButton(
                  icon: IconPaths.add,
                  semanticLabel: 'Aggiungi un canto',
                  height: 52,
                  onTap: open,
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: switch (found) {
            null => EmptyMessage(songs.hasError ? '${songs.error}' : ''),
            [] => const EmptyMessage('Nessun canto trovato.'),
            _ => ListView.separated(
              padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
              itemCount: found.length,
              separatorBuilder: (_, _) => const SizedBox(height: 4),
              itemBuilder: (context, i) => RiseIn(
                key: ValueKey(found[i].id),
                index: i,
                delay: const Duration(milliseconds: 350),
                animate: _entering,
                child: ListRow(
                  title: found[i].title,
                  subtitle: found[i].author.isEmpty ? null : found[i].author,
                  selected: found[i].id == open,
                  live: found[i].id == live,
                  onTap: () =>
                      ref.read(openSongProvider.notifier).open(found[i].id),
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
          subtitle: song.author.isEmpty
              ? null
              : Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: Text(
                    song.author,
                    style: TextStyles.small.copyWith(
                      color: context.colors.muted,
                    ),
                  ),
                ),
          actions: [_menu(song, live: live?.songId == song.id)],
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
                  onTap: (index) => ref
                      .read(projectionCommandsProvider)
                      .toggleSong(song, index),
                ),
        ),
      ],
    );
  }

  Widget _menu(SongDetails song, {required bool live}) => ActionMenu(
    width: 300,
    anchor: (context, open) => NumberButton(
      icon: IconPaths.more,
      semanticLabel: 'Altre azioni sul canto',
      onTap: open,
    ),
    actions: [
      MenuAction(
        label: 'Modifica',
        onSelected: () => ref.read(editorProvider.notifier).edit(song),
      ),
      MenuAction(
        label: 'Duplica',
        onSelected: () => ref.read(libraryProvider).duplicateSong(song.id),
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
        onSelected: () => ref.read(libraryProvider).deleteSong(song.id),
      ),
    ],
  );
}
