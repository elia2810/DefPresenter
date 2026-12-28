import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/categories.dart';
import '../state/editor.dart';
import '../state/importer.dart';

/// Scrivere un canto o importarne: il menu del "+" e delle schermate vuote.
class AddSongMenu extends ConsumerWidget {
  const AddSongMenu({super.key, this.canWrite = true, required this.anchor});

  final bool canWrite;
  final Widget Function(BuildContext context, VoidCallback open) anchor;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final importer = ref.read(importerProvider.notifier);
    final category = ref.watch(openCategoryProvider)?.name;
    final into = category == null ? null : 'In «$category»';
    return ActionMenu(
      anchor: anchor,
      actions: [
        if (canWrite)
          MenuAction(
            label: 'Scrivi un canto',
            onSelected: ref.read(editorProvider.notifier).create,
          ),
        MenuAction(
          label: 'Importa file',
          detail: into ?? 'Anche molti insieme',
          onSelected: importer.pickSongs,
        ),
        MenuAction(
          label: 'Importa una cartella',
          detail: into,
          onSelected: importer.pickFolder,
        ),
        if (canWrite)
          MenuAction(
            label: 'Nuova categoria',
            onSelected: () => ref
                .read(categoryRequestProvider.notifier)
                .open(const NamingCategory()),
          ),
      ],
    );
  }
}
