import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import 'categories.dart';
import 'editor.dart';
import 'library.dart';
import 'output.dart';
import 'projection.dart';
import 'settings.dart';
import 'song_look.dart';
import 'songs.dart';
import 'theme_editor.dart';
import 'toast.dart';

/// Apre la finestra di Windows per scegliere un video.
final videoPickerProvider = Provider<Future<String?> Function()>(
  (ref) => () async {
    // I formati che si vedono sia su Windows sia su Android.
    const videos = XTypeGroup(
      label: 'Video',
      extensions: ['mp4', 'm4v', 'mov'],
    );
    return (await openFile(acceptedTypeGroups: const [videos]))?.path;
  },
);

/// Il tema con questo [id], se c'è ancora. Altrimenti quello dei canti o della
/// Bibbia.
SlideTheme themeOf(AppSettings settings, String? id, {bool bible = false}) {
  SlideTheme? find(String? id) =>
      settings.slideThemes.where((t) => t.id == id).firstOrNull;
  return find(id) ??
      find(bible ? settings.bibleTheme : settings.songTheme) ??
      SlideTheme.classic;
}

/// Il tema scelto per un canto o per una sua categoria, e l'aspetto fatto apposta
/// per lui.
typedef SongTheme = ({String? theme, String? look});

/// Come si vedono le slide di un canto.
final songStyleProvider = Provider.autoDispose.family<SongStyle, SongTheme>(
  (ref, song) => SongStyle(
    ref.watch(settingsProvider.select((s) => themeOf(s, song.theme))),
    SongLook.parse(song.look),
  ),
);

/// Il tema di una slide su un output. È la stessa scelta che fa il server per chi
/// disegna altrove: vedi `views.rs`.
SlideTheme themeOn(AppSettings settings, Output output, LiveContent? live) {
  SlideTheme? find(String id) =>
      settings.slideThemes.where((t) => t.id == id).firstOrNull;
  final bible = live?.slide.reference != null;
  final usual =
      find(bible ? output.bible : output.songs) ??
      themeOf(settings, null, bible: bible);
  if (live == null || !output.own) return usual;
  final theme = live.theme == null ? null : find(live.theme!);
  return SongStyle(
    theme ?? usual,
    SongLook.parse(live.look),
  ).of(live.slide.text);
}

/// Ciò che fa vedere un telefono con le stesse cose di un altro output.
Output shownBy(AppSettings settings, Output output) => output.follow == null
    ? output
    : settings.output(output.follow).copyWith(rest: output.rest);

/// Il tema di ciò che è in proiezione sull'output principale, o dei canti se non
/// c'è nulla.
final liveThemeProvider = Provider<SlideTheme>((ref) {
  final settings = ref.watch(settingsProvider);
  return themeOn(settings, settings.mainOutput, ref.watch(liveProvider));
});

/// Come si vedrà il canto che si sta scrivendo.
final draftStyleProvider = Provider<SongStyle>((ref) {
  final id = ref.watch(editorProvider.select((draft) => draft?.id));
  final song = id == null ? null : ref.watch(songProvider(id)).value;
  // Un canto nuovo entrerà nella categoria aperta.
  final theme = id == null
      ? ref.watch(openCategoryProvider)?.theme
      : song?.theme;
  return ref.watch(songStyleProvider((theme: theme, look: song?.look)));
});

/// Quanti canti hanno scelto ogni tema.
final themeUsesProvider = FutureProvider<Map<String, int>>(
  (ref) => ref.watch(engineProvider).themeUses(),
);

/// Ciò che dice la slide [index] di un canto.
SlideContent songContent(
  List<SlideData> slides,
  int index, {
  required String title,
  required String author,
}) => SlideContent(
  text: slides[index].text,
  label: slides[index].label,
  reference: slides[index].reference,
  title: title,
  author: author,
  index: index,
  total: slides.length,
);

extension LiveSlide on LiveContent? {
  SlideContent get content => switch (this) {
    final live? => songContent(
      live.slides,
      live.index,
      title: live.title,
      author: live.subtitle,
    ),
    null => SlideContent.empty,
  };
}

final lookProvider = Provider(LookActions.new);

/// Ciò che si può fare con temi e schermo d'attesa.
class LookActions {
  LookActions(this._ref);

  final Ref _ref;

  /// Di più confondono, e viaggerebbero tutti a ogni avvio.
  static const mostThemes = 40;

  SettingsController get _settings => _ref.read(settingsProvider.notifier);
  AppSettings get _now => _ref.read(settingsProvider);
  ToastController get _toast => _ref.read(toastProvider.notifier);

  /// Salva un tema nuovo, o le modifiche a uno che c'è già.
  void save(SlideTheme theme) => _settings.change((s) {
    final known = s.slideThemes.any((t) => t.id == theme.id);
    return s.copyWith(
      slideThemes: known
          ? [
              for (final other in s.slideThemes)
                other.id == theme.id ? theme : other,
            ]
          : [...s.slideThemes, theme],
    );
  });

  /// Una copia di [theme] con un nome suo, ancora da salvare.
  SlideTheme copyOf(SlideTheme theme) {
    final used = {for (final t in _now.slideThemes) t.name};
    var name = 'Il mio tema';
    for (var i = 2; used.contains(name); i++) {
      name = 'Il mio tema $i';
    }
    return theme.copyWith(
      id: 'tema-${DateTime.now().microsecondsSinceEpoch}',
      name: name,
    );
  }

  /// Chi usava questo tema torna a quello solito. L'ultimo non si elimina.
  Future<void> remove(SlideTheme theme) async {
    final left = [
      for (final t in _now.slideThemes)
        if (t.id != theme.id) t,
    ];
    if (left.isEmpty) return;
    String kept(String id) => id == theme.id ? left.first.id : id;
    _settings.change(
      (s) => s.copyWith(
        slideThemes: left,
        songTheme: kept(s.songTheme),
        bibleTheme: kept(s.bibleTheme),
        moreOutputs: [
          for (final o in s.moreOutputs)
            o.copyWith(songs: kept(o.songs), bible: kept(o.bible)),
        ],
      ),
    );
    await _toast.guard('Non riesco a togliere il tema dai canti', () async {
      await _ref.read(engineProvider).forgetTheme(theme.id);
      _ref.read(libraryProvider).refreshSongs();
    });
    await clean();
  }

  /// Il tema dei canti, o della Bibbia, su un output. Con [on] falso torna il
  /// primo diverso da questo.
  void useOn(
    Output output,
    SlideTheme theme, {
    required bool bible,
    bool on = true,
  }) => _settings.change((s) {
    final id = on ? theme.id : _other(theme);
    final now = s.output(output.id);
    return s.withOutput(
      bible ? now.copyWith(bible: id) : now.copyWith(songs: id),
    );
  });

  String _other(SlideTheme theme) =>
      _now.slideThemes.where((t) => t.id != theme.id).firstOrNull?.id ??
      theme.id;

  /// Il tema di uno o più canti. Con `null` vale quello della categoria.
  ///
  /// Un aspetto fatto apposta coprirebbe il tema scelto: si toglie.
  Future<void> useForSong(List<int> songs, String? theme) =>
      _assign((engine) async {
        if (theme != null) {
          for (final id in songs) {
            if ((await engine.song(id))?.look != null) {
              await engine.setSongLook(id, null);
            }
          }
        }
        await engine.setSongTheme(songs, theme);
      });

  /// Il canto torna come gli altri: niente aspetto suo e niente tema scelto.
  Future<void> useUsual(int song) async {
    await makeForSong(song, null);
    await useForSong([song], null);
  }

  /// Dà a un canto un aspetto fatto apposta. Con `null` torna al suo tema.
  Future<void> makeForSong(int song, SongLook? look) async {
    await _toast.guard('Non riesco a cambiare l’aspetto', () async {
      await _ref.read(engineProvider).setSongLook(song, look?.text);
      _ref.read(libraryProvider).refreshSongs();
    });
    await clean();
  }

  Future<void> useForCategory(int category, String? theme) =>
      _assign((engine) => engine.setCategoryTheme(category, theme));

  Future<void> _assign(Future<void> Function(Engine engine) change) =>
      _toast.guard('Non riesco a cambiare il tema', () async {
        // Quelli di partenza si salvano solo quando servono al motore.
        if (identical(_now.slideThemes, SlideTheme.samples)) {
          _settings.change((s) => s.copyWith(slideThemes: [...s.slideThemes]));
        }
        await change(_ref.read(engineProvider));
        _ref.read(libraryProvider).refreshSongs();
      });

  /// Chiede un'immagine o un video per un tema e restituisce il nome della
  /// copia. `null` se si annulla.
  Future<String?> pickFile({required bool video}) => _pick(video: video);

  Future<void> pickForIdle({required bool video}) async {
    final name = await _pick(video: video);
    if (name == null) return;
    _settings.change(
      (s) => s.copyWith(
        idle: video
            ? s.idle.copyWith(video: name, kind: IdleKind.video)
            : s.idle.copyWith(image: name, kind: IdleKind.image),
      ),
    );
    await clean();
  }

  static const _prefix = 'slide-';

  /// Ne tiene una copia accanto alla libreria: lo sfondo resta anche se il file
  /// originale viene spostato.
  Future<String?> _pick({required bool video}) => _toast.guard<String?>(
    video ? 'Non riesco a copiare il video' : 'Non riesco a copiare la foto',
    () async {
      final source = await _ref.read(
        video ? videoPickerProvider : imagePickerProvider,
      )();
      if (source == null) return null;
      final extension = source.split('.').last.toLowerCase();
      final name =
          '$_prefix${DateTime.now().millisecondsSinceEpoch}.$extension';
      await File(source).copy(_path(name));
      return name;
    },
  );

  String _path(String name) =>
      '${_ref.read(libraryFolderProvider)}${Platform.pathSeparator}$name';

  /// Toglie i file che non usa più nessuno. Quelli ancora aperti sul proiettore
  /// restano, e se ne andranno la prossima volta.
  Future<void> clean() async {
    final settings = _now;
    final List<String> looks;
    try {
      looks = await _ref.read(engineProvider).songLooks();
    } on Object catch (error) {
      // Senza sapere cosa usano i canti non si toglie nulla.
      debugPrint('Aspetti dei canti non letti: $error');
      return;
    }
    final used = {
      settings.idle.image,
      settings.idle.video,
      for (final theme in settings.slideThemes) ...theme.files,
      for (final look in looks) ...?SongLook.parse(look)?.files,
      // Anche ciò a cui si può ancora tornare con Annulla.
      ...?_ref.read(themeEditorProvider)?.files,
    };
    final folder = Directory(_ref.read(libraryFolderProvider));
    try {
      for (final file in folder.listSync()) {
        final name = file.uri.pathSegments.last;
        if (file is! File || !name.startsWith(_prefix) || used.contains(name)) {
          continue;
        }
        try {
          await file.delete();
        } on FileSystemException {
          // È ancora in uso.
        }
      }
    } on FileSystemException {
      // Un file in più nella cartella non dà fastidio.
    }
  }
}
