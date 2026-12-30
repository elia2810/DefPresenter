import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'bible/bible_section.dart';
import 'desk/desk_frame.dart';
import 'layout.dart';
import 'library/category_dialog.dart';
import 'library/drop_area.dart';
import 'library/import_dialog.dart';
import 'look/look_chooser.dart';
import 'settings/outputs_page.dart';
import 'settings/settings_section.dart';
import 'songs/songs_section.dart';
import 'state/editor.dart';
import 'state/navigation.dart';
import 'state/picks.dart';
import 'state/projection.dart';
import 'state/projector.dart';
import 'state/remote.dart';
import 'state/settings.dart';
import 'state/songs.dart';
import 'state/theme_editor.dart';
import 'state/toast.dart';
import 'state/web_output.dart';
import 'themes/theme_editor_view.dart';
import 'themes/theme_picker.dart';
import 'themes/themes_section.dart';
import 'update/update_dialog.dart';
import 'widgets/projection_bar.dart';
import 'widgets/projection_panel.dart';

/// Le tre sezioni, con ciò che è in proiezione sempre in vista. Le sezioni sono
/// le stesse con ogni aspetto: cambia dove stanno e come ci si arriva.
class Shell extends ConsumerStatefulWidget {
  const Shell({super.key});

  @override
  ConsumerState<Shell> createState() => _ShellState();
}

class _ShellState extends ConsumerState<Shell> {
  final _scope = FocusScopeNode(debugLabel: 'Regia');

  /// Cambiando aspetto le sezioni passano da un guscio all'altro senza perdere
  /// ciò che c'è dentro, per esempio un canto non ancora salvato.
  final _bible = GlobalKey();
  final _songs = GlobalKey();
  final _settings = GlobalKey();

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
    if (_goTo(key, keyboard)) return KeyEventResult.handled;
    if (keyboard.isControlPressed ||
        keyboard.isAltPressed ||
        keyboard.isMetaPressed) {
      return KeyEventResult.ignored;
    }
    if (key == LogicalKeyboardKey.f2) {
      if (event is KeyDownEvent) _edit();
      return KeyEventResult.handled;
    }
    // Prima si smette di scegliere: lo schermo resta com'è.
    if (key == LogicalKeyboardKey.escape &&
        ref.read(sectionProvider) == Section.songs &&
        ref.read(songPicksProvider) != null) {
      if (event is KeyDownEvent) ref.read(songPicksProvider.notifier).stop();
      return KeyEventResult.handled;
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

  /// Ctrl e un numero portano alle sezioni, nell'ordine delle schede. I temi ne
  /// hanno una solo da scrivania.
  bool _goTo(LogicalKeyboardKey key, HardwareKeyboard keyboard) {
    if (!keyboard.isControlPressed || keyboard.isAltPressed) return false;
    final desk = ref.read(settingsProvider).appearance.look == AppLook.desk;
    final section = switch (key) {
      LogicalKeyboardKey.digit1 => Section.songs,
      LogicalKeyboardKey.digit2 => Section.bible,
      LogicalKeyboardKey.digit3 => desk ? Section.themes : Section.settings,
      LogicalKeyboardKey.digit4 when desk => Section.settings,
      _ => null,
    };
    if (section == null) return false;
    ref.read(sectionProvider.notifier).goTo(section);
    return true;
  }

  /// Modifica il canto aperto.
  void _edit() {
    final id = ref.read(openSongProvider);
    if (id == null ||
        ref.read(sectionProvider) != Section.songs ||
        ref.read(editorProvider) != null) {
      return;
    }
    unawaited(ref.read(editorProvider.notifier).editById(id));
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
      ..watch(webOutputsProvider)
      ..watch(remoteTargetProvider)
      ..watch(windowTitleProvider);

    // I due aspetti hanno l'editor in posti diversi: cambiando si chiude.
    ref.listen(settingsProvider.select((s) => s.appearance.look), (_, _) {
      ref.read(themeEditorProvider.notifier).close();
    });

    return Scaffold(
      body: DropArea(
        child: Stack(
          fit: StackFit.expand,
          children: [
            _sections(section, settings, image),
            // Fuori da chi ascolta i tasti della regia.
            const ImportDialog(),
            const CategoryDialog(),
            const ThemePicker(),
            const AddOutputDialog(),
            const ThemeEditorLayer(),
            const LeaveThemeDialog(),
            const LookChooser(),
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
            // Dal tema e non dalle impostazioni: mentre il tema cambia misure e
            // disposizione devono restare d’accordo.
            final look = context.shape.look;
            final layout = DesktopLayout.of(
              constraints.biggest,
              look,
              settings.deskColumns,
            );
            List<Widget> sections(DesktopLayout layout) => [
              BibleSection(key: _bible, layout: layout),
              SongsSection(key: _songs, layout: layout),
              SettingsSection(key: _settings, layout: layout),
              if (look == AppLook.desk) ThemesSection(layout: layout),
            ];
            if (look == AppLook.desk) {
              return DeskFrame(
                sections: sections,
                index: section.index,
                toast: (bottom) => _ToastArea(bottom: bottom),
              );
            }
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
                  sections: sections(layout),
                ),
                Stack(
                  children: [
                    if (layout.projection case final rect?)
                      MovingPanel(
                        key: const ValueKey('riquadro'),
                        rect: rect,
                        child: const ProjectionPanel(),
                      )
                    else
                      MovingPanel(
                        key: const ValueKey('barra'),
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
