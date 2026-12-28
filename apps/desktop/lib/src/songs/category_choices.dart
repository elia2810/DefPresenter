import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/categories.dart';
import '../state/library.dart';

/// Le categorie da accendere e spegnere, e un campo per crearne una al volo.
/// Va dentro un `Panel` o un riquadro.
class CategoryChoices extends ConsumerStatefulWidget {
  const CategoryChoices({
    super.key,
    required this.isOn,
    required this.onToggle,
    required this.onCreate,
    this.pending = const [],
    this.enabled = true,
  });

  final bool Function(CategoryItem category) isOn;
  final ValueChanged<CategoryItem> onToggle;
  final ValueChanged<String> onCreate;

  /// I nomi di quelle che si creeranno solo alla fine. Sono tutte accese.
  final List<String> pending;
  final bool enabled;

  @override
  ConsumerState<CategoryChoices> createState() => _CategoryChoicesState();
}

class _CategoryChoicesState extends ConsumerState<CategoryChoices> {
  final _name = TextEditingController();
  final _focus = FocusNode(debugLabel: 'Nuova categoria');

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _create(String text) {
    // Se ne può scrivere subito un'altra.
    _focus.requestFocus();
    final name = text.trim();
    if (name.isEmpty) return;
    _name.clear();
    final known = ref.read(categoriesProvider).value ?? const <CategoryItem>[];
    for (final category in known) {
      if (category.name.toLowerCase() == name.toLowerCase()) {
        if (!widget.isOn(category)) widget.onToggle(category);
        return;
      }
    }
    if (!widget.pending.contains(name)) widget.onCreate(name);
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: !widget.enabled,
    child: Wrap(
      spacing: context.shape(8, 6),
      runSpacing: context.shape(8, 6),
      children: [
        for (final category
            in ref.watch(categoriesProvider).value ?? const <CategoryItem>[])
          CategoryChip(
            label: category.name,
            color: category.color,
            selected: widget.isOn(category),
            onTap: () => widget.onToggle(category),
          ),
        for (final name in widget.pending)
          CategoryChip(
            label: name,
            color: null,
            selected: true,
            onTap: () => widget.onCreate(name),
          ),
        SizedBox(
          width: context.shape(230, 200),
          child: AppField(
            label: 'Nuova categoria',
            showLabel: false,
            hint: 'Nuova categoria, poi Invio',
            controller: _name,
            focusNode: _focus,
            onSubmitted: _create,
          ),
        ),
      ],
    ),
  );
}

/// Le categorie di uno o più canti già in libreria. Cambiano subito.
class SongCategoryChoices extends ConsumerWidget {
  const SongCategoryChoices({
    super.key,
    required this.songs,
    required this.categories,
  });

  final List<int> songs;

  /// Quelle in cui ci sono tutti.
  final Set<int> categories;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final library = ref.read(libraryProvider);
    return CategoryChoices(
      isOn: (category) => categories.contains(category.id),
      onToggle: (category) => library.categorize(
        category.id,
        songs,
        inside: !categories.contains(category.id),
      ),
      onCreate: (name) => library.addCategory(name, songs),
    );
  }
}
