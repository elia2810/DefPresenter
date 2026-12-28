import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'look.dart';
import 'settings.dart';
import 'theme_editor.dart';

/// Le sezioni, nell'ordine in cui stanno affiancate. I temi ne hanno una solo da
/// scrivania: nel Classico sono una pagina delle impostazioni.
enum Section { bible, songs, settings, themes }

final sectionProvider = NotifierProvider<SectionController, Section>(
  SectionController.new,
);

class SectionController extends Notifier<Section> {
  @override
  Section build() => Section.songs;

  void goTo(Section section) {
    // Nella scheda dei temi ce n'è sempre uno aperto.
    if (section == Section.themes && ref.read(themeEditorProvider) == null) {
      final settings = ref.read(settingsProvider);
      ref.read(themeEditorProvider.notifier).open(themeOf(settings, null));
    }
    state = section;
  }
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
  reading('Canti e Bibbia', IconPaths.lines),
  library('Libreria', IconPaths.library),
  projector('Proiettore', IconPaths.projector),
  themes('Temi', IconPaths.text),
  idle('Schermo d’attesa', IconPaths.waiting),
  remote('Telefono e tablet', IconPaths.devices);

  const SettingsPage(this.label, this.icon);

  final String label;
  final String icon;

  /// Da scrivania non c'è uno sfondo da scegliere, e i temi hanno la loro
  /// scheda.
  bool get onDesk => this != wallpaper && this != themes;
}

final settingsPageProvider = NotifierProvider<SettingsPages, SettingsPage>(
  SettingsPages.new,
);

class SettingsPages extends Notifier<SettingsPage> {
  @override
  SettingsPage build() => SettingsPage.appearance;

  void open(SettingsPage page) => state = page;
}
