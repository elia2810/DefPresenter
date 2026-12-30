import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import 'look.dart';
import 'navigation.dart';
import 'output.dart';
import 'settings.dart';
import 'song_look.dart';

/// Il canto di cui si sta cambiando l'aspetto, con le sue slide.
@immutable
class SongInEditor {
  const SongInEditor({
    required this.id,
    required this.title,
    required this.author,
    required this.slides,
    required this.base,
  });

  final int id;
  final String title;
  final String author;
  final List<SlideData> slides;

  /// Il tema che avrebbe senza un aspetto suo.
  final SlideTheme base;
}

/// Ciò che è aperto nell'editor, con ciò a cui si può tornare: un tema, oppure
/// l'aspetto di un canto solo.
@immutable
class ThemeDraft {
  const ThemeDraft(
    this.look, {
    this.song,
    this.slide = 0,
    this.single = false,
    this.selected,
    this.past = const [],
    this.next = const [],
    this.saved = true,
  });

  ThemeDraft.of(SlideTheme theme, {bool saved = true})
    : this(
        SongLook(theme: theme),
        selected: theme.words.id,
        saved: saved,
      );

  /// Con un tema c'è sempre `look.theme`, e nessuna slide diversa.
  final SongLook look;

  /// `null` se si modifica un tema.
  final SongInEditor? song;

  /// La slide del canto che si sta guardando.
  final int slide;

  /// Le modifiche valgono solo per lei, e per quelle con le stesse parole.
  final bool single;

  /// L'id dell'elemento scelto, oppure [background].
  final String? selected;
  final List<SongLook> past;
  final List<SongLook> next;

  /// Falso se ci sono modifiche che andrebbero perse.
  final bool saved;

  /// Al posto dell'id di un elemento, quando si è scelto lo sfondo.
  static const background = '#sfondo';

  /// Il tema che si vede, e a cui si applicano le modifiche.
  SlideTheme get theme => _themeOf(look);

  SlideTheme _themeOf(SongLook look) =>
      song == null ? look.theme! : SongStyle(song!.base, look).of(_text);

  String get _text =>
      song == null || song!.slides.isEmpty ? '' : song!.slides[slide].text;

  /// La slide [index] ha un aspetto diverso dalle altre.
  bool isDifferent(int index) =>
      look.slides.containsKey(song?.slides[index].text);

  /// Lo stesso aspetto, con [theme] dove valgono le modifiche.
  SongLook lookWith(SlideTheme theme) => single
      ? SongLook(theme: look.theme, slides: {...look.slides, _text: theme})
      : SongLook(theme: theme, slides: look.slides);

  bool get isBackground => selected == background;

  SlideElement? get element =>
      theme.elements.where((e) => e.id == selected).firstOrNull;

  Iterable<String> get files => [
    for (final look in [look, ...past, ...next]) ...look.files,
  ];

  ThemeDraft copyWith({
    SongLook? look,
    int? slide,
    bool? single,
    String? Function()? selected,
    List<SongLook>? past,
    List<SongLook>? next,
    bool? saved,
  }) => ThemeDraft(
    look ?? this.look,
    song: song,
    slide: slide ?? this.slide,
    single: single ?? this.single,
    selected: selected != null ? selected() : this.selected,
    past: past ?? this.past,
    next: next ?? this.next,
    saved: saved ?? this.saved,
  );
}

final themeEditorProvider = NotifierProvider<ThemeEditor, ThemeDraft?>(
  ThemeEditor.new,
);

/// Le modifiche a un tema o all'aspetto di un canto. Finché non si salva, sugli
/// schermi resta la versione di prima.
class ThemeEditor extends Notifier<ThemeDraft?> {
  static const _mostSteps = 50;

  /// Com'era prima di cominciare a trascinare.
  SongLook? _before;
  int _added = 0;

  @override
  ThemeDraft? build() => null;

  LookActions get _look => ref.read(lookProvider);
  bool get _desk => ref.read(settingsProvider).appearance.look == AppLook.desk;

  /// Apre un tema, con le parole già scelte: sono ciò che si cambia più spesso.
  void open(SlideTheme theme) => _start(ThemeDraft.of(theme));

  /// Una copia di [theme] da modificare.
  void create(SlideTheme theme) =>
      _start(ThemeDraft.of(_look.copyOf(theme), saved: false));

  void _start(ThemeDraft draft) {
    _before = null;
    state = draft;
  }

  /// Apre [theme] dove si modificano i temi, secondo l'aspetto dell'app.
  void show(SlideTheme theme) => leave(() {
    open(theme);
    if (_desk) ref.read(sectionProvider.notifier).toEditor();
  });

  /// Apre l'aspetto di un canto, con le sue slide.
  void showSong(SongDetails song, {int slide = 0}) {
    if (song.slides.isEmpty) return;
    leave(() {
      final look = SongLook.parse(song.look) ?? const SongLook();
      final base = ref
          .read(songStyleProvider((theme: song.theme, look: null)))
          .base;
      final draft = ThemeDraft(
        look,
        song: SongInEditor(
          id: song.id,
          title: song.title,
          author: song.author,
          slides: song.slides,
          base: base,
        ),
        slide: slide,
      );
      _start(
        draft.copyWith(
          single: draft.isDifferent(slide),
          selected: () => draft.theme.words.id,
        ),
      );
      ref.read(sectionProvider.notifier).toEditor();
    });
  }

  /// Fa [next] se non si perde nulla, altrimenti prima lo chiede.
  void leave(VoidCallback next) {
    if (state?.saved ?? true) {
      next();
    } else {
      ref.read(leavingProvider.notifier).ask(next);
    }
  }

  void close() {
    final song = state?.song;
    state = null;
    _before = null;
    unawaited(_look.clean());
    // Da un canto si torna al canto.
    if (song != null && ref.read(sectionProvider) == Section.themes) {
      ref.read(sectionProvider.notifier).goTo(Section.songs);
    }
  }

  void save() {
    final draft = state;
    if (draft == null) return;
    switch (draft.song) {
      case final song?:
        unawaited(_look.makeForSong(song.id, draft.look));
      case null:
        _look.save(draft.theme);
    }
    state = draft.copyWith(saved: true);
  }

  /// Toglie l'aspetto fatto apposta: il canto torna al suo tema.
  Future<void> backToTheme() async {
    final song = state?.song;
    if (song == null) return;
    state = state!.copyWith(saved: true);
    await _look.makeForSong(song.id, null);
    close();
  }

  /// Le modifiche non servono più.
  void forget() => state = state?.copyWith(saved: true);

  void select(String? id) => state = state?.copyWith(selected: () => id);

  /// Guarda un'altra slide del canto. Se è diversa, le modifiche valgono per lei.
  void look(int slide) {
    final draft = state;
    if (draft == null) return;
    drop();
    _seen(state!.copyWith(slide: slide, single: draft.isDifferent(slide)));
  }

  /// Per chi valgono le modifiche: solo questa slide, o tutte le altre. Da una
  /// slide diversa si passa a una che si vedrà cambiare.
  void changeOnly({required bool shown}) {
    final draft = state;
    final slides = draft?.song?.slides;
    if (draft == null || slides == null) return;
    if (shown || !draft.isDifferent(draft.slide)) {
      _seen(draft.copyWith(single: shown));
      return;
    }
    for (var i = 0; i < slides.length; i++) {
      if (!draft.isDifferent(i)) {
        _seen(draft.copyWith(slide: i, single: false));
        return;
      }
    }
  }

  /// Tra una slide e l'altra gli elementi possono non essere gli stessi.
  void _seen(ThemeDraft draft) => state = draft.element == null
      ? draft.copyWith(
          selected: () =>
              draft.isBackground ? draft.selected : draft.theme.words.id,
        )
      : draft;

  /// La slide che si sta guardando torna come le altre.
  void likeOthers() {
    final draft = state;
    if (draft == null || !draft.isDifferent(draft.slide)) return;
    final slides = {...draft.look.slides}..remove(draft._text);
    _put(SongLook(theme: draft.look.theme, slides: slides), draft.look);
    _seen(state!.copyWith(single: false));
  }

  /// Una modifica che si può annullare.
  void change(SlideTheme theme, {String? select}) {
    final draft = state;
    if (draft == null || theme == draft.theme) return;
    _put(draft.lookWith(theme), draft.look);
    if (select != null) this.select(select);
  }

  void changeElement(SlideElement element) {
    final draft = state;
    if (draft != null) change(draft.theme.withElement(element));
  }

  /// Mentre si trascina: si vede subito, ma conta come una modifica sola quando
  /// si lascia con [drop].
  void drag(SlideTheme theme) {
    final draft = state;
    if (draft == null) return;
    _before ??= draft.look;
    state = draft.copyWith(look: draft.lookWith(theme));
  }

  void drop() {
    final (draft, before) = (state, _before);
    _before = null;
    if (draft == null || before == null || before == draft.look) return;
    _put(draft.look, before);
  }

  void _put(SongLook look, SongLook before) {
    final past = [...state!.past, before];
    state = state!.copyWith(
      look: look,
      past: past.length > _mostSteps ? past.sublist(1) : past,
      next: const [],
      saved: false,
    );
  }

  void undo() {
    final draft = state;
    if (draft == null || draft.past.isEmpty) return;
    _go(
      draft.copyWith(
        look: draft.past.last,
        past: draft.past.sublist(0, draft.past.length - 1),
        next: [draft.look, ...draft.next],
        saved: false,
      ),
    );
  }

  void redo() {
    final draft = state;
    if (draft == null || draft.next.isEmpty) return;
    _go(
      draft.copyWith(
        look: draft.next.first,
        past: [...draft.past, draft.look],
        next: draft.next.sublist(1),
        saved: false,
      ),
    );
  }

  /// Tornando indietro la slide può non essere più diversa.
  void _go(ThemeDraft draft) => state = draft.song == null
      ? draft
      : draft.copyWith(single: draft.isDifferent(draft.slide));

  String _freeId(SlideTheme theme) {
    final used = {for (final e in theme.elements) e.id};
    String id;
    do {
      id = 'e${++_added}';
    } while (used.contains(id));
    return id;
  }

  /// Aggiunge un elemento e lo sceglie. Forme, immagini e video vanno dietro alle
  /// parole, il resto davanti.
  void add(ElementKind kind, {ElementShape? shape}) {
    final theme = state?.theme;
    if (theme == null) return;
    var element = SlideElement.fresh(kind, _freeId(theme));
    element = switch (shape) {
      null || ElementShape.line => element,
      ElementShape.rectangle => element.copyWith(x: 30, y: 38, w: 40, h: 24),
      _ => element.copyWith(x: 44, y: 39.5, w: 12, h: 21),
    }.copyWith(shape: shape);
    // Se lì c'è già un elemento uguale, un poco più in là.
    while (theme.elements.any((e) => e.x == element.x && e.y == element.y)) {
      element = element.copyWith(x: element.x + 2, y: element.y + 2);
    }
    final behind = kind == ElementKind.shape || kind.isFile;
    final elements = [...theme.elements];
    elements.insert(
      behind
          ? elements.indexWhere((e) => e.kind == ElementKind.words)
          : elements.length,
      element,
    );
    change(theme.copyWith(elements: elements), select: element.id);
  }

  /// Aggiunge un'immagine o un video, chiedendo subito il file.
  Future<void> addFile(ElementKind kind) async {
    add(kind);
    final element = state?.element;
    if (element != null) await pickFile(element);
  }

  /// Le parole ci sono sempre, e una volta sola.
  void duplicate() {
    final draft = state;
    final element = draft?.element;
    if (element == null || element.kind == ElementKind.words) return;
    final id = _freeId(draft!.theme);
    change(
      draft.theme.copyWith(
        elements: [
          ...draft.theme.elements,
          element.copyWith(id: id, x: element.x + 3, y: element.y + 3),
        ],
      ),
      select: id,
    );
  }

  void remove() {
    final draft = state;
    final element = draft?.element;
    if (element == null || element.kind == ElementKind.words) return;
    change(
      draft!.theme.copyWith(
        elements: [
          for (final e in draft.theme.elements)
            if (e.id != element.id) e,
        ],
      ),
    );
    select(null);
  }

  /// Avvicina o allontana di un posto l'elemento scelto.
  void reorder(int step) {
    final draft = state;
    if (draft == null) return;
    final elements = [...draft.theme.elements];
    final from = elements.indexWhere((e) => e.id == draft.selected);
    final to = from + step;
    if (from < 0 || to < 0 || to >= elements.length) return;
    elements.insert(to, elements.removeAt(from));
    change(draft.theme.copyWith(elements: elements));
  }

  /// Sposta l'elemento scelto, in percento dello schermo.
  void nudge(double dx, double dy) {
    final element = state?.element;
    if (element == null || element.locked) return;
    changeElement(element.copyWith(x: element.x + dx, y: element.y + dy));
  }

  /// L'indirizzo di un QR. Falso se è troppo lungo.
  bool setQr(SlideElement element, String text) {
    final trimmed = text.trim();
    final dark = trimmed.isEmpty
        ? const <bool>[]
        : ref.read(engineProvider).qrCode(trimmed);
    if (dark == null) return false;
    var side = 0;
    while (side * side < dark.length) {
      side++;
    }
    changeElement(
      element.copyWith(
        text: trimmed,
        code: dark.isEmpty ? '' : QrCode.pack(side, dark),
      ),
    );
    return true;
  }

  Future<void> pickFile(SlideElement element) async {
    final video = element.kind == ElementKind.video;
    final name = await _look.pickFile(video: video);
    // Mentre si sceglieva il file il tema può essere cambiato.
    final now = state?.theme.elements
        .where((e) => e.id == element.id)
        .firstOrNull;
    if (name == null || now == null) return;
    changeElement(
      video ? now.copyWith(video: name) : now.copyWith(image: name),
    );
  }

  Future<void> pickBackground({required bool video}) async {
    final id = state?.theme.id;
    final name = await _look.pickFile(video: video);
    final theme = state?.theme;
    if (name == null || theme == null || theme.id != id) return;
    change(
      video
          ? theme.copyWith(video: name, background: SlideBackground.video)
          : theme.copyWith(image: name, background: SlideBackground.image),
    );
  }
}

/// Cosa si vuole fare con delle modifiche ancora da salvare.
final leavingProvider = NotifierProvider<Leaving, VoidCallback?>(Leaving.new);

class Leaving extends Notifier<VoidCallback?> {
  @override
  VoidCallback? build() => null;

  void ask(VoidCallback next) => state = next;

  void stay() => state = null;

  /// Salva, oppure lascia perdere le modifiche, e poi va avanti.
  void go({required bool save}) {
    final next = state;
    state = null;
    final editor = ref.read(themeEditorProvider.notifier);
    save ? editor.save() : editor.forget();
    next?.call();
  }
}

/// Per chi si sta scegliendo un tema: uno o più canti, oppure una categoria.
sealed class ThemeTarget {
  const ThemeTarget();
}

class SongThemeTarget extends ThemeTarget {
  const SongThemeTarget(this.songs);

  final List<int> songs;
}

class CategoryThemeTarget extends ThemeTarget {
  const CategoryThemeTarget(this.id);

  final int id;
}

class OutputThemeTarget extends ThemeTarget {
  const OutputThemeTarget(this.output, {required this.bible});

  final Output output;
  final bool bible;
}

final themeTargetProvider = NotifierProvider<ThemeTargets, ThemeTarget?>(
  ThemeTargets.new,
);

class ThemeTargets extends Notifier<ThemeTarget?> {
  @override
  ThemeTarget? build() => null;

  void open(ThemeTarget target) => state = target;

  void close() => state = null;
}
