import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'look.dart';
import 'settings.dart';
import 'theme_editor.dart';

/// Le sezioni, nell'ordine in cui stanno affiancate. I temi ne hanno una solo in
/// Completa: in Semplice sono una pagina delle impostazioni.
enum Section { bible, songs, settings, themes }

final sectionProvider = NotifierProvider<SectionController, Section>(
  SectionController.new,
);

class SectionController extends Notifier<Section> {
  @override
  Section build() => Section.songs;

  void goTo(Section section) {
    final editor = ref.read(themeEditorProvider.notifier);
    // L'aspetto di un canto non resta aperto da un'altra parte.
    if (ref.read(themeEditorProvider)?.song != null) {
      editor.leave(() {
        editor.close();
        goTo(section);
      });
      return;
    }
    // Nella scheda dei temi ce n'è sempre uno aperto.
    if (section == Section.themes && ref.read(themeEditorProvider) == null) {
      final settings = ref.read(settingsProvider);
      editor.open(themeOf(settings, null));
    }
    state = section;
  }

  /// Dove si modificano temi e aspetto dei canti, con ciò che è già aperto.
  void toEditor() => state = Section.themes;
}

/// I campi di ricerca, per arrivarci da tastiera.
final searchFocusProvider = Provider.family<FocusNode, Section>((ref, section) {
  final node = FocusNode(debugLabel: 'Ricerca ${section.name}');
  ref.onDispose(node.dispose);
  return node;
});

enum SettingsPage {
  appearance('Aspetto', IconPaths.appearance),
  wallpaper('Sfondo', IconPaths.picture),
  library('Canti e Bibbia', IconPaths.library),
  screen('Schermo', IconPaths.projector),
  outputs('Output', IconPaths.projector),
  themes('Temi', IconPaths.text),
  idle('Schermo d’attesa', IconPaths.waiting),
  remote('Telefoni', IconPaths.devices);

  const SettingsPage(this.label, this.icon);

  final String label;
  final String icon;

  /// Le pagine di una modalità.
  static List<SettingsPage> of(AppMode mode) => switch (mode) {
    AppMode.simple => const [
      appearance,
      wallpaper,
      screen,
      themes,
      library,
      remote,
    ],
    AppMode.full => const [outputs, appearance, idle, library, remote],
  };

  /// La pagina che fa le stesse cose in [mode], se lì questa non c'è.
  SettingsPage inMode(AppMode mode) {
    final pages = of(mode);
    if (pages.contains(this)) return this;
    return switch (this) {
      outputs || idle => screen,
      screen => outputs,
      _ => pages.first,
    };
  }

  /// Dove si sceglie lo schermo.
  static SettingsPage whereToProject(AppSettings settings) =>
      screen.inMode(settings.appearance.look.mode);
}

final settingsPageProvider = NotifierProvider<SettingsPages, SettingsPage>(
  SettingsPages.new,
);

class SettingsPages extends Notifier<SettingsPage> {
  @override
  SettingsPage build() =>
      SettingsPage.of(ref.read(settingsProvider).appearance.look.mode).first;

  void open(SettingsPage page) => state = page;
}
