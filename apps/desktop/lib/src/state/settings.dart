import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';

/// Tutto ciò che si sceglie nelle impostazioni.
@immutable
class AppSettings {
  const AppSettings({
    this.appearance = const Appearance(),
    this.wallpaper = WallpaperKind.hills,
    this.imageName,
    this.useImage = false,
    this.wallpaperMoves = true,
    this.blocksInGrid = false,
    this.bibleAsList = false,
    this.versionTabs = const [],
    this.projectorOn = true,
    this.projectorScreen,
    this.projectorName = '',
    this.slideStyles = SlideStyle.samples,
    this.songStyle = _usualStyle,
    this.bibleStyle = _usualStyle,
    this.idle = const IdleScreen(),
    this.remoteOn = false,
    this.remoteNetwork,
  });

  /// Un valore sconosciuto, per esempio di una versione più nuova, vale come
  /// se non ci fosse.
  factory AppSettings.fromMap(Map<String, String> map) {
    const usual = AppSettings();
    T choice<T extends Enum>(String key, List<T> values, T otherwise) =>
        values.asNameMap()[map[key]] ?? otherwise;
    return AppSettings(
      appearance: Appearance(
        brightness: choice(
          'theme',
          Brightness.values,
          usual.appearance.brightness,
        ),
        tint: choice('tint', Tint.values, usual.appearance.tint),
        accent: choice('accent', Accent.values, usual.appearance.accent),
        speed: choice('motion', MotionSpeed.values, usual.appearance.speed),
        transparentPanels: map['panels'] == 'transparent',
      ),
      wallpaper: choice('wallpaper', WallpaperKind.values, usual.wallpaper),
      imageName: (map['wallpaper_image'] ?? '').isEmpty
          ? null
          : map['wallpaper_image'],
      useImage: map['wallpaper'] == 'image',
      wallpaperMoves: map['wallpaper_moves'] != 'no',
      blocksInGrid: map['blocks'] == 'grid',
      bibleAsList: map['bible_view'] == 'list',
      versionTabs: [
        for (final id in (map['version_tabs'] ?? '').split(','))
          ?int.tryParse(id),
      ],
      projectorOn: map['projector_on'] != 'no',
      projectorScreen: (map['projector_screen'] ?? '').isEmpty
          ? null
          : map['projector_screen'],
      projectorName: map['projector_name'] ?? '',
      slideStyles: _styles(map['slide_styles']) ?? usual.slideStyles,
      songStyle: _id(map['slide_style_songs']),
      bibleStyle: _id(map['slide_style_bible']),
      idle: IdleScreen.parse(_json(map['idle_screen'])),
      remoteOn: map['remote_on'] == 'yes',
      remoteNetwork: (map['remote_network'] ?? '').isEmpty
          ? null
          : map['remote_network'],
    );
  }

  static const _usualStyle = 'classico';

  static String _id(String? id) => (id ?? '').isEmpty ? _usualStyle : id!;

  static Object? _json(String? text) {
    try {
      return jsonDecode(text ?? '');
    } on FormatException {
      return null;
    }
  }

  static List<SlideStyle>? _styles(String? text) {
    final json = _json(text);
    if (json is! List) return null;
    final styles = [for (final style in json) ?SlideStyle.parse(style)];
    return styles.isEmpty ? null : styles;
  }

  final Appearance appearance;
  final WallpaperKind wallpaper;

  /// Il nome dell'immagine copiata nella cartella della libreria.
  final String? imageName;
  final bool useImage;

  /// Lo sfondo segue lo scorrimento.
  final bool wallpaperMoves;
  final bool blocksInGrid;
  final bool bibleAsList;

  /// Le Bibbie nelle schede sopra al testo, da sinistra.
  final List<int> versionTabs;

  /// Mostra le slide sullo schermo scelto.
  final bool projectorOn;

  /// Lo schermo scelto, anche se ora non è collegato. `null` se nessuno l'ha
  /// mai scelto: l'app non occupa uno schermo di sua iniziativa.
  final String? projectorScreen;
  final String projectorName;

  /// Gli stili delle slide, e quale vale per i canti e per la Bibbia.
  final List<SlideStyle> slideStyles;
  final String songStyle;
  final String bibleStyle;

  /// Cosa si vede sul proiettore quando non si presenta nulla.
  final IdleScreen idle;

  /// Finché non si tocca nulla gli stili non si salvano. Appena se ne sceglie
  /// uno servono anche al motore, che li manda al proiettore.
  bool get _usualLook =>
      identical(slideStyles, SlideStyle.samples) &&
      songStyle == _usualStyle &&
      bibleStyle == _usualStyle;

  /// Accetta i telefoni. All'inizio è spento: accendendolo Windows fa la sua
  /// domanda sul firewall, e così si capisce a cosa serve.
  final bool remoteOn;

  /// La rete da mettere nel QR. `null` se va bene quella scelta dall'app.
  final String? remoteNetwork;

  Map<String, String> toMap() => {
    'theme': appearance.brightness.name,
    'tint': appearance.tint.name,
    'accent': appearance.accent.name,
    'motion': appearance.speed.name,
    'panels': appearance.transparentPanels ? 'transparent' : 'solid',
    'wallpaper': useImage ? 'image' : wallpaper.name,
    'wallpaper_image': imageName ?? '',
    'wallpaper_moves': wallpaperMoves ? 'yes' : 'no',
    'blocks': blocksInGrid ? 'grid' : 'vertical',
    'bible_view': bibleAsList ? 'list' : 'table',
    'version_tabs': versionTabs.join(','),
    'projector_on': projectorOn ? 'yes' : 'no',
    'projector_screen': projectorScreen ?? '',
    'projector_name': projectorName,
    'slide_styles': _usualLook ? '' : jsonEncode(slideStyles),
    'slide_style_songs': songStyle,
    'slide_style_bible': bibleStyle,
    'idle_screen': jsonEncode(idle),
    'remote_on': remoteOn ? 'yes' : 'no',
    'remote_network': remoteNetwork ?? '',
  };

  AppSettings copyWith({
    Appearance? appearance,
    WallpaperKind? wallpaper,
    String? imageName,
    bool? useImage,
    bool? wallpaperMoves,
    bool? blocksInGrid,
    bool? bibleAsList,
    List<int>? versionTabs,
    bool? projectorOn,
    String? projectorScreen,
    String? projectorName,
    List<SlideStyle>? slideStyles,
    String? songStyle,
    String? bibleStyle,
    IdleScreen? idle,
    bool? remoteOn,
    String? remoteNetwork,
  }) => AppSettings(
    appearance: appearance ?? this.appearance,
    wallpaper: wallpaper ?? this.wallpaper,
    imageName: imageName ?? this.imageName,
    useImage: useImage ?? this.useImage,
    wallpaperMoves: wallpaperMoves ?? this.wallpaperMoves,
    blocksInGrid: blocksInGrid ?? this.blocksInGrid,
    bibleAsList: bibleAsList ?? this.bibleAsList,
    versionTabs: versionTabs ?? this.versionTabs,
    projectorOn: projectorOn ?? this.projectorOn,
    projectorScreen: projectorScreen ?? this.projectorScreen,
    projectorName: projectorName ?? this.projectorName,
    slideStyles: slideStyles ?? this.slideStyles,
    songStyle: songStyle ?? this.songStyle,
    bibleStyle: bibleStyle ?? this.bibleStyle,
    idle: idle ?? this.idle,
    remoteOn: remoteOn ?? this.remoteOn,
    remoteNetwork: remoteNetwork ?? this.remoteNetwork,
  );

  /// Le stesse scelte, ma con ciò che riguarda il PC, cioè schermo e rete,
  /// preso da [other].
  AppSettings withHardwareOf(AppSettings other) => AppSettings(
    appearance: appearance,
    wallpaper: wallpaper,
    imageName: imageName,
    useImage: useImage,
    wallpaperMoves: wallpaperMoves,
    blocksInGrid: blocksInGrid,
    bibleAsList: bibleAsList,
    versionTabs: versionTabs,
    projectorOn: other.projectorOn,
    projectorScreen: other.projectorScreen,
    projectorName: other.projectorName,
    slideStyles: slideStyles,
    songStyle: songStyle,
    bibleStyle: bibleStyle,
    idle: idle,
    remoteOn: other.remoteOn,
    remoteNetwork: other.remoteNetwork,
  );
}

/// Le impostazioni lette all'avvio. Si impostano in `main`.
final initialSettingsProvider = Provider((ref) => const AppSettings());

/// La cartella della libreria, dove sta anche l'immagine di sfondo.
final libraryFolderProvider = Provider<String>(
  (ref) => throw UnimplementedError('libraryFolderProvider'),
);

/// Apre la finestra di Windows per scegliere un'immagine.
final imagePickerProvider = Provider<Future<String?> Function()>(
  (ref) => () async {
    const images = XTypeGroup(
      label: 'Immagini',
      extensions: ['jpg', 'jpeg', 'png', 'webp', 'bmp', 'gif'],
    );
    return (await openFile(acceptedTypeGroups: const [images]))?.path;
  },
);

final settingsProvider = NotifierProvider<SettingsController, AppSettings>(
  SettingsController.new,
);

class SettingsController extends Notifier<AppSettings> {
  @override
  AppSettings build() => ref.watch(initialSettingsProvider);

  /// Rilegge le scelte salvate, dopo il ripristino di una copia. Schermo e rete
  /// restano quelli di adesso: la copia può venire da un altro PC.
  Future<void> reload() async {
    final before = state;
    final saved = AppSettings.fromMap(
      await ref.read(engineProvider).settings(),
    );
    // Prima lo stato letto, così si salva solo la differenza.
    state = saved.withHardwareOf(before);
    _save(saved, state);
  }

  /// Applica subito le scelte e salva solo ciò che è cambiato.
  void change(AppSettings Function(AppSettings current) edit) {
    final before = state;
    state = edit(state);
    _save(before, state);
  }

  void _save(AppSettings before, AppSettings after) {
    final old = before.toMap();
    final engine = ref.read(engineProvider);
    for (final MapEntry(:key, :value) in after.toMap().entries) {
      if (old[key] != value) {
        unawaited(
          engine.setSetting(key, value).onError((error, _) {
            debugPrint('Impostazione $key non salvata: $error');
          }),
        );
      }
    }
  }

  /// Chiede un'immagine e ne tiene una copia: lo sfondo resta anche se il file
  /// originale viene spostato.
  Future<void> pickImage() async {
    final source = await ref.read(imagePickerProvider)();
    if (source == null) return;
    final folder = ref.read(libraryFolderProvider);
    final extension = source.split('.').last.toLowerCase();
    // Un nome sempre nuovo, altrimenti Flutter mostra l'immagine di prima.
    final name = 'sfondo-${DateTime.now().millisecondsSinceEpoch}.$extension';
    await File(source).copy('$folder${Platform.pathSeparator}$name');
    final old = state.imageName;
    change((s) => s.copyWith(imageName: name, useImage: true));
    if (old != null) {
      try {
        await File('$folder${Platform.pathSeparator}$old').delete();
      } on FileSystemException {
        // Una copia vecchia rimasta lì non dà fastidio.
      }
    }
  }
}

/// Il file dell'immagine scelta. `null` anche se il file non c'è più, per
/// esempio con una copia che viene da un altro PC.
final wallpaperImageProvider = Provider<File?>((ref) {
  final name = ref.watch(settingsProvider.select((s) => s.imageName));
  if (name == null) return null;
  final folder = ref.watch(libraryFolderProvider);
  final file = File('$folder${Platform.pathSeparator}$name');
  return file.existsSync() ? file : null;
});
