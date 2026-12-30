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
  reading('Canti e Bibbia', IconPaths.lines),
  library('Libreria', IconPaths.library),
  projector('Proiettore', IconPaths.projector),
  outputs('Output', IconPaths.projector),
  themes('Temi', IconPaths.text),
  idle('Schermo d’attesa', IconPaths.waiting),
  remote('Telefono e tablet', IconPaths.devices);

  const SettingsPage(this.label, this.icon);

  final String label;
  final String icon;

  /// Le pagine dell'aspetto [look]. Da scrivania non c'è uno sfondo da scegliere, i
  /// temi hanno la loro scheda e gli schermi possono essere più di uno.
  static List<SettingsPage> of(AppLook look) => switch (look) {
    AppLook.desk => const [outputs, appearance, idle, reading, library, remote],
    AppLook.classic => const [
      appearance,
      wallpaper,
      reading,
      library,
      projector,
      themes,
      idle,
      remote,
    ],
  };

  /// Dove si sceglie lo schermo.
  static SettingsPage whereToProject(AppSettings settings) =>
      of(settings.appearance.look).contains(outputs) ? outputs : projector;
}

final settingsPageProvider = NotifierProvider<SettingsPages, SettingsPage>(
  SettingsPages.new,
);

class SettingsPages extends Notifier<SettingsPage> {
  @override
  SettingsPage build() =>
      SettingsPage.of(ref.read(settingsProvider).appearance.look).first;

  /// La pagina aperta, o la prima se in questo aspetto non c'è.
  static SettingsPage shown(SettingsPage page, AppLook look) {
    final pages = SettingsPage.of(look);
    return pages.contains(page) ? page : pages.first;
  }

  void open(SettingsPage page) => state = page;
}
