import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import 'output.dart';

/// Tutto ciò che si sceglie nelle impostazioni.
@immutable
class AppSettings {
  const AppSettings({
    this.asksLook = false,
    this.appearance = const Appearance(),
    this.deskColumns = DeskColumns.usual,
    this.wallpaper = WallpaperKind.hills,
    this.imageName,
    this.useImage = false,
    this.wallpaperMoves = true,
    this.blocksInGrid = false,
    this.songsAsSlides = false,
    this.bibleAsList = false,
    this.versionTabs = const [],
    this.projectorOn = true,
    this.projectorScreen,
    this.projectorName = '',
    this.projectorLabel = 'TV 1',
    this.projectorOwn = true,
    this.projectorBlack = false,
    this.moreOutputs = const [],
    this.slideThemes = SlideTheme.samples,
    this.songTheme = _usualTheme,
    this.bibleTheme = _usualTheme,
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
    final songTheme = _id(map['slide_style_songs']);
    final bibleTheme = _id(map['slide_style_bible']);
    final outputs = switch (_json(map['outputs'])) {
      final List<dynamic> outputs => outputs,
      _ => const <dynamic>[],
    };
    final main = outputs
        .whereType<Map<String, dynamic>>()
        .where((o) => o['id'] == Output.main)
        .firstOrNull;
    // Fino alla prima beta della 0.4 Semplice era un aspetto, "classic".
    final look = map['look'] == 'classic' ? 'simple' : map['look'];
    return AppSettings(
      asksLook: !AppLook.values.asNameMap().containsKey(look),
      appearance: Appearance(
        look: AppLook.values.asNameMap()[look] ?? usual.appearance.look,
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
      deskColumns: DeskColumns.parse(map['desk_columns']),
      wallpaper: choice('wallpaper', WallpaperKind.values, usual.wallpaper),
      imageName: (map['wallpaper_image'] ?? '').isEmpty
          ? null
          : map['wallpaper_image'],
      useImage: map['wallpaper'] == 'image',
      wallpaperMoves: map['wallpaper_moves'] != 'no',
      blocksInGrid: map['blocks'] == 'grid',
      songsAsSlides: map['song_view'] == 'slides',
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
      projectorLabel: switch (main?['name']) {
        final String name when name.isNotEmpty => name,
        _ => usual.projectorLabel,
      },
      projectorOwn: main?['own'] != false,
      projectorBlack: main?['rest'] == OutputRest.black.name,
      moreOutputs: [
        for (final output in outputs)
          ?Output.parse(output, songs: songTheme, bible: bibleTheme),
      ],
      slideThemes: _themes(map['slide_styles']) ?? usual.slideThemes,
      songTheme: songTheme,
      bibleTheme: bibleTheme,
      idle: IdleScreen.parse(_json(map['idle_screen'])),
      remoteOn: map['remote_on'] == 'yes',
      remoteNetwork: (map['remote_network'] ?? '').isEmpty
          ? null
          : map['remote_network'],
    );
  }

  static const _usualTheme = 'classico';

  static String _id(String? id) => (id ?? '').isEmpty ? _usualTheme : id!;

  static Object? _json(String? text) {
    try {
      return jsonDecode(text ?? '');
    } on FormatException {
      return null;
    }
  }

  static List<SlideTheme>? _themes(String? text) {
    final json = _json(text);
    if (json is! List) return null;
    final themes = [for (final theme in json) ?SlideTheme.parse(theme)];
    return themes.isEmpty ? null : themes;
  }

  /// Vero finché non si è mai scelto come usare l'app: lo si chiede all'avvio.
  final bool asksLook;
  final Appearance appearance;

  /// Le larghezze dei riquadri nell'aspetto da scrivania.
  final DeskColumns deskColumns;
  final WallpaperKind wallpaper;

  /// Il nome dell'immagine copiata nella cartella della libreria.
  final String? imageName;
  final bool useImage;

  /// Lo sfondo segue lo scorrimento.
  final bool wallpaperMoves;
  final bool blocksInGrid;

  /// Il canto aperto si vede come slide, invece che come testo.
  final bool songsAsSlides;
  final bool bibleAsList;

  /// Le Bibbie nelle schede sopra al testo, da sinistra.
  final List<int> versionTabs;

  /// Mostra le slide sullo schermo scelto.
  final bool projectorOn;

  /// Lo schermo scelto, anche se ora non è collegato. `null` se nessuno l'ha
  /// mai scelto: l'app non occupa uno schermo di sua iniziativa.
  final String? projectorScreen;
  final String projectorName;

  /// Il nome dell'output principale, se rispetta il tema dei singoli canti e se
  /// resta nero quando non si presenta nulla.
  final String projectorLabel;
  final bool projectorOwn;
  final bool projectorBlack;

  /// Gli altri posti dove si vedono le slide.
  final List<Output> moreOutputs;

  /// L'output principale. Le sue scelte si salvano una per una, con i nomi di
  /// quando era l'unico: così chi aggiorna le ritrova.
  Output get mainOutput => Output(
    id: Output.main,
    name: projectorLabel,
    kind: OutputKind.screen,
    on: projectorOn,
    screen: projectorScreen,
    screenName: projectorName,
    songs: songTheme,
    bible: bibleTheme,
    own: projectorOwn,
    rest: projectorBlack
        ? OutputRest.black
        : idle.free
        ? OutputRest.free
        : OutputRest.idle,
  );

  /// Tutti, il principale per primo.
  List<Output> get outputs => [mainOutput, ...moreOutputs];

  Output output(String? id) =>
      moreOutputs.where((o) => o.id == id).firstOrNull ?? mainOutput;

  /// Le stesse scelte con [output] aggiunto, o al posto di quello con il suo id.
  AppSettings withOutput(Output output) => output.isMain
      ? copyWith(
          projectorLabel: output.name,
          projectorOn: output.on,
          projectorScreen: output.screen,
          projectorName: output.screenName,
          songTheme: output.songs,
          bibleTheme: output.bible,
          projectorOwn: output.own,
          projectorBlack: output.rest == OutputRest.black,
          idle: idle.copyWith(free: output.rest == OutputRest.free),
        )
      : copyWith(
          moreOutputs: moreOutputs.any((o) => o.id == output.id)
              ? [for (final o in moreOutputs) o.id == output.id ? output : o]
              : [...moreOutputs, output],
        );

  AppSettings withoutOutput(String id) => copyWith(
    moreOutputs: [
      for (final o in moreOutputs)
        if (o.id != id)
          // Chi lo seguiva torna a mostrare le stesse cose del principale.
          o.follow == id ? o.copyWith(follow: () => Output.main) : o,
    ],
  );

  /// Solo ciò che non sta già nelle altre impostazioni.
  String get _outputs {
    final main = {
      if (projectorLabel != 'TV 1') 'name': projectorLabel,
      if (!projectorOwn) 'own': false,
      if (projectorBlack) 'rest': OutputRest.black.name,
    };
    if (main.isEmpty && moreOutputs.isEmpty) return '';
    return jsonEncode([
      {'id': Output.main, ...main},
      ...moreOutputs,
    ]);
  }

  /// I temi delle slide, e quale vale per i canti e per la Bibbia. Si salvano con
  /// i nomi della 0.3, quando erano stili: così chi aggiorna li ritrova.
  final List<SlideTheme> slideThemes;
  final String songTheme;
  final String bibleTheme;

  /// Cosa si vede sul proiettore quando non si presenta nulla.
  final IdleScreen idle;

  /// Finché non si tocca nulla i temi non si salvano. Appena se ne sceglie uno
  /// servono anche al motore, che li manda al proiettore.
  bool get _usualLook =>
      identical(slideThemes, SlideTheme.samples) &&
      songTheme == _usualTheme &&
      bibleTheme == _usualTheme &&
      moreOutputs.isEmpty;

  /// Accetta i telefoni. All'inizio è spento: accendendolo Windows fa la sua
  /// domanda sul firewall, e così si capisce a cosa serve.
  final bool remoteOn;

  /// La rete da mettere nel QR. `null` se va bene quella scelta dall'app.
  final String? remoteNetwork;

  Map<String, String> toMap() => {
    'look': asksLook ? '' : appearance.look.name,
    'desk_columns': '$deskColumns',
    'theme': appearance.brightness.name,
    'tint': appearance.tint.name,
    'accent': appearance.accent.name,
    'motion': appearance.speed.name,
    'panels': appearance.transparentPanels ? 'transparent' : 'solid',
    'wallpaper': useImage ? 'image' : wallpaper.name,
    'wallpaper_image': imageName ?? '',
    'wallpaper_moves': wallpaperMoves ? 'yes' : 'no',
    'blocks': blocksInGrid ? 'grid' : 'vertical',
    'song_view': songsAsSlides ? 'slides' : 'text',
    'bible_view': bibleAsList ? 'list' : 'table',
    'version_tabs': versionTabs.join(','),
    'projector_on': projectorOn ? 'yes' : 'no',
    'projector_screen': projectorScreen ?? '',
    'projector_name': projectorName,
    'outputs': _outputs,
    'slide_styles': _usualLook ? '' : jsonEncode(slideThemes),
    'slide_style_songs': songTheme,
    'slide_style_bible': bibleTheme,
    'idle_screen': jsonEncode(idle),
    'remote_on': remoteOn ? 'yes' : 'no',
    'remote_network': remoteNetwork ?? '',
  };

  AppSettings copyWith({
    bool? asksLook,
    Appearance? appearance,
    DeskColumns? deskColumns,
    WallpaperKind? wallpaper,
    String? imageName,
    bool? useImage,
    bool? wallpaperMoves,
    bool? blocksInGrid,
    bool? songsAsSlides,
    bool? bibleAsList,
    List<int>? versionTabs,
    bool? projectorOn,
    String? projectorScreen,
    String? projectorName,
    String? projectorLabel,
    bool? projectorOwn,
    bool? projectorBlack,
    List<Output>? moreOutputs,
    List<SlideTheme>? slideThemes,
    String? songTheme,
    String? bibleTheme,
    IdleScreen? idle,
    bool? remoteOn,
    String? remoteNetwork,
  }) => AppSettings(
    asksLook: asksLook ?? this.asksLook,
    appearance: appearance ?? this.appearance,
    deskColumns: deskColumns ?? this.deskColumns,
    wallpaper: wallpaper ?? this.wallpaper,
    imageName: imageName ?? this.imageName,
    useImage: useImage ?? this.useImage,
    wallpaperMoves: wallpaperMoves ?? this.wallpaperMoves,
    blocksInGrid: blocksInGrid ?? this.blocksInGrid,
    songsAsSlides: songsAsSlides ?? this.songsAsSlides,
    bibleAsList: bibleAsList ?? this.bibleAsList,
    versionTabs: versionTabs ?? this.versionTabs,
    projectorOn: projectorOn ?? this.projectorOn,
    projectorScreen: projectorScreen ?? this.projectorScreen,
    projectorName: projectorName ?? this.projectorName,
    projectorLabel: projectorLabel ?? this.projectorLabel,
    projectorOwn: projectorOwn ?? this.projectorOwn,
    projectorBlack: projectorBlack ?? this.projectorBlack,
    moreOutputs: moreOutputs ?? this.moreOutputs,
    slideThemes: slideThemes ?? this.slideThemes,
    songTheme: songTheme ?? this.songTheme,
    bibleTheme: bibleTheme ?? this.bibleTheme,
    idle: idle ?? this.idle,
    remoteOn: remoteOn ?? this.remoteOn,
    remoteNetwork: remoteNetwork ?? this.remoteNetwork,
  );

  /// Le stesse scelte, ma con ciò che riguarda il PC, cioè output e rete,
  /// preso da [other]. Anche l'aspetto, se qui non era ancora stato scelto.
  AppSettings withHardwareOf(AppSettings other) => AppSettings(
    asksLook: asksLook && other.asksLook,
    appearance: asksLook
        ? appearance.copyWith(look: other.appearance.look)
        : appearance,
    deskColumns: other.deskColumns,
    wallpaper: wallpaper,
    imageName: imageName,
    useImage: useImage,
    wallpaperMoves: wallpaperMoves,
    blocksInGrid: blocksInGrid,
    songsAsSlides: songsAsSlides,
    bibleAsList: bibleAsList,
    versionTabs: versionTabs,
    projectorOn: other.projectorOn,
    projectorScreen: other.projectorScreen,
    projectorName: other.projectorName,
    projectorLabel: other.projectorLabel,
    projectorOwn: other.projectorOwn,
    projectorBlack: other.projectorBlack,
    moreOutputs: other.moreOutputs,
    slideThemes: slideThemes,
    songTheme: songTheme,
    bibleTheme: bibleTheme,
    idle: idle,
    remoteOn: other.remoteOn,
    remoteNetwork: other.remoteNetwork,
  );
}

/// Le larghezze dell'elenco, della colonna con l'anteprima e delle categorie.
@immutable
class DeskColumns {
  const DeskColumns(this.list, this.side, [this.categories = 170]);

  /// Un valore che non si capisce vale come quello iniziale.
  factory DeskColumns.parse(String? text) =>
      switch ((text ?? '').split(',').map(int.tryParse).toList()) {
        [final int list, final int side] => DeskColumns(
          list.toDouble(),
          side.toDouble(),
        )._limited,
        [final int list, final int side, final int categories] => DeskColumns(
          list.toDouble(),
          side.toDouble(),
          categories.toDouble(),
        )._limited,
        _ => usual,
      };

  static const usual = DeskColumns(260, 340);

  final double list;
  final double side;
  final double categories;

  DeskColumns drag({double list = 0, double side = 0, double categories = 0}) =>
      DeskColumns(
        this.list + list,
        this.side + side,
        this.categories + categories,
      )._limited;

  DeskColumns get _limited => DeskColumns(
    list.clamp(200, 520),
    side.clamp(270, 520),
    categories.clamp(130, 320),
  );

  @override
  bool operator ==(Object other) =>
      other is DeskColumns &&
      other.list == list &&
      other.side == side &&
      other.categories == categories;

  @override
  int get hashCode => Object.hash(list, side, categories);

  @override
  String toString() => '${list.round()},${side.round()},${categories.round()}';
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
