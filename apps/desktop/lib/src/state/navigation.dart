import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Le tre sezioni, nell'ordine in cui stanno affiancate.
enum Section { bible, songs, settings }

final sectionProvider = NotifierProvider<SectionController, Section>(
  SectionController.new,
);

class SectionController extends Notifier<Section> {
  @override
  Section build() => Section.songs;

  void goTo(Section section) => state = section;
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
  styles('Stile delle slide', IconPaths.text),
  idle('Schermo d’attesa', IconPaths.waiting),
  remote('Telefono e tablet', IconPaths.devices);

  const SettingsPage(this.label, this.icon);

  final String label;
  final String icon;
}

final settingsPageProvider = NotifierProvider<SettingsPages, SettingsPage>(
  SettingsPages.new,
);

class SettingsPages extends Notifier<SettingsPage> {
  @override
  SettingsPage build() => SettingsPage.appearance;

  void open(SettingsPage page) => state = page;
}
