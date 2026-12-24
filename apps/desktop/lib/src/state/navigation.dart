import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
