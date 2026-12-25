import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'bible/bible_section.dart';
import 'layout.dart';
import 'library/drop_area.dart';
import 'library/import_dialog.dart';
import 'settings/settings_section.dart';
import 'songs/songs_section.dart';
import 'state/editor.dart';
import 'state/navigation.dart';
import 'state/projection.dart';
import 'state/projector.dart';
import 'state/remote.dart';
import 'state/settings.dart';
import 'state/toast.dart';
import 'update/update_dialog.dart';
import 'widgets/projection_bar.dart';

/// Le tre sezioni affiancate, con la barra della proiezione sopra a tutte.
class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});

  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  final _scope = FocusScopeNode(debugLabel: 'Regia');

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }

  /// I tasti della regia. Mentre si scrive restano al campo di testo.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    final keyboard = HardwareKeyboard.instance;
    final key = event.logicalKey;
    final search = ref.read(searchFocusProvider(ref.read(sectionProvider)));

    if (key == LogicalKeyboardKey.keyF && keyboard.isControlPressed) {
      // Mentre si scrive un canto la ricerca non c'è.
      final hidden =
          ref.read(sectionProvider) == Section.songs &&
          ref.read(editorProvider) != null;
      if (event is KeyDownEvent && !hidden) search.requestFocus();
      return KeyEventResult.handled;
    }
    if (_isTyping) {
      if (key != LogicalKeyboardKey.escape) return KeyEventResult.ignored;
      if (event is KeyDownEvent) FocusManager.instance.primaryFocus?.unfocus();
      return KeyEventResult.handled;
    }
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    final commands = ref.read(projectionCommandsProvider);
    final command = switch (key) {
      LogicalKeyboardKey.arrowRight ||
      LogicalKeyboardKey.arrowDown ||
      LogicalKeyboardKey.space => commands.next,
      LogicalKeyboardKey.arrowLeft ||
      LogicalKeyboardKey.arrowUp => commands.previous,
      LogicalKeyboardKey.keyN => commands.toggleBlack,
      LogicalKeyboardKey.escape => commands.clear,
      _ => null,
    };
    if (command == null) return KeyEventResult.ignored;
    // Tenere premuto un tasto non deve far correre le slide.
    if (event is KeyDownEvent) unawaited(command());
    return KeyEventResult.handled;
  }

  bool get _isTyping =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>() !=
      null;

  @override
  Widget build(BuildContext context) {
    final section = ref.watch(sectionProvider);
    final settings = ref.watch(settingsProvider);
    final image = ref.watch(wallpaperImageProvider);
    ref
      ..watch(projectorTargetProvider)
      ..watch(projectorAlertsProvider)
      ..watch(remoteTargetProvider)
      ..watch(windowTitleProvider);

    return Scaffold(
      body: DropArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            _sections(section, settings, image),
            // Fuori da chi ascolta i tasti della regia.
            const ImportDialog(),
            const UpdateDialog(),
          ],
        ),
      ),
    );
  }

  Widget _sections(Section section, AppSettings settings, File? image) =>
      FocusScope(
        node: _scope,
        autofocus: true,
        onKeyEvent: _onKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final layout = DesktopLayout(constraints.biggest);
            return Stack(
              fit: StackFit.expand,
              children: [
                SectionSlider(
                  index: section.index,
                  center: Section.songs.index,
                  parallax: settings.wallpaperMoves,
                  wallpaper: settings.useImage && image != null
                      ? Wallpaper.image(FileImage(image))
                      : Wallpaper(settings.wallpaper),
                  sections: [
                    BibleSection(layout: layout),
                    SongsSection(layout: layout),
                    SettingsSection(layout: layout),
                  ],
                ),
                Stack(
                  children: [
                    MovingPanel(
                      rect: layout.projectionBar,
                      child: ProjectionBar(narrow: layout.narrow),
                    ),
                    _ToastArea(bottom: layout.toastBottom),
                  ],
                ),
              ],
            );
          },
        ),
      );
}

/// L'ultimo avviso, in basso al centro.
class _ToastArea extends ConsumerWidget {
  const _ToastArea({required this.bottom});

  final double bottom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final message = ref.watch(toastProvider);
    if (message == null) return const SizedBox();
    return Positioned(
      left: 14,
      right: 14,
      bottom: bottom,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: RiseIn(
            key: ObjectKey(message),
            child: Toast(
              title: message.title,
              detail: message.detail,
              action: message.action,
              onAction: message.onAction,
              onClose: ref.read(toastProvider.notifier).close,
            ),
          ),
        ),
      ),
    );
  }
}
