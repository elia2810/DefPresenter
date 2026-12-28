import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'songs.dart';

/// I canti scelti insieme, per metterli in una categoria o in scaletta. `null`
/// se non se ne sta scegliendo nessuno.
final songPicksProvider = NotifierProvider<SongPicks, List<int>?>(
  SongPicks.new,
);

class SongPicks extends Notifier<List<int>?> {
  /// Da dove parte una scelta con Maiusc.
  int? _anchor;

  @override
  List<int>? build() => null;

  void start() => state = const [];

  void stop() => state = null;

  void toggle(int id) {
    final picked = state ?? const [];
    _anchor = id;
    state = picked.contains(id)
        ? [
            for (final other in picked)
              if (other != id) other,
          ]
        : [...picked, id];
  }

  /// Un clic su un canto. Con Ctrl ([add]) si aggiunge agli altri, con Maiusc
  /// ([range]) si prendono tutti quelli in mezzo secondo [listed].
  ///
  /// Con [stays] si continua a scegliere anche senza tasti, finché non si
  /// smette. Risponde falso se il canto va aperto.
  bool click(
    int id,
    List<int> listed, {
    required bool add,
    required bool range,
    required bool stays,
  }) {
    final open = ref.read(openSongProvider);
    final from = listed.indexOf(_anchor ?? open ?? -1);
    if (range && from >= 0) {
      final to = listed.indexOf(id);
      final (first, last) = from < to ? (from, to) : (to, from);
      state = listed.sublist(first, last + 1);
      return true;
    }
    if (add || range || (stays && state != null)) {
      // Il canto aperto è già scelto: gli altri si aggiungono a lui.
      if (state == null && !stays && open != null) state = [open];
      toggle(id);
      if (stays || state!.length > 1) return true;
      // Uno solo è un canto aperto come sempre.
      final left = state!.firstOrNull;
      state = null;
      if (left != null) ref.read(openSongProvider.notifier).open(left);
      return true;
    }
    state = null;
    _anchor = id;
    return false;
  }
}
