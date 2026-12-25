import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'bible.dart';
import 'settings.dart';

/// Quante versioni stanno affiancate sopra al testo.
const mostVersionTabs = 3;

/// Le Bibbie nelle schede: quelle scelte, poi le altre finché c'è posto. Quella
/// in uso c'è sempre.
List<BibleItem> versionTabs(
  List<BibleItem> bibles,
  List<int> chosen,
  int? active,
) {
  final byId = {for (final b in bibles) b.id: b};
  final tabs = <BibleItem>{
    for (final id in chosen) ?byId[id],
    ...bibles,
  }.take(mostVersionTabs).toList();
  final current = byId[active];
  if (current != null && !tabs.any((b) => b.id == active)) tabs.last = current;
  return tabs;
}

final versionTabsProvider = Provider<List<BibleItem>>(
  (ref) => versionTabs(
    ref.watch(biblesProvider).value ?? const [],
    ref.watch(settingsProvider.select((s) => s.versionTabs)),
    ref.watch(activeBibleProvider).value?.id,
  ),
);

/// La sigla di una Bibbia, o il nome se non ne ha una.
String shortName(BibleItem bible) =>
    bible.abbreviation.isEmpty ? bible.name : bible.abbreviation;

final versionsProvider = Provider(Versions.new);

class Versions {
  Versions(this._ref);

  final Ref _ref;

  /// Cambia versione senza perdere il versetto scelto.
  Future<void> open(int bibleId) {
    _ref.read(selectedVerseProvider.notifier).keepAcrossBibles();
    return _ref.read(openChapterProvider.notifier).changeBible(bibleId);
  }

  /// Mette una Bibbia in una scheda e la apre. Se era già in un'altra scheda le
  /// due si scambiano di posto.
  Future<void> replace(int tab, int bibleId) async {
    final ids = [for (final b in _ref.read(versionTabsProvider)) b.id];
    final before = ids.indexOf(bibleId);
    if (before >= 0) ids[before] = ids[tab];
    ids[tab] = bibleId;
    _ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(versionTabs: ids));
    await open(bibleId);
  }
}
