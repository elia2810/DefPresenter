import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'bible/bible_section.dart';
import 'layout.dart';
import 'settings/settings_section.dart';
import 'songs/songs_section.dart';
import 'state/navigation.dart';
import 'state/projection.dart';
import 'state/settings.dart';
import 'widgets/projection_bar.dart';

/// Le tre sezioni affiancate, con la barra "In proiezione" sopra a tutte.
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
      if (event is KeyDownEvent) search.requestFocus();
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
    final live = ref.watch(liveProvider) != null;
    final settings = ref.watch(settingsProvider);
    final image = ref.watch(wallpaperImageProvider);

    return Scaffold(
      body: FocusScope(
        node: _scope,
        autofocus: true,
        onKeyEvent: _onKey,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final layout = DesktopLayout(constraints.biggest, live: live);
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
                      visible: live,
                      hiddenOffset: const Offset(0, 110),
                      hiddenScale: 1,
                      child: ProjectionBar(narrow: layout.narrow),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
