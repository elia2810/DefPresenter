import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/projection.dart';
import '../state/setlist.dart';
import '../state/songs.dart';
import '../widgets/panel_header.dart';
import 'song_drag.dart';

/// La scaletta, sotto a ciò che è in proiezione.
class SetlistPanel extends StatelessWidget {
  const SetlistPanel({super.key});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (context.shape.isDesk)
        const DeskBar(title: 'Scaletta', actions: [ClearSetlistButton()])
      else
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 10, 2),
          child: Row(
            children: [
              Expanded(
                child: Semantics(
                  header: true,
                  child: Text('Scaletta', style: TextStyles.heading),
                ),
              ),
              const ClearSetlistButton(),
            ],
          ),
        ),
      const Expanded(child: SetlistView()),
    ],
  );
}

class ClearSetlistButton extends ConsumerWidget {
  const ClearSetlistButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Senza canti resta il posto, così il titolo non si sposta.
    final empty = ref.watch(setlistIdsProvider).isEmpty;
    return Visibility(
      visible: !empty,
      maintainSize: true,
      maintainAnimation: true,
      maintainState: true,
      child: NumberButton(
        label: 'Svuota',
        onTap: ref.read(setlistProvider.notifier).clear,
      ),
    );
  }
}

/// I canti in scaletta. Si riordinano trascinandoli, o con Alt e le frecce.
class SetlistView extends ConsumerWidget {
  const SetlistView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(setlistProvider).value;
    final setlist = ref.read(setlistProvider.notifier);
    final shape = context.shape;
    // Lasciando un canto fuori dalle righe va in fondo.
    return DragTarget<SongDrag>(
      onAcceptWithDetails: (details) =>
          setlist.place(details.data.ids, songs?.length ?? 0),
      builder: (context, dragged, _) => switch (songs) {
        null => const SizedBox.expand(),
        [] => Align(
          alignment: Alignment.topLeft,
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  width: 2,
                  color: context.colors.highlight.withValues(
                    alpha: dragged.isEmpty ? 0 : 1,
                  ),
                ),
              ),
            ),
            child: const EmptyMessage(
              'Trascina qui i canti, oppure premi + nell’elenco.',
            ),
          ),
        ),
        _ => ListView(
          padding: shape(
            const EdgeInsets.fromLTRB(10, 2, 10, 12),
            EdgeInsets.zero,
          ),
          children: [
            for (final (i, song) in songs.indexed)
              _SetlistRow(key: ValueKey(song.id), song: song, index: i),
          ],
        ),
      },
    );
  }
}

class _SetlistRow extends ConsumerWidget {
  const _SetlistRow({super.key, required this.song, required this.index});

  final SongItem song;
  final int index;

  /// Alt con le frecce sposta il canto. Senza Alt le frecce restano alla regia.
  KeyEventResult _onKey(WidgetRef ref, KeyEvent event) {
    if (!HardwareKeyboard.instance.isAltPressed) return KeyEventResult.ignored;
    final step = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowUp => -1,
      LogicalKeyboardKey.arrowDown => 1,
      _ => null,
    };
    if (step == null) return KeyEventResult.ignored;
    if (event is! KeyUpEvent) {
      unawaited(ref.read(setlistProvider.notifier).move(song.id, step));
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final setlist = ref.read(setlistProvider.notifier);
    final row = ListRow(
      leading: SizedBox(
        width: context.shape(22, 16),
        child: Text('${index + 1}'),
      ),
      title: song.title,
      selected: ref.watch(openSongProvider) == song.id,
      live: ref.watch(liveProvider.select((l) => l?.songId)) == song.id,
      action: RowAction(
        icon: IconPaths.close,
        semanticLabel: 'Togli dalla scaletta: ${song.title}',
        onTap: () => setlist.remove([song.id]),
      ),
      onTap: () => ref.read(openSongProvider.notifier).open(song.id),
    );
    return DragTarget<SongDrag>(
      onAcceptWithDetails: (details) => setlist.place(details.data.ids, index),
      builder: (context, dragged, _) {
        // Chi scende finisce dopo questa riga, chi sale o arriva dall'elenco
        // prima.
        final from = switch (dragged) {
          [final drag?, ...] =>
            ref.read(setlistIdsProvider).indexOf(drag.ids.first),
          _ => -1,
        };
        final line = BorderSide(width: 2, color: context.colors.highlight);
        final below = from >= 0 && from < index;
        return DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            border: dragged.isEmpty || from == index
                ? null
                : Border(
                    top: below ? BorderSide.none : line,
                    bottom: below ? line : BorderSide.none,
                  ),
          ),
          child: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: (_, event) => _onKey(ref, event),
            child: DraggableSong(ids: [song.id], title: song.title, child: row),
          ),
        );
      },
    );
  }
}
