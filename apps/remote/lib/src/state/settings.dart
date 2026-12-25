import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'store.dart';

/// Le scelte di chi usa il telefono. Il PC ha le sue.
@immutable
class RemoteSettings {
  const RemoteSettings({
    this.appearance = const Appearance(),
    this.wallpaper = WallpaperKind.hills,
    this.twoVerses = true,
    this.volumeKeys = true,
    this.bibleAsList = false,
    this.textSize = 1,
  });

  factory RemoteSettings.read(Store store) {
    const usual = RemoteSettings();
    T choice<T extends Enum>(String key, List<T> values, T otherwise) =>
        values.asNameMap()[store.read(key)] ?? otherwise;
    return RemoteSettings(
      appearance: Appearance(
        brightness: choice(
          'theme',
          Brightness.values,
          usual.appearance.brightness,
        ),
        tint: choice('tint', Tint.values, usual.appearance.tint),
        accent: choice('accent', Accent.values, usual.appearance.accent),
        speed: choice('motion', MotionSpeed.values, usual.appearance.speed),
      ),
      wallpaper: choice('wallpaper', WallpaperKind.values, usual.wallpaper),
      twoVerses: store.read('verses') != 'one',
      volumeKeys: store.read('volume_keys') != 'no',
      bibleAsList: store.read('bible_view') == 'list',
      textSize: (int.tryParse(store.read('text_size') ?? '') ?? 1).clamp(
        0,
        textScales.length - 1,
      ),
    );
  }

  /// Quanto si ingrandiscono le parole in modalità Canto.
  static const textScales = [0.82, 1.0, 1.2, 1.45];

  final Appearance appearance;
  final WallpaperKind wallpaper;

  /// Mostra anche la strofa dopo.
  final bool twoVerses;

  /// Cambia slide con i tasti volume, solo in modalità Comando.
  final bool volumeKeys;
  final bool bibleAsList;

  /// Quale dei [textScales].
  final int textSize;

  Map<String, String> _toMap() => {
    'theme': appearance.brightness.name,
    'tint': appearance.tint.name,
    'accent': appearance.accent.name,
    'motion': appearance.speed.name,
    'wallpaper': wallpaper.name,
    'verses': twoVerses ? 'two' : 'one',
    'volume_keys': volumeKeys ? 'yes' : 'no',
    'bible_view': bibleAsList ? 'list' : 'table',
    'text_size': '$textSize',
  };

  RemoteSettings copyWith({
    Appearance? appearance,
    WallpaperKind? wallpaper,
    bool? twoVerses,
    bool? volumeKeys,
    bool? bibleAsList,
    int? textSize,
  }) => RemoteSettings(
    appearance: appearance ?? this.appearance,
    wallpaper: wallpaper ?? this.wallpaper,
    twoVerses: twoVerses ?? this.twoVerses,
    volumeKeys: volumeKeys ?? this.volumeKeys,
    bibleAsList: bibleAsList ?? this.bibleAsList,
    textSize: textSize ?? this.textSize,
  );
}

final settingsProvider = NotifierProvider<SettingsController, RemoteSettings>(
  SettingsController.new,
);

class SettingsController extends Notifier<RemoteSettings> {
  @override
  RemoteSettings build() => RemoteSettings.read(ref.watch(storeProvider));

  void change(RemoteSettings Function(RemoteSettings current) edit) {
    final before = state._toMap();
    state = edit(state);
    final store = ref.read(storeProvider);
    for (final MapEntry(:key, :value) in state._toMap().entries) {
      if (before[key] != value) store.write(key, value);
    }
  }
}
