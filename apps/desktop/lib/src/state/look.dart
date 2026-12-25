import 'dart:async';
import 'dart:io';

import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'settings.dart';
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

/// Lo stile delle slide di un canto o della Bibbia.
SlideStyle styleOf(AppSettings settings, {required bool bible}) {
  final id = bible ? settings.bibleStyle : settings.songStyle;
  return settings.slideStyles.where((s) => s.id == id).firstOrNull ??
      SlideStyle.classic;
}

final songStyleProvider = Provider<SlideStyle>(
  (ref) => styleOf(ref.watch(settingsProvider), bible: false),
);

final bibleStyleProvider = Provider<SlideStyle>(
  (ref) => styleOf(ref.watch(settingsProvider), bible: true),
);

/// Lo stile aperto nelle impostazioni. Non è detto che sia in uso.
final editedStyleProvider = NotifierProvider<EditedStyle, String>(
  EditedStyle.new,
);

class EditedStyle extends Notifier<String> {
  @override
  String build() => ref.read(settingsProvider).songStyle;

  void open(String id) => state = id;
}

final lookProvider = Provider(LookActions.new);

/// Ciò che si può fare con stili e schermo d'attesa.
class LookActions {
  LookActions(this._ref);

  final Ref _ref;

  /// Tanti quanti stanno su una riga: di più non servono e confondono.
  static const mostStyles = 12;

  SettingsController get _settings => _ref.read(settingsProvider.notifier);
  AppSettings get _now => _ref.read(settingsProvider);

  void edit(SlideStyle style) => _settings.change(
    (s) => s.copyWith(
      slideStyles: [
        for (final other in s.slideStyles) other.id == style.id ? style : other,
      ],
    ),
  );

  /// Una copia di [style], subito aperta.
  void duplicate(SlideStyle style) {
    final id = 'stile-${DateTime.now().microsecondsSinceEpoch}';
    _settings.change(
      (s) => s.copyWith(
        slideStyles: [
          ...s.slideStyles,
          style.copyWith(id: id, name: _freeName()),
        ],
      ),
    );
    _ref.read(editedStyleProvider.notifier).open(id);
  }

  String _freeName() {
    final used = {for (final s in _now.slideStyles) s.name};
    var name = 'Il mio stile';
    for (var i = 2; used.contains(name); i++) {
      name = 'Il mio stile $i';
    }
    return name;
  }

  /// Chi usava questo stile passa al primo rimasto. L'ultimo non si elimina.
  void remove(SlideStyle style) {
    final left = [
      for (final s in _now.slideStyles)
        if (s.id != style.id) s,
    ];
    if (left.isEmpty) return;
    String kept(String id) => id == style.id ? left.first.id : id;
    _settings.change(
      (s) => s.copyWith(
        slideStyles: left,
        songStyle: kept(s.songStyle),
        bibleStyle: kept(s.bibleStyle),
      ),
    );
    _ref.read(editedStyleProvider.notifier).open(left.first.id);
    unawaited(_clean());
  }

  void useForSongs(SlideStyle style) =>
      _settings.change((s) => s.copyWith(songStyle: style.id));

  void useForBible(SlideStyle style) =>
      _settings.change((s) => s.copyWith(bibleStyle: style.id));

  Future<void> pickForStyle(SlideStyle style, {required bool video}) async {
    final name = await _pick(video: video);
    if (name == null) return;
    // Mentre si sceglieva il file lo stile può essere cambiato.
    final now = _now.slideStyles.where((s) => s.id == style.id).firstOrNull;
    if (now == null) return;
    edit(
      video
          ? now.copyWith(video: name, background: SlideBackground.video)
          : now.copyWith(image: name, background: SlideBackground.image),
    );
    await _clean();
  }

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
    await _clean();
  }

  static const _prefix = 'slide-';

  /// Ne tiene una copia accanto alla libreria: lo sfondo resta anche se il file
  /// originale viene spostato.
  Future<String?> _pick({required bool video}) =>
      _ref.read(toastProvider.notifier).guard<String?>(
        video
            ? 'Non riesco a copiare il video'
            : 'Non riesco a copiare la foto',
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
  Future<void> _clean() async {
    final settings = _now;
    final used = {
      settings.idle.image,
      settings.idle.video,
      for (final s in settings.slideStyles) ...[s.image, s.video],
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
