import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/categories.dart';
import '../state/look.dart';
import '../state/settings.dart';
import '../state/theme_editor.dart';
import 'theme_board.dart';
import 'theme_panels.dart';

enum _Tab {
  elements('Elementi'),
  background('Sfondo'),
  layers('Livelli'),
  chosen('Scelto');

  const _Tab(this.label);

  final String label;
}

/// L'editor dei temi: a sinistra cosa si può aggiungere, al centro la slide, a
/// destra l'elemento scelto. In una finestra stretta i pannelli stanno sotto.
class ThemeEditorView extends ConsumerStatefulWidget {
  const ThemeEditorView({super.key, required this.draft});

  final ThemeDraft draft;

  @override
  ConsumerState<ThemeEditorView> createState() => _ThemeEditorViewState();
}

class _ThemeEditorViewState extends ConsumerState<ThemeEditorView> {
  final _focus = FocusNode(debugLabel: 'Editor dei temi');
  _Tab _tab = _Tab.elements;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focus.requestFocus();
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  bool get _isTyping =>
      FocusManager.instance.primaryFocus?.context
          ?.findAncestorStateOfType<EditableTextState>() !=
      null;

  /// I tasti dell'editor. Ciò che non serve qui prosegue verso la regia.
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (event is KeyUpEvent || _isTyping) return KeyEventResult.ignored;
    final keyboard = HardwareKeyboard.instance;
    final editor = ref.read(themeEditorProvider.notifier);
    final element = widget.draft.element;
    final key = event.logicalKey;
    if (keyboard.isControlPressed) {
      final command = switch (key) {
        LogicalKeyboardKey.keyZ when keyboard.isShiftPressed => editor.redo,
        LogicalKeyboardKey.keyZ => editor.undo,
        LogicalKeyboardKey.keyY => editor.redo,
        LogicalKeyboardKey.keyD => editor.duplicate,
        _ => null,
      };
      if (command == null) return KeyEventResult.ignored;
      command();
      return KeyEventResult.handled;
    }
    if (element == null) return KeyEventResult.ignored;
    final step = keyboard.isShiftPressed ? 5.0 : 0.5;
    switch (key) {
      case LogicalKeyboardKey.arrowLeft:
        editor.nudge(-step, 0);
      case LogicalKeyboardKey.arrowRight:
        editor.nudge(step, 0);
      case LogicalKeyboardKey.arrowUp:
        editor.nudge(0, -step);
      case LogicalKeyboardKey.arrowDown:
        editor.nudge(0, step);
      case LogicalKeyboardKey.delete || LogicalKeyboardKey.backspace:
        editor.remove();
      case LogicalKeyboardKey.escape:
        editor.select(null);
      default:
        return KeyEventResult.ignored;
    }
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final desk = context.shape.isDesk;
    return Focus(
      focusNode: _focus,
      onKeyEvent: _onKey,
      child: ColoredBox(
        color: desk ? context.colors.sky : context.colors.near,
        child: LayoutBuilder(
          builder: (context, constraints) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!desk) _Header(draft: widget.draft),
              Expanded(
                child: constraints.maxWidth < 860
                    ? _stacked(context)
                    : _beside(context, constraints.maxWidth),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _beside(BuildContext context, double width) {
    final shape = context.shape;
    final small = width < 1100;
    final left = _tab == _Tab.chosen ? _Tab.elements : _tab;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: shape(0, Splitter.thickness),
      children: [
        SizedBox(
          width: shape(small ? 230 : 270, small ? 200 : 228),
          child: _surface(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _tabs(left, const [
                  _Tab.elements,
                  _Tab.background,
                  _Tab.layers,
                ]),
                Expanded(child: _panel(left)),
              ],
            ),
          ),
        ),
        Expanded(child: _center(context)),
        SizedBox(
          width: shape(small ? 260 : 322, small ? 250 : 270),
          child: _surface(
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (shape.isDesk)
                  DeskBar(
                    title:
                        widget.draft.element?.kind.caption ??
                        'Niente di scelto',
                  ),
                Expanded(child: _panel(_Tab.chosen)),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _stacked(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Expanded(child: _center(context)),
      Expanded(
        child: _surface(
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _tabs(_tab, _Tab.values),
              Expanded(child: _panel(_tab)),
            ],
          ),
        ),
      ),
    ],
  );

  /// Senza angoli: i pannelli dell'editor stanno a filo in tutti e due gli
  /// aspetti.
  Widget _surface(Widget child) => Panel(radius: 0, child: child);

  Widget _tabs(_Tab value, List<_Tab> tabs) => Padding(
    padding: EdgeInsets.all(context.shape(10, 6)),
    child: SegmentedSelector(
      // Affiancati al testo ognuno è largo quanto il suo nome.
      expand: tabs.length == _Tab.values.length,
      compact: true,
      options: {for (final tab in tabs) tab: tab.label},
      value: value,
      onChanged: (tab) => setState(() => _tab = tab),
    ),
  );

  Widget _panel(_Tab tab) => switch (tab) {
    _Tab.elements => const ElementsPanel(),
    _Tab.background => BackgroundPanel(theme: widget.draft.theme),
    _Tab.layers => LayersPanel(draft: widget.draft),
    _Tab.chosen => ElementPanel(element: widget.draft.element),
  };

  Widget _center(BuildContext context) {
    final shape = context.shape;
    final board = Listener(
      // Così i tasti arrivano all'editor e non a un campo di prima.
      onPointerDown: (_) => _focus.requestFocus(),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        // Cliccando fuori dalla slide non resta niente di scelto.
        onTap: () => ref.read(themeEditorProvider.notifier).select(null),
        child: Padding(
          padding: EdgeInsets.all(shape(30, 26)),
          child: ThemeBoard(draft: widget.draft),
        ),
      ),
    );
    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (shape.isDesk) _Header(draft: widget.draft),
        _Toolbar(element: widget.draft.element),
        Expanded(child: board),
        if (!shape.isDesk)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: Text(
              'Trascina per spostare, tira i pallini per ingrandire.',
              textAlign: TextAlign.center,
              style: TextStyles.small.copyWith(color: context.colors.muted),
            ),
          ),
      ],
    );
    return shape.isDesk ? _surface(content) : content;
  }
}

/// Il nome del tema, annulla e rifai, con cosa provarlo e per chi vale.
class _Header extends ConsumerWidget {
  const _Header({required this.draft});

  final ThemeDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.read(themeEditorProvider.notifier);
    final shape = context.shape;
    final sample = ref.watch(themeSampleProvider);
    final row = LayoutBuilder(
      builder: (context, constraints) {
        final roomy = constraints.maxWidth >= shape(860, 600);
        return Row(
          spacing: shape(8, 4),
          children: [
            if (!shape.isDesk)
              draft.saved
                  ? NumberButton(
                      icon: IconPaths.close,
                      semanticLabel: 'Chiudi',
                      onTap: editor.close,
                    )
                  : ConfirmButton(
                      anchor: (context, open) => NumberButton(
                        icon: IconPaths.close,
                        semanticLabel: 'Chiudi',
                        onTap: open,
                      ),
                      confirmation: const Confirmation(
                        title: 'Chiudere senza salvare?',
                        detail: 'Le modifiche a questo tema si perdono.',
                        action: 'Chiudi',
                      ),
                      onConfirmed: editor.close,
                    ),
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: shape(240, 180)),
                  child: _Name(key: ValueKey(draft.theme.id), draft: draft),
                ),
              ),
            ),
            NumberButton(
              icon: IconPaths.undo,
              semanticLabel: 'Annulla la modifica',
              onTap: draft.past.isEmpty ? null : editor.undo,
            ),
            NumberButton(
              icon: IconPaths.redo,
              semanticLabel: 'Rifai la modifica',
              onTap: draft.next.isEmpty ? null : editor.redo,
            ),
            if (roomy)
              SegmentedSelector(
                compact: true,
                options: {for (final s in ThemeSample.values) s: s.label},
                value: sample,
                onChanged: ref.read(themeSampleProvider.notifier).choose,
              ),
            _Uses(draft: draft),
            _More(draft: draft),
            if (!shape.isDesk)
              AppButton(
                label: 'Salva',
                primary: true,
                height: 44,
                onTap: draft.saved
                    ? null
                    : () {
                        editor
                          ..save()
                          ..close();
                      },
              ),
          ],
        );
      },
    );
    return ColoredBox(
      color: shape(context.colors.panel, context.colors.card),
      // Serve al campo del nome.
      child: Panel(
        radius: 0,
        padding: EdgeInsets.symmetric(
          horizontal: shape(14, 6),
          vertical: shape(10, 4),
        ),
        child: row,
      ),
    );
  }
}

class _Name extends ConsumerStatefulWidget {
  const _Name({super.key, required this.draft});

  final ThemeDraft draft;

  @override
  ConsumerState<_Name> createState() => _NameState();
}

class _NameState extends ConsumerState<_Name> {
  late final _text = TextEditingController(text: widget.draft.theme.name);
  final _focus = FocusNode(debugLabel: 'Nome del tema');

  @override
  void initState() {
    super.initState();
    // Conta come una modifica sola, non una per lettera.
    _focus.addListener(() {
      if (!_focus.hasFocus && mounted) {
        ref.read(themeEditorProvider.notifier).drop();
      }
    });
  }

  @override
  void didUpdateWidget(_Name old) {
    super.didUpdateWidget(old);
    final name = widget.draft.theme.name;
    if (!_focus.hasFocus && _text.text.trim() != name) _text.text = name;
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppField(
    label: 'Nome del tema',
    showLabel: false,
    controller: _text,
    focusNode: _focus,
    onChanged: (text) {
      final theme = ref.read(themeEditorProvider)?.theme;
      if (theme == null) return;
      ref
          .read(themeEditorProvider.notifier)
          .drag(theme.copyWith(name: text.trim()));
    },
    onSubmitted: (_) => _focus.unfocus(),
  );
}

/// Per chi vale il tema: tutti i canti, la Bibbia, una categoria.
class _Uses extends ConsumerWidget {
  const _Uses({required this.draft});

  final ThemeDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final theme = draft.theme;
    final settings = ref.watch(settingsProvider);
    final categories =
        ref.watch(categoriesProvider).value ?? const <CategoryItem>[];
    final look = ref.read(lookProvider);
    final uses = <(String, int?, bool, ValueChanged<bool>)>[
      (
        'Tutti i canti',
        null,
        settings.songTheme == theme.id,
        (on) => look.useForSongs(theme, on: on),
      ),
      (
        'La Bibbia',
        null,
        settings.bibleTheme == theme.id,
        (on) => look.useForBible(theme, on: on),
      ),
      for (final category in categories)
        (
          category.name,
          category.color,
          category.theme == theme.id,
          (on) =>
              unawaited(look.useForCategory(category.id, on ? theme.id : null)),
        ),
    ];
    final used = [
      for (final (name, _, on, _) in uses)
        if (on) name,
    ];
    final muted = TextStyles.small.copyWith(color: context.colors.muted);
    return Popover(
      width: context.shape(310, 240),
      alignEnd: true,
      anchor: (context, open) => ConstrainedBox(
        constraints: BoxConstraints(maxWidth: context.shape(210, 150)),
        child: AppButton(
          label: switch (used) {
            [] => 'Usa per…',
            [final one] => 'Per: $one',
            [final one, ...] => 'Per: $one e altri ${used.length - 1}',
          },
          compact: true,
          height: 44,
          onTap: open,
        ),
      ),
      content: (context, close) => Consumer(
        builder: (context, ref, _) => Padding(
          padding: EdgeInsets.all(context.shape(16, 10)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: context.shape(8, 4),
            children: [
              Text('Usa questo tema per', style: TextStyles.strong),
              Wrap(
                spacing: context.shape(8, 6),
                runSpacing: context.shape(8, 6),
                children: [
                  for (final (name, color, on, change) in uses)
                    CategoryChip(
                      label: name,
                      color: color,
                      selected: on,
                      onTap: () {
                        // Prima deve esistere, con le ultime modifiche.
                        if (!on && !draft.saved) {
                          ref.read(themeEditorProvider.notifier).save();
                        }
                        change(!on);
                      },
                    ),
                ],
              ),
              Text('Per un canto solo, sceglilo dal canto.', style: muted),
            ],
          ),
        ),
      ),
    );
  }
}

class _More extends ConsumerWidget {
  const _More({required this.draft});

  final ThemeDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final themes = ref.watch(settingsProvider.select((s) => s.slideThemes));
    final known = themes.any((t) => t.id == draft.theme.id);
    final editor = ref.read(themeEditorProvider.notifier);
    return ActionMenu(
      width: context.shape(300, 220),
      anchor: (context, open) => NumberButton(
        icon: IconPaths.more,
        semanticLabel: 'Altre azioni sul tema',
        onTap: open,
      ),
      actions: [
        if (themes.length < LookActions.mostThemes)
          MenuAction(
            label: 'Duplica il tema',
            detail: draft.saved ? null : 'Quello di adesso si salva',
            onSelected: () {
              if (!draft.saved) editor.save();
              editor.create(draft.theme);
            },
          ),
        if (known && themes.length > 1)
          MenuAction(
            label: 'Elimina il tema…',
            confirmation: const Confirmation(
              title: 'Eliminare questo tema?',
              detail: 'Chi lo usa torna al tema solito.',
              action: 'Elimina',
            ),
            onSelected: () async {
              final next = themes.firstWhere((t) => t.id != draft.theme.id);
              final desk =
                  ref.read(settingsProvider).appearance.look == AppLook.desk;
              await ref.read(lookProvider).remove(draft.theme);
              // Da scrivania un tema aperto c'è sempre.
              desk ? editor.open(next) : editor.close();
            },
          ),
      ],
    );
  }
}

/// Dove sta l'elemento scelto, e cosa farne.
class _Toolbar extends ConsumerWidget {
  const _Toolbar({required this.element});

  final SlideElement? element;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.read(themeEditorProvider.notifier);
    final e = element;
    final free = e != null && !e.locked;
    final extra = e != null && e.kind != ElementKind.words;
    void place({double? x, double? y}) =>
        editor.changeElement(e!.copyWith(x: x, y: y));
    final actions = <(String, String, bool, VoidCallback)>[
      ('A sinistra', IconPaths.toLeft, free, () => place(x: 6)),
      ('Al centro', IconPaths.toCenter, free, () => place(x: 50 - e!.w / 2)),
      ('A destra', IconPaths.toRight, free, () => place(x: 94 - e!.w)),
      ('In alto', IconPaths.toTop, free, () => place(y: 8)),
      ('In mezzo', IconPaths.toMiddle, free, () => place(y: 50 - e!.h / 2)),
      ('In basso', IconPaths.toBottom, free, () => place(y: 92 - e!.h)),
      ('Più vicino', IconPaths.nearer, e != null, () => editor.reorder(1)),
      ('Più lontano', IconPaths.farther, e != null, () => editor.reorder(-1)),
      (
        e?.locked ?? false ? 'Sblocca' : 'Blocca',
        IconPaths.lock,
        e != null,
        () => editor.changeElement(e!.copyWith(locked: !e.locked)),
      ),
      ('Duplica', IconPaths.duplicate, extra, editor.duplicate),
      ('Togli', IconPaths.delete, extra, editor.remove),
    ];
    return Padding(
      padding: EdgeInsets.fromLTRB(8, context.shape(12, 4), 8, 4),
      child: Wrap(
        alignment: WrapAlignment.center,
        spacing: context.shape(6, 2),
        runSpacing: 4,
        children: [
          for (final (label, icon, enabled, onTap) in actions)
            Opacity(
              opacity: enabled ? 1 : 0.35,
              child: NumberButton(
                icon: icon,
                semanticLabel: label,
                selected: icon == IconPaths.lock && (e?.locked ?? false),
                onTap: enabled ? onTap : null,
              ),
            ),
        ],
      ),
    );
  }
}

/// L'editor a tutta finestra, nell'aspetto Classico. Va fuori da chi ascolta i
/// tasti della regia.
class ThemeEditorLayer extends ConsumerWidget {
  const ThemeEditorLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(themeEditorProvider);
    if (draft == null || context.shape.isDesk) return const SizedBox();
    return Semantics(
      scopesRoute: true,
      explicitChildNodes: true,
      namesRoute: true,
      label: 'Editor dei temi',
      child: BlockSemantics(
        child: FocusScope(
          child: RiseIn(child: ThemeEditorView(draft: draft)),
        ),
      ),
    );
  }
}
