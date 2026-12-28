import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../settings/page_body.dart';
import '../state/theme_editor.dart';

/// Il disegno che fa riconoscere un elemento.
String elementIcon(ElementKind kind) => switch (kind) {
  ElementKind.words => IconPaths.text,
  ElementKind.title => IconPaths.title,
  ElementKind.author => IconPaths.person,
  ElementKind.label => IconPaths.tag,
  ElementKind.dots => IconPaths.dots,
  ElementKind.free => IconPaths.letter,
  ElementKind.image => IconPaths.picture,
  ElementKind.shape => IconPaths.shapes,
  ElementKind.qr => IconPaths.qr,
  ElementKind.clock => IconPaths.clock,
  ElementKind.date => IconPaths.date,
  ElementKind.count => IconPaths.hourglass,
};

EdgeInsets _edge(BuildContext context) => EdgeInsets.all(context.shape(16, 10));

/// Gli elementi che si possono aggiungere.
class ElementsPanel extends ConsumerWidget {
  const ElementsPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.read(themeEditorProvider.notifier);
    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: context.shape(8, 0),
        vertical: context.shape(8, 4),
      ),
      children: [
        for (final (title, fromContent) in const [
          ('Dal canto o dalla Bibbia', true),
          ('Uguali su ogni slide', false),
        ]) ...[
          Padding(
            padding: EdgeInsets.fromLTRB(
              context.shape(14, 12),
              context.shape(12, 10),
              12,
              4,
            ),
            child: Text(title, style: TextStyles.label),
          ),
          for (final kind in ElementKind.values)
            // Le parole ci sono già.
            if (kind.fromContent == fromContent && kind != ElementKind.words)
              NavItem(
                leading: AppIcon(elementIcon(kind), strokeWidth: 1.8),
                label: kind.caption,
                selected: false,
                onTap: () => editor.add(kind),
              ),
        ],
      ],
    );
  }
}

/// Cosa c'è dietro agli elementi.
class BackgroundPanel extends ConsumerWidget {
  const BackgroundPanel({super.key, required this.theme});

  final SlideTheme theme;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.read(themeEditorProvider.notifier);
    SlideTheme only(SlideTheme theme) => theme.copyWith(
      elements: [theme.words.copyWith(size: SlideElement.leastSize)],
      dim: 0,
    );
    final drawings = [
      for (final kind in WallpaperKind.values)
        if (kind != WallpaperKind.plain) kind,
    ];

    /// Senza un file non c'è ancora nulla da far vedere.
    bool missing(SlideTheme theme) =>
        theme.background == SlideBackground.image && theme.image == null ||
        theme.background == SlideBackground.video && theme.video == null;
    final options = <(String, bool, SlideTheme, VoidCallback)>[
      (
        'Colore',
        theme.background == SlideBackground.color,
        theme.copyWith(background: SlideBackground.color),
        () => editor.change(theme.copyWith(background: SlideBackground.color)),
      ),
      for (final drawing in drawings)
        (
          drawing.label,
          theme.background == SlideBackground.drawing &&
              theme.drawing == drawing,
          theme.copyWith(background: SlideBackground.drawing, drawing: drawing),
          () => editor.change(
            theme.copyWith(
              background: SlideBackground.drawing,
              drawing: drawing,
            ),
          ),
        ),
      for (final (label, kind, file) in [
        ('Immagine', SlideBackground.image, theme.image),
        ('Video', SlideBackground.video, theme.video),
      ])
        (
          label,
          theme.background == kind,
          theme.copyWith(background: kind),
          () => file == null
              ? unawaited(
                  editor.pickBackground(video: kind == SlideBackground.video),
                )
              : editor.change(theme.copyWith(background: kind)),
        ),
    ];
    final file =
        theme.background == SlideBackground.image ||
        theme.background == SlideBackground.video;
    return ListView(
      padding: _edge(context),
      children: [
        CardGrid(
          minWidth: 88,
          children: [
            for (final (label, selected, preview, choose) in options)
              OptionCard(
                compact: true,
                title: label,
                selected: selected,
                preview: ClipRRect(
                  borderRadius: BorderRadius.circular(context.shape(10, 0)),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: missing(preview)
                        ? ColoredBox(
                            color: context.colors.cardHover,
                            child: const Center(
                              child: AppIcon(IconPaths.add, strokeWidth: 1.8),
                            ),
                          )
                        : BackdropView(only(preview).backdrop, still: true),
                  ),
                ),
                onTap: choose,
              ),
          ],
        ),
        const SizedBox(height: 14),
        if (theme.background == SlideBackground.color)
          _Colors(
            title: 'Colore',
            colors: const {
              'Nero': Color(0xFF000000),
              'Petrolio': Color(0xFF0F3A4A),
              'Blu notte': Color(0xFF1B2350),
              'Prugna': Color(0xFF47203A),
              'Carta': Color(0xFFF6F1E7),
              'Bianco': Color(0xFFFFFFFF),
            },
            value: theme.color,
            onChanged: (c) => editor.change(theme.copyWith(color: c)),
          ),
        if (theme.background == SlideBackground.drawing) ...[
          Text('Tinta', style: TextStyles.label),
          Align(
            alignment: Alignment.centerLeft,
            child: TintSwatches(
              value: theme.tint,
              onChanged: (tint) => editor.change(theme.copyWith(tint: tint)),
            ),
          ),
        ],
        if (file)
          Align(
            alignment: Alignment.centerLeft,
            child: NumberButton(
              label: 'Scegli un altro file',
              onTap: () => editor.pickBackground(
                video: theme.background == SlideBackground.video,
              ),
            ),
          ),
        if (theme.background != SlideBackground.color)
          _Amount(
            'Scurisci',
            value: theme.dim,
            min: 0,
            max: SlideTheme.mostDim,
            step: 5,
            onDrag: (v) => editor.drag(theme.copyWith(dim: v)),
          ),
      ],
    );
  }
}

/// Gli elementi dal più vicino al più lontano.
class LayersPanel extends ConsumerWidget {
  const LayersPanel({super.key, required this.draft});

  final ThemeDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final editor = ref.read(themeEditorProvider.notifier);
    return ListView(
      padding: EdgeInsets.symmetric(
        horizontal: context.shape(8, 0),
        vertical: context.shape(8, 0),
      ),
      children: [
        for (final element in draft.theme.elements.reversed)
          ListRow(
            leading: Opacity(
              opacity: element.hidden ? 0.45 : 1,
              child: AppIcon(elementIcon(element.kind), strokeWidth: 1.8),
            ),
            title: element.kind == ElementKind.free && element.text.isNotEmpty
                ? element.text
                : element.kind.caption,
            selected: element.id == draft.selected,
            action: element.kind == ElementKind.words
                ? null
                : RowAction(
                    icon: element.hidden ? IconPaths.hidden : IconPaths.shown,
                    semanticLabel:
                        '${element.hidden ? 'Mostra' : 'Nascondi'}: '
                        '${element.kind.caption}',
                    onTap: () => editor.changeElement(
                      element.copyWith(hidden: !element.hidden),
                    ),
                  ),
            onTap: () => editor.select(element.id),
          ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'Il primo dell’elenco copre gli altri.',
            style: TextStyles.small.copyWith(color: context.colors.muted),
          ),
        ),
      ],
    );
  }
}

/// Ciò che si può cambiare dell'elemento scelto.
class ElementPanel extends ConsumerWidget {
  const ElementPanel({super.key, required this.element});

  final SlideElement? element;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final muted = TextStyles.small.copyWith(color: context.colors.muted);
    final e = element;
    if (e == null) {
      return Padding(
        padding: _edge(context),
        child: Text(
          'Clicca un elemento sulla slide per cambiarlo, oppure aggiungine '
          'uno.',
          style: muted,
        ),
      );
    }
    final editor = ref.read(themeEditorProvider.notifier);
    final change = editor.changeElement;
    void drag(SlideElement element) {
      final theme = ref.read(themeEditorProvider)?.theme;
      if (theme != null) editor.drag(theme.withElement(element));
    }

    final desk = context.shape.isDesk;
    return ListView(
      // Cambiando elemento si riparte dall'alto.
      key: ValueKey(e.id),
      padding: _edge(context),
      children: [
        if (!desk)
          Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(e.kind.caption, style: TextStyles.heading),
          ),
        ..._own(context, ref, e, change),
        if (e.kind.isText) ...[
          _Line(
            'Carattere',
            SegmentedSelector(
              compact: true,
              options: {for (final font in SlideFont.values) font: font.label},
              value: e.font,
              onChanged: (font) => change(e.copyWith(font: font)),
            ),
          ),
          _Amount(
            'Grandezza',
            value: (e.size * 10).round(),
            min: (SlideElement.leastSize * 10).round(),
            max: (SlideElement.mostSize * 10).round(),
            step: 1,
            describe: (v) => '${v / 10}',
            onDrag: (v) => drag(e.copyWith(size: v / 10)),
          ),
          _Line(
            'Allinea',
            SegmentedSelector(
              compact: true,
              options: {for (final a in HorizontalAlign.values) a: a.label},
              value: e.align,
              onChanged: (align) => change(e.copyWith(align: align)),
            ),
          ),
          _Line(
            'In altezza',
            SegmentedSelector(
              compact: true,
              options: {for (final v in VerticalPlace.values) v: v.label},
              value: e.vertical,
              onChanged: (place) => change(e.copyWith(vertical: place)),
            ),
          ),
        ],
        if (e.kind != ElementKind.image && e.kind != ElementKind.qr)
          _Colors(
            title: 'Colore',
            colors: const {
              'Bianco': Color(0xFFFFFFFF),
              'Giallo': Color(0xFFFFE08A),
              'Pesca': Color(0xFFFFC9AD),
              'Cielo': Color(0xFFA9D4FF),
              'Menta': Color(0xFFA8E0C8),
              'Scuro': Color(0xFF1D2A30),
            },
            value: e.ink,
            onChanged: (ink) => change(e.copyWith(ink: ink)),
          ),
        if (e.kind.isText) ...[
          for (final (label, value, turn) in [
            ('Ombra', e.shadow, () => e.copyWith(shadow: !e.shadow)),
            ('Contorno', e.outline, () => e.copyWith(outline: !e.outline)),
            (
              'Tutto maiuscolo',
              e.uppercase,
              () => e.copyWith(uppercase: !e.uppercase),
            ),
          ])
            _Line(
              label,
              AppSwitch(
                value: value,
                semanticLabel: label,
                onChanged: (_) => change(turn()),
              ),
            ),
          _Amount(
            'Riquadro',
            value: e.box,
            min: 0,
            max: SlideElement.mostBox,
            step: 5,
            onDrag: (v) => drag(e.copyWith(box: v)),
          ),
        ],
        _Amount(
          'Opacità',
          value: e.opacity,
          min: SlideElement.leastOpacity,
          max: 100,
          step: 5,
          onDrag: (v) => drag(e.copyWith(opacity: v)),
        ),
        const SizedBox(height: 10),
        _Numbers(element: e, onChanged: change),
        Padding(
          padding: const EdgeInsets.only(top: 6),
          child: Text(
            'Posizione e misura in percento dello schermo.',
            style: muted,
          ),
        ),
        if (e.kind == ElementKind.words)
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: Text(
              'Le parole ci sono sempre: si spostano ma non si tolgono. Se non '
              'ci stanno si rimpiccioliscono da sole.',
              style: muted,
            ),
          ),
      ],
    );
  }

  /// Ciò che ha solo questo tipo di elemento.
  List<Widget> _own(
    BuildContext context,
    WidgetRef ref,
    SlideElement e,
    ValueChanged<SlideElement> change,
  ) {
    final editor = ref.read(themeEditorProvider.notifier);
    return switch (e.kind) {
      ElementKind.title => [
        _Line(
          'Solo con la Bibbia',
          AppSwitch(
            value: e.versesOnly,
            semanticLabel: 'Solo con la Bibbia',
            onChanged: (v) => change(e.copyWith(versesOnly: v)),
          ),
        ),
      ],
      ElementKind.free => [
        _TextLine(
          label: 'Testo',
          value: e.text,
          onDone: (text) {
            change(e.copyWith(text: text));
            return null;
          },
        ),
      ],
      ElementKind.qr => [
        _TextLine(
          label: 'Indirizzo o testo',
          hint: 'https://…',
          value: e.text,
          onDone: (text) =>
              editor.setQr(e, text) ? null : 'È troppo lungo per un QR',
        ),
      ],
      ElementKind.count => [
        _TextLine(
          label: 'Fino alle',
          hint: '10:30',
          value: e.text,
          onDone: (text) {
            if (SlideClock.parse(text) == null) {
              return 'Scrivi un’ora, come 10:30';
            }
            change(e.copyWith(text: text));
            return null;
          },
        ),
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Text(
            'Quando arriva a zero sparisce.',
            style: TextStyles.small.copyWith(color: context.colors.muted),
          ),
        ),
      ],
      ElementKind.image => [
        Align(
          alignment: Alignment.centerLeft,
          child: NumberButton(
            label: e.image == null
                ? 'Scegli un’immagine'
                : 'Scegli un’altra immagine',
            onTap: () => editor.pickImage(e),
          ),
        ),
      ],
      ElementKind.shape => [
        Wrap(
          spacing: context.shape(6, 4),
          runSpacing: context.shape(6, 4),
          children: [
            for (final shape in ElementShape.values)
              NumberButton(
                label: shape.label,
                selected: shape == e.shape,
                onTap: () => change(e.copyWith(shape: shape)),
              ),
          ],
        ),
      ],
      _ => const [],
    };
  }
}

/// Un nome e il suo comando su una riga, o su due se non c'è posto.
class _Line extends StatelessWidget {
  const _Line(this.label, this.control);

  final String label;
  final Widget control;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(vertical: context.shape(5, 4)),
    child: Wrap(
      alignment: WrapAlignment.spaceBetween,
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 8,
      runSpacing: 4,
      children: [
        // Il nome di un interruttore lo dice già lui.
        ExcludeSemantics(
          excluding: control is AppSwitch,
          child: Text(label, style: TextStyles.medium),
        ),
        control,
      ],
    ),
  );
}

class _Amount extends ConsumerWidget {
  const _Amount(
    this.label, {
    required this.value,
    required this.min,
    required this.max,
    required this.step,
    this.describe,
    required this.onDrag,
  });

  final String label;
  final int value;
  final int min;
  final int max;
  final int step;
  final String Function(int value)? describe;
  final ValueChanged<int> onDrag;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    children: [
      SizedBox(
        width: context.shape(100, 84),
        child: ExcludeSemantics(child: Text(label, style: TextStyles.medium)),
      ),
      Expanded(
        child: AppSlider(
          value: value,
          min: min,
          max: max,
          step: step,
          semanticLabel: label,
          describe: describe,
          onDrag: onDrag,
          // Una trascinata conta come una modifica sola.
          onChanged: (v) {
            onDrag(v);
            ref.read(themeEditorProvider.notifier).drop();
          },
        ),
      ),
    ],
  );
}

class _Colors extends StatelessWidget {
  const _Colors({
    required this.title,
    required this.colors,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final Map<String, Color> colors;
  final Color value;
  final ValueChanged<Color> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 5),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: TextStyles.medium),
        Wrap(
          children: [
            for (final MapEntry(key: name, value: color) in colors.entries)
              SwatchButton(
                color: color,
                semanticLabel: name,
                selected: color == value,
                onTap: () => onChanged(color),
              ),
          ],
        ),
      ],
    ),
  );
}

/// Un campo che cambia il tema con Invio o uscendo, non a ogni lettera.
class _TextLine extends StatefulWidget {
  const _TextLine({
    super.key,
    required this.label,
    this.hint,
    required this.value,
    required this.onDone,
    this.showLabel = true,
  });

  final String label;
  final String? hint;
  final String value;
  final bool showLabel;

  /// Restituisce cosa non va, oppure `null`.
  final String? Function(String text) onDone;

  @override
  State<_TextLine> createState() => _TextLineState();
}

class _TextLineState extends State<_TextLine> {
  late final _text = TextEditingController(text: widget.value);
  final _focus = FocusNode(debugLabel: 'Proprietà del tema');
  String? _problem;

  @override
  void initState() {
    super.initState();
    _focus.addListener(() {
      if (!_focus.hasFocus) _done();
    });
  }

  @override
  void didUpdateWidget(_TextLine old) {
    super.didUpdateWidget(old);
    if (old.value != widget.value && !_focus.hasFocus) {
      _text.text = widget.value;
      _problem = null;
    }
  }

  @override
  void dispose() {
    _text.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _done() {
    if (!mounted) return;
    if (_text.text == widget.value) return setState(() => _problem = null);
    final problem = widget.onDone(_text.text);
    setState(() => _problem = problem);
  }

  @override
  Widget build(BuildContext context) {
    final field = AppField(
      label: widget.label,
      hint: widget.hint,
      showLabel: widget.showLabel,
      controller: _text,
      focusNode: _focus,
      onSubmitted: (_) => _done(),
    );
    if (_problem == null) return field;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        field,
        Text(
          _problem!,
          style: TextStyles.small.copyWith(color: context.colors.highlight),
        ),
      ],
    );
  }
}

/// Posizione e misura scritte a mano.
class _Numbers extends StatelessWidget {
  const _Numbers({required this.element, required this.onChanged});

  final SlideElement element;
  final ValueChanged<SlideElement> onChanged;

  static String _show(double value) {
    final text = value.toStringAsFixed(1);
    return (text.endsWith('.0') ? text.substring(0, text.length - 2) : text)
        .replaceAll('.', ',');
  }

  @override
  Widget build(BuildContext context) {
    final e = element;
    Widget number(
      String letter,
      String label,
      double value,
      double least,
      SlideElement Function(double value) change,
    ) => Expanded(
      child: Row(
        spacing: 6,
        children: [
          ExcludeSemantics(
            child: SizedBox(
              width: 12,
              child: Text(
                letter,
                style: TextStyles.small.copyWith(color: context.colors.muted),
              ),
            ),
          ),
          Expanded(
            child: _TextLine(
              // Un campo nuovo per ogni elemento: non resta il numero di prima.
              key: ValueKey('${e.id} $letter'),
              label: label,
              showLabel: false,
              value: _show(value),
              onDone: (text) {
                final typed = double.tryParse(text.replaceAll(',', '.'));
                if (typed == null || !typed.isFinite) return 'Un numero';
                onChanged(change(typed.clamp(least, 200)));
                return null;
              },
            ),
          ),
        ],
      ),
    );
    return Column(
      spacing: 6,
      children: [
        Row(
          spacing: 10,
          children: [
            number('X', 'Da sinistra', e.x, -100, (v) => e.copyWith(x: v)),
            number('Y', 'Dall’alto', e.y, -100, (v) => e.copyWith(y: v)),
          ],
        ),
        Row(
          spacing: 10,
          children: [
            number(
              'L',
              'Larghezza',
              e.w,
              SlideElement.leastWidth,
              (v) => e.copyWith(w: v),
            ),
            number(
              'A',
              'Altezza',
              e.h,
              SlideElement.leastHeight,
              (v) => e.copyWith(h: v),
            ),
          ],
        ),
      ],
    );
  }
}
