import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../engine/engine.dart';
import 'toast.dart';

/// I canti in scaletta, in ordine.
final setlistProvider = AsyncNotifierProvider<Setlist, List<SongItem>>(
  Setlist.new,
);

/// Solo gli id, per sapere chi c'è.
final setlistIdsProvider = Provider<List<int>>(
  (ref) => [
    for (final song in ref.watch(setlistProvider).value ?? const <SongItem>[])
      song.id,
  ],
);

class Setlist extends AsyncNotifier<List<SongItem>> {
  /// L'ordine voluto, anche mentre il motore lo sta ancora salvando.
  List<int> _ids = const [];

  @override
  Future<List<SongItem>> build() async {
    final songs = await ref.watch(engineProvider).setlist();
    _ids = [for (final song in songs) song.id];
    return songs;
  }

  Future<void> add(List<int> ids) => _save([
    ..._ids,
    for (final id in ids)
      if (!_ids.contains(id)) id,
  ]);

  Future<void> remove(List<int> ids) => _save([
    for (final id in _ids)
      if (!ids.contains(id)) id,
  ]);

  Future<void> toggle(int id) => _ids.contains(id) ? remove([id]) : add([id]);

  /// Mette i canti al posto [index], anche se erano già in scaletta.
  Future<void> place(List<int> ids, int index) {
    final others = [
      for (final id in _ids)
        if (!ids.contains(id)) id,
    ];
    return _save(
      others..insertAll(math.min(index, others.length), ids.toSet()),
    );
  }

  /// Sposta un canto di un posto.
  Future<void> move(int id, int step) async {
    final index = _ids.indexOf(id) + step;
    if (index < 0 || index >= _ids.length) return;
    await place([id], index);
  }

  /// La vuota, e per qualche secondo si può tornare indietro.
  Future<void> clear() async {
    final before = _ids;
    if (before.isEmpty) return;
    await _save(const []);
    if (_ids.isNotEmpty) return;
    ref
        .read(toastProvider.notifier)
        .display(
          ToastMessage(
            'Scaletta svuotata',
            'I canti restano in libreria.',
            action: 'Annulla',
            onAction: () {
              ref.read(toastProvider.notifier).close();
              add(before);
            },
          ),
        );
  }

  Future<void> _save(List<int> ids) async {
    _ids = ids;
    // Chi c'è già si vede subito al posto nuovo.
    final known = {
      for (final song in state.value ?? const <SongItem>[]) song.id: song,
    };
    state = AsyncData([for (final id in ids) ?known[id]]);
    final engine = ref.read(engineProvider);
    final songs = await ref.read(toastProvider.notifier).guard(
      'Non riesco a salvare la scaletta',
      () async {
        await engine.setSetlist(ids);
        return engine.setlist();
      },
    );
    // Intanto può essere cambiata di nuovo: vale l'ultima.
    if (!identical(ids, _ids)) return;
    if (songs == null) {
      ref.invalidateSelf();
    } else {
      _ids = [for (final song in songs) song.id];
      state = AsyncData(songs);
    }
  }
}
