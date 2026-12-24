import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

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
          detail: 'Anche molti insieme',
          onSelected: importer.pickSongs,
        ),
        MenuAction(
          label: 'Importa una cartella',
          onSelected: importer.pickFolder,
        ),
      ],
    );
  }
}
