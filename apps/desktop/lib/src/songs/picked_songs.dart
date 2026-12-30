import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/categories.dart';
import '../state/picks.dart';
import '../state/setlist.dart';
import '../text.dart';
import 'category_choices.dart';

/// I canti scelti che sono ancora in libreria.
final pickedSongsProvider = FutureProvider<List<SongItem>>((ref) async {
  final picks = ref.watch(songPicksProvider) ?? const [];
  if (picks.isEmpty) return const [];
  // Possono venire da più categorie. Cambia anche quando cambia la libreria.
  ref.watch(categoriesProvider);
  final all = {
    for (final song in await ref.watch(engineProvider).searchSongs(''))
      song.id: song,
  };
  return [for (final id in picks) ?all[id]];
});

/// Le categorie in cui stanno tutti i canti scelti.
final pickedCategoriesProvider = Provider<Set<int>>((ref) {
  final songs = ref.watch(pickedSongsProvider).value ?? const <SongItem>[];
  return songs.isEmpty
      ? const {}
      : songs
            .map((song) => song.categories.toSet())
            .reduce((a, b) => a.intersection(b));
});

/// Mette i canti scelti in scaletta e smette di scegliere.
void _addToSetlist(WidgetRef ref, List<int> ids) {
  ref.read(setlistProvider.notifier).add(ids);
  ref.read(songPicksProvider.notifier).stop();
}

/// I canti scelti e cosa farne, al posto del canto aperto.
class PickedSongs extends ConsumerWidget {
  const PickedSongs({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final songs = ref.watch(pickedSongsProvider).value ?? const [];
    final names = {
      for (final c
          in ref.watch(categoriesProvider).value ?? const <CategoryItem>[])
        c.id: c.name,
    };
    final ids = [for (final song in songs) song.id];
    final muted = TextStyles.small.copyWith(color: context.colors.muted);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskBar(
          title: countOf(songs.length, 'canto scelto', 'canti scelti'),
          actions: [
            AppButton(
              label: 'Aggiungi alla scaletta',
              onTap: songs.isEmpty ? null : () => _addToSetlist(ref, ids),
            ),
            NumberButton(
              icon: IconPaths.close,
              semanticLabel: 'Smetti di scegliere',
              onTap: ref.read(songPicksProvider.notifier).stop,
            ),
          ],
        ),
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 16),
            children: [
              for (final song in songs)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    spacing: 12,
                    children: [
                      Expanded(
                        child: Text(
                          song.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      Expanded(
                        child: Text(
                          categoryNames(song.categories, names),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: muted,
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              Text('Metti in una categoria', style: TextStyles.strong),
              const SizedBox(height: 8),
              SongCategoryChoices(
                songs: ids,
                categories: ref.watch(pickedCategoriesProvider),
              ),
              const SizedBox(height: 16),
              Text(
                'Ctrl aggiunge un canto alla scelta, Maiusc prende tutti quelli '
                'in mezzo. Puoi anche trascinarli insieme su una categoria o in '
                'scaletta.',
                style: muted,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// "Lode, Natale", oppure che non ne ha.
String categoryNames(Iterable<int> ids, Map<int, String> names) {
  final own = [for (final id in ids) ?names[id]];
  return own.isEmpty ? 'Senza categoria' : own.join(', ');
}

/// Cosa fare con i canti scelti, in fondo all'elenco.
class PicksBar extends ConsumerWidget {
  const PicksBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ids = ref.watch(songPicksProvider) ?? const [];
    final none = ids.isEmpty;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.card,
        borderRadius: BorderRadius.circular(context.shape(32, 0)),
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(
          horizontal: context.shape(20, 8),
          vertical: context.shape(12, 6),
        ),
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: [
            Text(
              countOf(ids.length, 'scelto', 'scelti'),
              style: TextStyles.strong,
            ),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                NumberButton(
                  label: 'Annulla',
                  raised: true,
                  onTap: ref.read(songPicksProvider.notifier).stop,
                ),
                NumberButton(
                  label: 'In scaletta',
                  raised: true,
                  onTap: none ? null : () => _addToSetlist(ref, ids),
                ),
                Popover(
                  width: context.shape(340, 280),
                  alignEnd: true,
                  anchor: (context, open) => AppButton(
                    label: 'Metti in categoria',
                    primary: true,
                    height: 44,
                    onTap: none ? null : open,
                  ),
                  content: (context, close) => Padding(
                    padding: EdgeInsets.all(context.shape(14, 10)),
                    child: Consumer(
                      builder: (context, ref, _) => SongCategoryChoices(
                        songs: ids,
                        categories: ref.watch(pickedCategoriesProvider),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
