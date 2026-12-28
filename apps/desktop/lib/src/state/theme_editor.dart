import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import 'look.dart';
import 'navigation.dart';
import 'settings.dart';

/// Il tema aperto nell'editor, con ciò a cui si può tornare.
@immutable
class ThemeDraft {
  const ThemeDraft(
    this.theme, {
    this.selected,
    this.past = const [],
    this.next = const [],
    this.saved = true,
  });

  final SlideTheme theme;

  /// L'id dell'elemento scelto.
  final String? selected;
  final List<SlideTheme> past;
  final List<SlideTheme> next;

  /// Falso se ci sono modifiche che andrebbero perse.
  final bool saved;

  SlideElement? get element =>
      theme.elements.where((e) => e.id == selected).firstOrNull;

  Iterable<String> get files => [
    for (final theme in [theme, ...past, ...next]) ...theme.files,
  ];

  ThemeDraft select(String? id) =>
      ThemeDraft(theme, selected: id, past: past, next: next, saved: saved);
}

final themeEditorProvider = NotifierProvider<ThemeEditor, ThemeDraft?>(
  ThemeEditor.new,
);

/// Le modifiche a un tema. Da scrivania si salvano una alla volta, nel Classico
/// tutte insieme con "Salva".
class ThemeEditor extends Notifier<ThemeDraft?> {
  static const _mostSteps = 50;

  /// Com'era prima di cominciare a trascinare.
  SlideTheme? _before;
  int _added = 0;

  @override
  ThemeDraft? build() => null;

  bool get _savesAlone =>
      ref.read(settingsProvider).appearance.look == AppLook.desk;

  LookActions get _look => ref.read(lookProvider);

  /// Apre un tema, con le parole già scelte: sono ciò che si cambia più spesso.
  void open(SlideTheme theme) {
    _before = null;
    state = ThemeDraft(theme, selected: theme.words.id);
  }

  /// Una copia di [theme] da modificare.
  void create(SlideTheme theme) {
    final copy = _look.copyOf(theme);
    open(copy);
    if (_savesAlone) {
      _look.save(copy);
    } else {
      state = ThemeDraft(copy, selected: copy.words.id, saved: false);
    }
  }

  /// Apre [theme] dove si modificano i temi, secondo l'aspetto dell'app.
  void show(SlideTheme theme) {
    open(theme);
    if (_savesAlone) {
      ref.read(sectionProvider.notifier).goTo(Section.themes);
    }
  }

  void close() {
    state = null;
    _before = null;
    unawaited(_look.clean());
  }

  void save() {
    final draft = state;
    if (draft == null) return;
    _look.save(draft.theme);
    state = ThemeDraft(
      draft.theme,
      selected: draft.selected,
      past: draft.past,
      next: draft.next,
    );
  }

  void select(String? id) => state = state?.select(id);

  /// Una modifica che si può annullare.
  void change(SlideTheme theme, {String? select}) {
    final draft = state;
    if (draft == null || theme == draft.theme) return;
    _put(theme, draft.theme, select ?? draft.selected);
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
    _before ??= draft.theme;
    state = ThemeDraft(
      theme,
      selected: draft.selected,
      past: draft.past,
      next: draft.next,
      saved: draft.saved,
    );
  }

  void drop() {
    final (draft, before) = (state, _before);
    _before = null;
    if (draft == null || before == null || before == draft.theme) return;
    _put(draft.theme, before, draft.selected);
  }

  void _put(SlideTheme theme, SlideTheme before, String? selected) {
    final past = [...state!.past, before];
    _show(
      ThemeDraft(
        theme,
        selected: selected,
        past: past.length > _mostSteps ? past.sublist(1) : past,
        saved: false,
      ),
    );
  }

  void _show(ThemeDraft draft) {
    state = draft;
    if (_savesAlone) save();
  }

  void undo() {
    final draft = state;
    if (draft == null || draft.past.isEmpty) return;
    _show(
      ThemeDraft(
        draft.past.last,
        selected: draft.selected,
        past: draft.past.sublist(0, draft.past.length - 1),
        next: [draft.theme, ...draft.next],
        saved: false,
      ),
    );
  }

  void redo() {
    final draft = state;
    if (draft == null || draft.next.isEmpty) return;
    _show(
      ThemeDraft(
        draft.next.first,
        selected: draft.selected,
        past: [...draft.past, draft.theme],
        next: draft.next.sublist(1),
        saved: false,
      ),
    );
  }

  String _freeId(SlideTheme theme) {
    final used = {for (final e in theme.elements) e.id};
    String id;
    do {
      id = 'e${++_added}';
    } while (used.contains(id));
    return id;
  }

  void add(ElementKind kind) {
    final theme = state?.theme;
    if (theme == null) return;
    var element = SlideElement.fresh(kind, _freeId(theme));
    // Se lì c'è già un elemento uguale, un poco più in là.
    while (theme.elements.any((e) => e.x == element.x && e.y == element.y)) {
      element = element.copyWith(x: element.x + 2, y: element.y + 2);
    }
    change(
      theme.copyWith(elements: [...theme.elements, element]),
      select: element.id,
    );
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

  Future<void> pickImage(SlideElement element) async {
    final name = await _look.pickFile(video: false);
    // Mentre si sceglieva il file il tema può essere cambiato.
    final now = state?.theme.elements
        .where((e) => e.id == element.id)
        .firstOrNull;
    if (name == null || now == null) return;
    changeElement(now.copyWith(image: name));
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

final themeTargetProvider = NotifierProvider<ThemeTargets, ThemeTarget?>(
  ThemeTargets.new,
);

class ThemeTargets extends Notifier<ThemeTarget?> {
  @override
  ThemeTarget? build() => null;

  void open(ThemeTarget target) => state = target;

  void close() => state = null;
}
