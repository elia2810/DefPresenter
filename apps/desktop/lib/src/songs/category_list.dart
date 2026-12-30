import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/categories.dart';
import '../state/library.dart';
import '../state/setlist.dart';
import '../state/songs.dart';
import '../state/theme_editor.dart';
import '../text.dart';
import 'song_drag.dart';

const _allSongs = 'Tutti i canti';

/// Il nome della categoria aperta.
final groupTitleProvider = Provider<String>(
  (ref) => ref.watch(openCategoryProvider)?.name ?? _allSongs,
);

/// Le categorie, una sotto l'altra. Trascinandoci sopra un canto ci entra.
class CategoryList extends ConsumerWidget {
  const CategoryList({super.key, this.setlist = false});

  /// C'è anche la scaletta, se non ha un riquadro suo.
  final bool setlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(songGroupProvider);
    final groups = ref.read(songGroupProvider.notifier);
    final categories =
        ref.watch(categoriesProvider).value ?? const <CategoryItem>[];
    final shape = context.shape;
    return ListView(
      padding: shape(
        EdgeInsets.zero,
        const EdgeInsets.fromLTRB(6, 0, 6, 8),
        EdgeInsets.zero,
      ),
      children: [
        NavItem(
          // Il nome si allinea a quelli con un segno davanti.
          leading: SizedBox.square(dimension: shape(10, 9)),
          label: _allSongs,
          trailing: _count(ref.watch(songCountProvider).value),
          selected: group.category == null && !(setlist && group.isSetlist),
          onTap: () => groups.show(SongGroup.all),
        ),
        if (setlist)
          Padding(
            padding: EdgeInsets.only(top: shape(4, 1, 0)),
            child: DragTarget<SongDrag>(
              onAcceptWithDetails: (details) =>
                  ref.read(setlistProvider.notifier).add(details.data.ids),
              builder: (context, dragged, _) => NavItem(
                leading: SizedBox.square(dimension: shape(10, 9)),
                label: 'Scaletta',
                trailing: _count(ref.watch(setlistIdsProvider).length),
                selected: group.isSetlist,
                receiving: dragged.isNotEmpty,
                onTap: () => groups.show(SongGroup.setlist),
              ),
            ),
          ),
        for (final category in categories)
          Padding(
            padding: EdgeInsets.only(top: shape(4, 1, 0)),
            child: DragTarget<SongDrag>(
              key: ValueKey(category.id),
              onAcceptWithDetails: (details) => ref
                  .read(libraryProvider)
                  .categorize(category.id, details.data.ids, inside: true),
              builder: (context, dragged, _) => CategoryMenu(
                category: category,
                alignEnd: false,
                anchor: (context, menu) => NavItem(
                  leading: CategoryMark(category.color),
                  label: category.name,
                  trailing: _count(category.songCount),
                  selected: group.category == category.id,
                  receiving: dragged.isNotEmpty,
                  onTap: () => groups.show(SongGroup.category(category.id)),
                  onSecondaryTap: menu,
                ),
              ),
            ),
          ),
      ],
    );
  }

  static String? _count(int? count) =>
      count == null ? null : formatCount(count);
}

/// Le categorie in fila, nella Semplice. Trascinandoci sopra un canto ci entra.
class CategoryChips extends ConsumerWidget {
  const CategoryChips({
    super.key,
    required this.setlist,
    this.after = const [],
  });

  /// C'è anche la scaletta, se non ha un riquadro suo.
  final bool setlist;

  /// Altri pulsanti dopo le categorie.
  final List<Widget> after;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(songGroupProvider);
    final groups = ref.read(songGroupProvider.notifier);
    final categories =
        ref.watch(categoriesProvider).value ?? const <CategoryItem>[];
    Widget receiving(void Function(List<int> songs) add, Widget child) =>
        DragTarget<SongDrag>(
          onAcceptWithDetails: (details) => add(details.data.ids),
          builder: (context, dragged, _) => DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(context.shape.small),
              border: dragged.isEmpty
                  ? null
                  : Border.all(width: 2, color: context.colors.live),
            ),
            child: child,
          ),
        );
    // Vanno a capo: di lato con il mouse non si scorre.
    return ConstrainedBox(
      constraints: BoxConstraints(
        maxHeight: (MediaQuery.sizeOf(context).height * 0.25).clamp(48, 156),
      ),
      child: SingleChildScrollView(
        child: Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            CategoryChip(
              label: 'Tutti',
              plain: true,
              color: null,
              selected: group.category == null && !(setlist && group.isSetlist),
              onTap: () => groups.show(SongGroup.all),
            ),
            if (setlist)
              receiving(
                ref.read(setlistProvider.notifier).add,
                CategoryChip(
                  label: 'Scaletta',
                  plain: true,
                  color: null,
                  selected: group.isSetlist,
                  onTap: () => groups.show(SongGroup.setlist),
                ),
              ),
            for (final category in categories)
              receiving(
                (songs) => ref
                    .read(libraryProvider)
                    .categorize(category.id, songs, inside: true),
                CategoryMenu(
                  category: category,
                  alignEnd: false,
                  anchor: (context, menu) => CategoryChip(
                    label: category.name,
                    color: category.color,
                    selected: group.category == category.id,
                    onTap: () => groups.show(SongGroup.category(category.id)),
                    onSecondaryTap: menu,
                  ),
                ),
              ),
            NumberButton(
              icon: IconPaths.add,
              semanticLabel: 'Nuova categoria',
              onTap: () => ref
                  .read(categoryRequestProvider.notifier)
                  .open(const NamingCategory()),
            ),
            ...after,
          ],
        ),
      ),
    );
  }
}

/// La stessa scelta in un menu, dove la colonna non ci sta. Con [setlist] c'è
/// anche la scaletta.
class GroupMenu extends ConsumerWidget {
  const GroupMenu({super.key, required this.setlist});

  final bool setlist;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final group = ref.watch(songGroupProvider);
    final open = ref.watch(openCategoryProvider);
    final categories =
        ref.watch(categoriesProvider).value ?? const <CategoryItem>[];
    final shape = context.shape;
    Widget row(
      SongGroup value,
      String label,
      Widget? mark,
      VoidCallback close,
    ) => MenuRow(
      leading: mark ?? SizedBox.square(dimension: shape(10, 9)),
      label: label,
      selected: value == group,
      trailing: value == group
          ? AppIcon(IconPaths.check, color: context.colors.ink)
          : null,
      onTap: () {
        close();
        ref.read(songGroupProvider.notifier).show(value);
      },
    );
    return Popover(
      width: shape(260, 210),
      anchor: (context, openMenu) => _GroupButton(
        label: setlist && group.isSetlist
            ? 'Scaletta'
            : ref.watch(groupTitleProvider),
        mark: open == null ? null : CategoryMark(open.color),
        onTap: openMenu,
      ),
      content: (context, close) => MenuList(
        children: [
          row(SongGroup.all, _allSongs, null, close),
          if (setlist) row(SongGroup.setlist, 'Scaletta', null, close),
          for (final category in categories)
            row(
              SongGroup.category(category.id),
              category.name,
              CategoryMark(category.color),
              close,
            ),
          MenuRow(
            leading: const AppIcon(IconPaths.add, size: 12, strokeWidth: 3),
            label: 'Nuova categoria',
            onTap: () {
              close();
              ref
                  .read(categoryRequestProvider.notifier)
                  .open(const NamingCategory());
            },
          ),
        ],
      ),
    );
  }
}

class _GroupButton extends StatelessWidget {
  const _GroupButton({
    required this.label,
    required this.mark,
    required this.onTap,
  });

  final String label;
  final Widget? mark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    return Pressable(
      onTap: onTap,
      radius: shape.small,
      semanticLabel: 'Categoria: $label',
      builder: (context, state) => Surface(
        color: state.hovered ? colors.cardHover : colors.card,
        radius: shape.small,
        ring: shape.isFlat ? colors.line : null,
        ringWidth: shape(2, 1),
        padding: EdgeInsets.symmetric(horizontal: shape(14, 9)),
        constraints: BoxConstraints(
          minHeight: shape.control,
          maxHeight: shape.control,
        ),
        child: Row(
          spacing: 10,
          children: [
            ?mark,
            Expanded(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: shape(TextStyles.medium, TextStyles.body),
              ),
            ),
            const AppIcon(IconPaths.chevronDown, size: 16),
          ],
        ),
      ),
    );
  }
}

/// Cosa si può fare con una categoria.
class CategoryMenu extends ConsumerWidget {
  const CategoryMenu({
    super.key,
    required this.category,
    this.alignEnd = true,
    required this.anchor,
  });

  final CategoryItem category;
  final bool alignEnd;
  final Widget Function(BuildContext context, VoidCallback open) anchor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final requests = ref.read(categoryRequestProvider.notifier);
    return ActionMenu(
      width: context.shape(300, 220),
      alignEnd: alignEnd,
      anchor: anchor,
      actions: [
        MenuAction(
          label: 'Aggiungi canti…',
          onSelected: () => requests.open(FillingCategory(category.id)),
        ),
        MenuAction(
          label: 'Tema…',
          onSelected: () => ref
              .read(themeTargetProvider.notifier)
              .open(CategoryThemeTarget(category.id)),
        ),
        MenuAction(
          label: 'Cambia nome…',
          onSelected: () => requests.open(NamingCategory(category)),
        ),
        MenuAction(
          label: 'Elimina…',
          confirmation: Confirmation(
            title: 'Eliminare «${category.name}»?',
            detail: 'I canti restano in libreria.',
            action: 'Elimina',
          ),
          onSelected: () =>
              ref.read(libraryProvider).deleteCategory(category.id),
        ),
      ],
    );
  }
}
