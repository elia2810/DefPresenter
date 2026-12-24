import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../layout.dart';
import '../state/navigation.dart';
import '../state/projection.dart';
import '../state/settings.dart';
import '../state/songs.dart';
import '../widgets/block_list.dart';
import '../widgets/panel_header.dart';
import '../widgets/section_button.dart';

/// L'elenco dei canti, che si sposta di lato quando se ne apre uno.
class SongsSection extends ConsumerWidget {
  const SongsSection({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openSongProvider) != null;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        MovingPanel(
          rect: layout.list(open: open),
          visible: !layout.narrow || !open,
          hiddenOffset: const Offset(-60, 0),
          child: const GrowIn(child: Panel(child: _SongList())),
        ),
        MovingPanel(
          rect: layout.detail,
          visible: open,
          hiddenOffset: const Offset(70, 0),
          child: const Panel(child: _OpenSong()),
        ),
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
          child: SearchField(
            hint: 'Titolo o parole',
            focusNode: ref.watch(searchFocusProvider(Section.songs)),
            onChanged: ref.read(songQueryProvider.notifier).set,
          ),
        ),
        Expanded(
          child: switch (found) {
            null => EmptyMessage(songs.hasError ? '${songs.error}' : ''),
            [] => EmptyMessage(
              ref.watch(songQueryProvider).trim().isEmpty
                  ? 'Ancora nessun canto.'
                  : 'Nessun canto trovato.',
            ),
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
          closeLabel: 'Chiudi il canto',
          onClose: ref.read(openSongProvider.notifier).close,
        ),
        Expanded(
          child: song.slides.isEmpty
              ? const EmptyMessage('Questo canto non ha testo.')
              : BlockList(
                  key: ValueKey(song.id),
                  slides: song.slides,
                  liveIndex: live?.songId == song.id ? live?.index : null,
                  black: ref.watch(
                    projectionProvider.select((s) => s.value?.black ?? false),
                  ),
                  grid: ref.watch(
                    settingsProvider.select((s) => s.blocksInGrid),
                  ),
                  onTap: (index) => ref
                      .read(projectionCommandsProvider)
                      .toggleSong(song.id, index),
                ),
        ),
      ],
    );
  }
}
