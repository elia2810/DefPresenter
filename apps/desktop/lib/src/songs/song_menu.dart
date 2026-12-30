import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/categories.dart';
import '../state/editor.dart';
import '../state/library.dart';
import '../state/projection.dart';
import '../state/setlist.dart';
import '../state/songs.dart';
import '../state/theme_editor.dart';

/// Cosa si può fare con un canto, aperto o solo in elenco, o con tutti quelli
/// scelti.
class SongMenu extends ConsumerWidget {
  const SongMenu({
    super.key,
    required this.ids,
    required this.categories,
    this.alignEnd = true,
    required this.anchor,
  });

  final List<int> ids;

  /// Quelle in cui ci sono tutti.
  final Set<int> categories;
  final bool alignEnd;
  final Widget Function(BuildContext context, VoidCallback open) anchor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider.select((l) => l?.songId));
    final setlist = ref.watch(setlistIdsProvider);
    final library = ref.read(libraryProvider);
    final id = ids.length == 1 ? ids.single : null;
    final ready = ids.every(setlist.contains);
    return ActionMenu(
      width: context.shape(300, 220),
      alignEnd: alignEnd,
      anchor: anchor,
      actions: [
        MenuAction(
          label: ready ? 'Togli dalla scaletta' : 'Aggiungi alla scaletta',
          onSelected: () {
            final controller = ref.read(setlistProvider.notifier);
            ready ? controller.remove(ids) : controller.add(ids);
          },
        ),
        if (id != null) ...[
          MenuAction(
            label: 'Modifica',
            onSelected: () => ref.read(editorProvider.notifier).editById(id),
          ),
          MenuAction(
            label: 'Duplica',
            onSelected: () => library.duplicateSong(id),
          ),
        ],
        if (id != null && context.shape.look.mode == AppMode.full)
          MenuAction(
            label: 'Personalizza l’aspetto…',
            onSelected: () async {
              final song = await ref.read(songProvider(id).future);
              if (song != null) {
                ref.read(themeEditorProvider.notifier).showSong(song);
              }
            },
          ),
        MenuAction(
          label: 'Tema…',
          onSelected: () =>
              ref.read(themeTargetProvider.notifier).open(SongThemeTarget(ids)),
        ),
        for (final category
            in ref.watch(categoriesProvider).value ?? const <CategoryItem>[])
          MenuAction(
            leading: CategoryMark(category.color),
            label: category.name,
            checked: categories.contains(category.id),
            onSelected: () => library.categorize(
              category.id,
              ids,
              inside: !categories.contains(category.id),
            ),
          ),
        MenuAction(
          label: id != null ? 'Elimina…' : 'Elimina ${ids.length} canti…',
          confirmation: Confirmation(
            title: id != null
                ? 'Eliminare questo canto?'
                : 'Eliminare ${ids.length} canti?',
            detail: ids.contains(live)
                ? 'Non si può annullare. A schermo resta finché non lo togli.'
                : 'Non si può annullare.',
            action: 'Elimina',
          ),
          onSelected: () => library.deleteSongs(ids),
        ),
      ],
    );
  }
}
