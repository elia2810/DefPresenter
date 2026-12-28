import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/categories.dart';
import '../state/library.dart';
import '../widgets/panel_header.dart';

/// Le finestre per dare un nome a una categoria e per riempirla.
class CategoryDialog extends ConsumerWidget {
  const CategoryDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final close = ref.read(categoryRequestProvider.notifier).close;
    return switch (ref.watch(categoryRequestProvider)) {
      null => const SizedBox(),
      NamingCategory(:final category) => ModalLayer(
        key: const ValueKey('nome'),
        label: category == null ? 'Nuova categoria' : 'Cambia nome',
        maxWidth: 440,
        onDismiss: close,
        child: _Naming(category: category, close: close),
      ),
      FillingCategory(:final id) => ModalLayer(
        key: const ValueKey('canti'),
        label: 'Canti della categoria',
        maxWidth: 560,
        onDismiss: close,
        child: _Filling(id: id, close: close),
      ),
    };
  }
}

class _Naming extends ConsumerStatefulWidget {
  const _Naming({required this.category, required this.close});

  final CategoryItem? category;
  final VoidCallback close;

  @override
  ConsumerState<_Naming> createState() => _NamingState();
}

class _NamingState extends ConsumerState<_Naming> {
  late final _name = TextEditingController(text: widget.category?.name);
  final _focus = FocusNode(debugLabel: 'Nome della categoria');

  @override
  void initState() {
    super.initState();
    _name.selection = TextSelection(
      baseOffset: 0,
      extentOffset: _name.text.length,
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _focus.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) return;
    final library = ref.read(libraryProvider);
    final category = widget.category;
    if (category != null) {
      if (await library.renameCategory(category.id, name)) widget.close();
      return;
    }
    final groups = ref.read(songGroupProvider.notifier);
    final id = await library.addCategory(name);
    if (id == null) return;
    widget.close();
    groups.show(SongGroup.category(id));
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.all(context.shape(24, 16)),
    child: ListenableBuilder(
      listenable: _name,
      builder: (context, _) => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.shape(18, 12),
        children: [
          Text(
            widget.category == null ? 'Nuova categoria' : 'Cambia nome',
            style: TextStyles.title,
          ),
          AppField(
            label: 'Nome',
            hint: 'Per esempio Natale',
            controller: _name,
            focusNode: _focus,
            onSubmitted: (_) => _save(),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            spacing: 10,
            children: [
              AppButton(label: 'Annulla', onTap: widget.close),
              AppButton(
                label: widget.category == null ? 'Crea' : 'Salva',
                primary: true,
                onTap: _name.text.trim().isEmpty ? null : _save,
              ),
            ],
          ),
        ],
      ),
    ),
  );
}

/// I canti di tutta la libreria, cercati qui dentro.
final _allSongsProvider = FutureProvider.autoDispose
    .family<List<SongItem>, String>((ref, query) {
      ref.watch(categoriesProvider);
      return ref.watch(engineProvider).searchSongs(query);
    });

/// Tutti i canti, con la spunta su quelli che ci sono già. Cambia subito.
class _Filling extends ConsumerStatefulWidget {
  const _Filling({required this.id, required this.close});

  final int id;
  final VoidCallback close;

  @override
  ConsumerState<_Filling> createState() => _FillingState();
}

class _FillingState extends ConsumerState<_Filling> {
  String _query = '';

  /// Mentre si cerca restano quelli di prima.
  List<SongItem> _songs = const [];

  @override
  Widget build(BuildContext context) {
    final category =
        (ref.watch(categoriesProvider).value ?? const <CategoryItem>[])
            .where((c) => c.id == widget.id)
            .firstOrNull;
    _songs = ref.watch(_allSongsProvider(_query)).value ?? _songs;
    final shape = context.shape;
    final edge = shape(24.0, 12.0);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(edge, edge, edge, shape(14, 8)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: shape(14, 8),
            children: [
              Text(
                'Canti in «${category?.name ?? ''}»',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyles.title,
              ),
              SearchField(
                hint: 'Titolo o parole',
                onChanged: (text) => setState(() => _query = text),
              ),
            ],
          ),
        ),
        Flexible(
          child: _songs.isEmpty
              ? const EmptyMessage('Nessun canto trovato.')
              : ListView.builder(
                  padding: shape(
                    const EdgeInsets.symmetric(horizontal: 16),
                    EdgeInsets.zero,
                  ),
                  itemCount: _songs.length,
                  itemBuilder: (context, i) {
                    final song = _songs[i];
                    final inside = song.categories.contains(widget.id);
                    return ListRow(
                      leading: CheckMark(inside),
                      title: song.title,
                      subtitle: song.author.isEmpty ? null : song.author,
                      onTap: () => unawaited(
                        ref.read(libraryProvider).categorize(widget.id, [
                          song.id,
                        ], inside: !inside),
                      ),
                    );
                  },
                ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(edge, shape(12, 8), edge, edge),
          child: Row(
            spacing: 12,
            children: [
              Expanded(
                child: Text(
                  'Un canto può stare in più categorie.',
                  style: TextStyles.small.copyWith(color: context.colors.muted),
                ),
              ),
              AppButton(label: 'Fatto', primary: true, onTap: widget.close),
            ],
          ),
        ),
      ],
    );
  }
}
