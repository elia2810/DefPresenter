import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../layout.dart';
import '../widgets/pane.dart';
import '../state/editor.dart';
import '../state/look.dart';
import '../text.dart';
import 'song_blocks.dart';

/// La scrittura di un canto, una parte alla volta o tutto insieme, e le slide che
/// ne vengono fuori. In una finestra piccola ci sono solo le parole.
class SongEditorPanels extends ConsumerStatefulWidget {
  const SongEditorPanels({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  ConsumerState<SongEditorPanels> createState() => _SongEditorPanelsState();
}

/// Una parte del canto con il suo campo.
class _Entry {
  _Entry(this.block)
    : text = TextEditingController(text: block.text),
      before = block.text;

  /// Che cos'è. Il testo vero sta in [text].
  SongBlock block;
  final TextEditingController text;
  final focus = FocusNode(debugLabel: 'Parte del canto');

  /// Com'era prima dell'ultimo cambio.
  String before;

  SongBlock get current => block.withText(text.text);

  void dispose() {
    text.dispose();
    focus.dispose();
  }
}

class _SongEditorPanelsState extends ConsumerState<SongEditorPanels> {
  final _title = TextEditingController();
  final _author = TextEditingController();
  final _titleFocus = FocusNode(debugLabel: 'Titolo');

  List<_Entry> _entries = [];

  /// Tutto il canto in un campo solo. Le parti di prima restano in [_entries],
  /// per ritrovare i loro nomi.
  final _whole = TextEditingController();
  bool _asWhole = false;

  List<SlideData> _slides = const [];
  bool _saving = false;

  /// Resta visibile mentre i pannelli si chiudono.
  SongDraft? _draft;

  /// Il testo del canto appena aperto: se torna questo non c'è niente da
  /// salvare.
  String _opened = '';

  Engine get _engine => ref.read(engineProvider);

  @override
  void initState() {
    super.initState();
    for (final field in [_title, _author, _whole]) {
      field.addListener(_refresh);
    }
    ref.listenManual(editorProvider, (before, draft) {
      if (draft == null) return;
      setState(() => _draft = draft);
      if (draft.session == before?.session) return;
      _open(draft);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _titleFocus.requestFocus();
      });
    });
  }

  @override
  void dispose() {
    _title.dispose();
    _author.dispose();
    _whole.dispose();
    _titleFocus.dispose();
    for (final entry in _entries) {
      entry.dispose();
    }
    super.dispose();
  }

  void _open(SongDraft draft) {
    _asWhole = false;
    _title.text = draft.title;
    _author.text = draft.author;
    _setBlocks([
      for (final (i, slide) in _engine.splitText(draft.text).indexed)
        SongBlock.of(slide, i),
    ]);
    _opened = _text;
  }

  /// Le parti come sono adesso.
  List<SongBlock> get _blocks => _asWhole
      ? blocksFrom(_engine.splitText(_whole.text), _written)
      : _written;

  List<SongBlock> get _written => [for (final entry in _entries) entry.current];

  /// Il testo da salvare.
  String get _text => textOf(_blocks);

  bool get _changed =>
      _title.text != _draft?.title ||
      _author.text != _draft?.author ||
      _text != _opened;

  void _refresh() => setState(() => _slides = _engine.splitText(_text));

  void _setBlocks(List<SongBlock> blocks) {
    _replace(0, _entries.length, [
      for (final block in blocks) _Entry(block),
      if (blocks.isEmpty) _Entry(_newVerse),
    ]);
  }

  static const _newVerse = SongBlock(text: '', kind: VerseKind.verse);

  /// Mette [entries] al posto di quelle tra [from] e [to].
  void _replace(int from, int to, List<_Entry> entries) {
    final gone = [
      for (final entry in _entries.sublist(from, to))
        if (!entries.contains(entry)) entry,
    ];
    _entries = [..._entries]..replaceRange(from, to, entries);
    _refresh();
    // I campi tolti si vedono ancora fino al prossimo disegno.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      for (final entry in gone) {
        entry.dispose();
      }
    });
  }

  void _write(_Entry entry, String text, {int? cursor}) {
    entry.text.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: cursor ?? text.length),
    );
    entry.before = text;
  }

  void _focus(_Entry entry) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _entries.contains(entry)) entry.focus.requestFocus();
      });

  /// Una riga vuota divide la parte in due, e un nome tra parentesi quadre
  /// diventa la sua etichetta: chi è abituato a scriverlo può farlo ancora.
  void _typed(_Entry entry, String text) {
    final pasted = entry.before.trim().isEmpty;
    entry.before = text;
    // Ciò che si incolla da altri programmi può andare a capo con \r\n.
    final blank = RegExp(r'\n[ \t\r]*\n');
    final named = text.trimLeft().startsWith('[');
    if (!blank.hasMatch(text) && !named) return _refresh();

    final slides = _engine.splitText(text);
    if (slides.isEmpty) return _refresh();
    final parts = blocksFrom(slides, const []);
    final first = SongBlock.of(slides.first, 0);
    final hasName = first.kind != null || first.name.isNotEmpty;
    // Chi divide una parte già scritta non le cambia nome.
    if (hasName || (pasted && parts.length > 2)) entry.block = parts.first;
    final more = [
      for (final part in parts.skip(1)) _Entry(part),
      // Due volte Invio in fondo: si comincia la prossima.
      if (RegExp(r'\n[ \t\r]*\n\s*$').hasMatch(text)) _Entry(_newVerse),
    ];
    if (more.isEmpty) {
      if (hasName) _write(entry, slides.first.text);
      return _refresh();
    }
    _write(entry, slides.first.text);
    if (!pasted) {
      more.last.text.selection = const TextSelection.collapsed(offset: 0);
    }
    final at = _entries.indexOf(entry);
    _replace(at, at + 1, [entry, ...more]);
    _focus(more.last);
  }

  /// All'inizio di una parte, Cancella la riunisce a quella prima.
  KeyEventResult _onKey(_Entry entry, KeyEvent event) {
    final at = _entries.indexOf(entry);
    final cursor = entry.text.selection;
    if (event is KeyUpEvent ||
        event.logicalKey != LogicalKeyboardKey.backspace ||
        at < 1 ||
        !cursor.isCollapsed ||
        cursor.baseOffset != 0) {
      return KeyEventResult.ignored;
    }
    final previous = _entries[at - 1];
    final before = previous.text.text.trimRight();
    final after = entry.text.text;
    final joint = before.isEmpty || after.isEmpty ? '' : '\n';
    _write(
      previous,
      '$before$joint$after',
      cursor: before.length + joint.length,
    );
    _replace(at, at + 1, const []);
    _focus(previous);
    return KeyEventResult.handled;
  }

  void _name(_Entry entry, VerseKind? kind, [String name = '']) {
    // Le parti uguali sono la stessa, ripetuta: cambiano nome insieme.
    final text = entry.text.text.trim();
    for (final other in _entries) {
      if (other == entry ||
          (text.isNotEmpty && other.text.text.trim() == text)) {
        other.block = other.block.named(kind, name);
      }
    }
    _refresh();
  }

  void _move(int from, int to) {
    _entries = [..._entries];
    final entry = _entries.removeAt(from);
    _entries.insert(to, entry);
    _refresh();
  }

  void _add(SongBlock block) {
    final entry = _Entry(block);
    _replace(_entries.length, _entries.length, [entry]);
    _focus(entry);
  }

  void _show({required bool whole}) {
    if (whole == _asWhole) return;
    final blocks = _blocks;
    _asWhole = whole;
    if (whole) {
      _whole.text = wordsOf(blocks);
      _refresh();
    } else {
      _setBlocks(blocks);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    await ref
        .read(editorProvider.notifier)
        .save(title: _title.text, author: _author.text, text: _text);
    if (mounted) setState(() => _saving = false);
  }

  @override
  Widget build(BuildContext context) {
    final editing = ref.watch(editorProvider) != null;
    final layout = widget.layout;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        MovingPanel(
          rect: layout.editor,
          visible: editing,
          hiddenScale: 0.86,
          child: Pane(child: _draft == null ? const SizedBox() : _form()),
        ),
        MovingPanel(
          // Senza posto resta nascosta, sopra a chi scrive.
          rect: layout.preview ?? layout.editor,
          visible: editing && layout.preview != null,
          hiddenScale: 0.86,
          child: Panel(child: _Preview(_slides)),
        ),
      ],
    );
  }

  Widget _form() {
    final desk = context.shape.isDense;
    final edge = context.shape(0.0, 16.0, 12.0);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (desk) _header(),
        Padding(
          padding: EdgeInsets.fromLTRB(
            edge,
            context.shape(0, 4, 12),
            edge,
            context.shape(16, 10),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: context.shape(16, 10),
            children: [if (!desk) _header(), _names(), _modes()],
          ),
        ),
        Expanded(
          child: _asWhole
              ? Padding(
                  padding: EdgeInsets.fromLTRB(edge, 0, edge, edge),
                  child: AppField(
                    label: 'Testo',
                    showLabel: false,
                    hint: 'Scrivi o incolla qui tutto il canto',
                    controller: _whole,
                    expands: true,
                  ),
                )
              : _parts(edge),
        ),
      ],
    );
  }

  /// Il titolo, con i pulsanti per salvare o lasciar perdere.
  Widget _header() {
    final title = _draft?.id == null ? 'Nuovo canto' : 'Modifica canto';
    final buttons = [
      _cancelButton(),
      AppButton(
        label: 'Salva',
        primary: true,
        onTap: _saving || _title.text.trim().isEmpty ? null : _save,
      ),
    ];
    if (context.shape.isDense) return DeskBar(title: title, actions: buttons);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      spacing: 8,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Eyebrow('Scrittura'),
              Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyles.drill,
                ),
              ),
            ],
          ),
        ),
        ...buttons,
      ],
    );
  }

  Widget _names() => LayoutBuilder(
    builder: (context, constraints) {
      final title = AppField(
        label: 'Titolo',
        controller: _title,
        focusNode: _titleFocus,
      );
      final author = AppField(
        label: 'Autore',
        hint: 'Facoltativo',
        controller: _author,
      );
      return constraints.maxWidth < 392
          ? Column(spacing: 12, children: [title, author])
          : Row(
              spacing: 12,
              children: [
                Expanded(flex: 3, child: title),
                Expanded(flex: 2, child: author),
              ],
            );
    },
  );

  Widget _modes() => Row(
    spacing: 14,
    children: [
      SegmentedSelector(
        options: const {false: 'Strofe', true: 'Testo intero'},
        value: _asWhole,
        onChanged: (whole) => _show(whole: whole),
      ),
      Expanded(
        child: Text(
          _asWhole
              ? 'Una riga vuota crea una strofa. Ciò che si ripete uguale '
                    'diventa il ritornello.'
              : 'L’etichetta colorata dice che cos’è. Invio due volte divide.',
          maxLines: 2,
          overflow: TextOverflow.ellipsis,
          style: TextStyles.small.copyWith(color: context.colors.muted),
        ),
      ),
    ],
  );

  Widget _parts(double edge) {
    final labels = labelsOf(_written);
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(edge, 0, edge, edge),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.shape(14, 10),
        children: [
          for (final (i, entry) in _entries.indexed)
            _Part(
              key: ObjectKey(entry),
              label: labels[i],
              entry: entry,
              onKey: (event) => _onKey(entry, event),
              onTyped: (text) => _typed(entry, text),
              onKind: (kind) => _name(entry, kind),
              onName: (name) => _name(entry, null, name),
              onUp: i == 0 ? null : () => _move(i, i - 1),
              onDown: i == _entries.length - 1 ? null : () => _move(i, i + 1),
              onRepeat: () => _add(entry.current),
              onDelete: _entries.length == 1
                  ? null
                  : () => _replace(i, i + 1, const []),
            ),
          _adders(),
        ],
      ),
    );
  }

  /// Un'altra parte in fondo. Il ritornello, se c'è già, si ripete uguale.
  Widget _adders() {
    final chorus = _written
        .where((b) => b.kind == VerseKind.chorus && !b.isEmpty)
        .firstOrNull;
    SongBlock empty(VerseKind kind) => SongBlock(text: '', kind: kind);
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Text(
          'Aggiungi',
          style: TextStyles.small.copyWith(color: context.colors.muted),
        ),
        for (final (label, block) in [
          (VerseKind.verse.label, _newVerse),
          (
            chorus == null ? VerseKind.chorus.label : 'Ripeti il ritornello',
            chorus ?? empty(VerseKind.chorus),
          ),
          (VerseKind.bridge.label, empty(VerseKind.bridge)),
          (VerseKind.ending.label, empty(VerseKind.ending)),
        ])
          VerseButton(
            label: label,
            kind: block.kind,
            semanticLabel: 'Aggiungi: $label',
            onTap: () => _add(block),
          ),
      ],
    );
  }

  /// Chiede conferma solo se si perderebbe qualcosa.
  Widget _cancelButton() {
    final close = ref.read(editorProvider.notifier).close;
    if (!_changed) return AppButton(label: 'Annulla', onTap: close);
    return ConfirmButton(
      confirmation: const Confirmation(
        title: 'Buttare le modifiche?',
        action: 'Butta',
      ),
      onConfirmed: close,
      anchor: (context, open) => AppButton(label: 'Annulla', onTap: open),
    );
  }
}

/// Una parte: l'etichetta con i suoi comandi e, accanto, le parole.
class _Part extends StatelessWidget {
  const _Part({
    super.key,
    required this.label,
    required this.entry,
    required this.onKey,
    required this.onTyped,
    required this.onKind,
    required this.onName,
    required this.onUp,
    required this.onDown,
    required this.onRepeat,
    required this.onDelete,
  });

  final String label;
  final _Entry entry;
  final KeyEventResult Function(KeyEvent event) onKey;
  final ValueChanged<String> onTyped;
  final ValueChanged<VerseKind> onKind;
  final ValueChanged<String> onName;
  final VoidCallback? onUp;
  final VoidCallback? onDown;
  final VoidCallback onRepeat;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final tag = VerseTag(
        label: label,
        kind: entry.block.kind,
        name: entry.block.name,
        onKind: onKind,
        onName: onName,
      );
      final field = Focus(
        canRequestFocus: false,
        skipTraversal: true,
        onKeyEvent: (_, event) => onKey(event),
        child: AppField(
          label: 'Testo, $label',
          showLabel: false,
          hint: 'Scrivi o incolla qui',
          controller: entry.text,
          focusNode: entry.focus,
          onChanged: onTyped,
          grows: true,
        ),
      );
      final actions = Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final (icon, name, action) in [
            (IconPaths.up, 'Sposta su', onUp),
            (IconPaths.chevronDown, 'Sposta giù', onDown),
            (IconPaths.copy, 'Ripeti in fondo', onRepeat),
            (IconPaths.delete, 'Togli', onDelete),
          ])
            _Action(icon: icon, label: '$name: $label', onTap: action),
        ],
      );
      if (constraints.maxWidth < 460) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 6,
          children: [
            Row(
              spacing: 8,
              children: [
                Expanded(child: tag),
                actions,
              ],
            ),
            field,
          ],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: context.shape(14, 10),
        children: [
          SizedBox(
            width: context.shape(180, 150),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                tag,
                Align(alignment: Alignment.centerLeft, child: actions),
              ],
            ),
          ),
          Expanded(child: field),
        ],
      );
    },
  );
}

class _Action extends StatelessWidget {
  const _Action({required this.icon, required this.label, required this.onTap});

  final String icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: onTap == null ? 0.3 : 1,
    child: Pressable(
      onTap: onTap,
      radius: context.shape.small,
      semanticLabel: label,
      builder: (context, state) => SizedBox(
        width: context.shape(40, 30),
        height: context.shape(40, 28),
        child: Center(
          child: AppIcon(
            icon,
            size: 18,
            strokeWidth: 1.9,
            color: state.hovered ? context.colors.ink : context.colors.muted,
          ),
        ),
      ),
    ),
  );
}

class _Preview extends StatelessWidget {
  const _Preview(this.slides);

  final List<SlideData> slides;

  @override
  Widget build(BuildContext context) {
    final shape = context.shape;
    final count = slides.isEmpty
        ? 'Ancora nessuna slide'
        : '${formatCount(slides.length)} slide';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        DeskBar(title: count),
        Expanded(
          child: ListView.separated(
            padding: shape(
              const EdgeInsets.fromLTRB(20, 4, 20, 20),
              const EdgeInsets.all(12),
            ),
            itemCount: slides.length,
            separatorBuilder: (_, _) => SizedBox(height: shape(16, 10)),
            itemBuilder: (context, i) => _PreviewSlide(slides, i),
          ),
        ),
      ],
    );
  }
}

class _PreviewSlide extends ConsumerWidget {
  const _PreviewSlide(this.slides, this.index);

  final List<SlideData> slides;
  final int index;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(editorProvider);
    return _slide(
      context,
      songContent(
        slides,
        index,
        title: draft?.title ?? '',
        author: draft?.author ?? '',
      ),
      ref.watch(draftStyleProvider).of(slides[index].text),
    );
  }

  Widget _slide(
    BuildContext context,
    SlideContent slide,
    SlideTheme theme,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(context.shape.picture),
        child: AspectRatio(
          aspectRatio: 16 / 9,
          child: SlideView(slide, theme: theme),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Row(
          spacing: 8,
          children: [
            Expanded(
              child: Text(
                slide.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyles.label.copyWith(
                  color: context.colors.verseMark(VerseKind.of(slide.label)),
                ),
              ),
            ),
            if (SlideLayout.of(slide, theme).isSmall)
              Text(
                'Testo piccolo, meglio dividerla',
                style: TextStyles.small.copyWith(color: context.colors.live),
              ),
          ],
        ),
      ),
    ],
  );
}
