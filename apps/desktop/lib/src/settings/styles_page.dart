import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/look.dart';
import '../state/settings.dart';
import 'page_body.dart';

/// Un testo qualsiasi, solo per far vedere com'è uno stile.
const _sample = 'Così si vedono\nle parole di un canto\nsul proiettore';

/// Come sono le slide: si sceglie uno stile, lo si cambia e si dice dove usarlo.
class StylesPage extends ConsumerWidget {
  const StylesPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final edited = ref.watch(editedStyleProvider);
    final look = ref.read(lookProvider);
    final style =
        settings.slideStyles.where((s) => s.id == edited).firstOrNull ??
        settings.slideStyles.first;
    return PageBody(
      title: 'Stile delle slide',
      children: [
        CardGrid(
          minWidth: 148,
          children: [
            for (final s in settings.slideStyles)
              OptionCard(
                compact: true,
                title: s.name.isEmpty ? 'Senza nome' : s.name,
                subtitle: _use(settings, s),
                selected: s.id == style.id,
                preview: _Preview(SlideView(text: _sample, style: s)),
                onTap: () => ref.read(editedStyleProvider.notifier).open(s.id),
              ),
            if (settings.slideStyles.length < LookActions.mostStyles)
              OptionCard(
                compact: true,
                title: 'Nuovo stile',
                subtitle: 'Copia di quello scelto',
                selected: false,
                preview: _Preview(
                  ColoredBox(
                    color: context.colors.cardHover,
                    child: const Center(
                      child: AppIcon(IconPaths.add, strokeWidth: 1.8),
                    ),
                  ),
                ),
                onTap: () => look.duplicate(style),
              ),
          ],
        ),
        _Editor(key: ValueKey(style.id), style: style),
      ],
    );
  }

  static String _use(AppSettings settings, SlideStyle style) => [
    if (settings.songStyle == style.id) 'Canti',
    if (settings.bibleStyle == style.id) 'Bibbia',
  ].join(' e ');
}

class _Preview extends StatelessWidget {
  const _Preview(this.child);

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(Metrics.smallRadius),
    child: AspectRatio(aspectRatio: 16 / 9, child: child),
  );
}

class _Editor extends ConsumerStatefulWidget {
  const _Editor({super.key, required this.style});

  final SlideStyle style;

  @override
  ConsumerState<_Editor> createState() => _EditorState();
}

class _EditorState extends ConsumerState<_Editor> {
  late final _name = TextEditingController(text: widget.style.name);

  /// Com'è mentre si trascina un cursore, prima di salvare.
  SlideStyle? _dragged;

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  SlideStyle get _style => widget.style;

  void _change(SlideStyle style) {
    setState(() => _dragged = null);
    ref.read(lookProvider).edit(style);
  }

  void _drag(SlideStyle style) => setState(() => _dragged = style);

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final result = _result();
      final controls = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 2,
        children: _controls(),
      );
      if (constraints.maxWidth < 700) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 20,
          children: [result, controls],
        );
      }
      return Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 24,
        children: [
          Expanded(child: result),
          Expanded(child: controls),
        ],
      );
    },
  );

  /// Come viene, e dove si usa.
  Widget _result() {
    final settings = ref.watch(settingsProvider);
    final look = ref.read(lookProvider);
    final others = settings.slideStyles.where((s) => s.id != _style.id);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        Semantics(
          label: 'Anteprima',
          excludeSemantics: true,
          child: _Preview(
            SlideView(
              text: _sample,
              reference: 'Giovanni 3:16',
              style: _dragged ?? _style,
              still: false,
            ),
          ),
        ),
        AppField(
          label: 'Nome',
          controller: _name,
          onChanged: (name) => _change(_style.copyWith(name: name.trim())),
        ),
        for (final (title, used, use) in [
          (
            'Usalo per i canti',
            settings.songStyle == _style.id,
            look.useForSongs,
          ),
          (
            'Usalo per la Bibbia',
            settings.bibleStyle == _style.id,
            look.useForBible,
          ),
        ])
          Setting(
            title,
            AppSwitch(
              value: used,
              semanticLabel: title,
              // Uno stile ci vuole sempre: togliendo questo torna il primo.
              onChanged: (on) =>
                  use(on ? _style : others.firstOrNull ?? _style),
            ),
          ),
        if (others.isNotEmpty)
          Align(
            alignment: Alignment.centerLeft,
            child: ConfirmButton(
              anchor: (context, open) =>
                  NumberButton(label: 'Elimina questo stile', onTap: open),
              confirmation: const Confirmation(
                title: 'Eliminare questo stile?',
                detail: 'Le slide che lo usano passano al primo dell’elenco.',
                action: 'Elimina',
              ),
              onConfirmed: () => look.remove(_style),
            ),
          ),
      ],
    );
  }

  List<Widget> _controls() {
    final style = _style;
    final look = ref.read(lookProvider);
    final background = style.background;
    final video = background == SlideBackground.video;
    final file = video ? style.video : style.image;
    return [
      Setting(
        'Sfondo',
        SegmentedSelector(
          compact: true,
          options: const {
            SlideBackground.color: 'Colore',
            SlideBackground.drawing: 'Disegno',
            SlideBackground.image: 'Immagine',
            SlideBackground.video: 'Video',
          },
          value: background,
          onChanged: (v) => _change(style.copyWith(background: v)),
        ),
      ),
      switch (background) {
        SlideBackground.color => Setting(
          'Colore di fondo',
          _swatches(
            const {
              'Nero': Color(0xFF000000),
              'Petrolio': Color(0xFF0F3A4A),
              'Blu notte': Color(0xFF1B2350),
              'Prugna': Color(0xFF47203A),
              'Carta': Color(0xFFF6F1E7),
            },
            style.color,
            (c) => style.copyWith(color: c),
          ),
        ),
        SlideBackground.drawing => Setting(
          'Disegno',
          SegmentedSelector(
            compact: true,
            options: {
              for (final kind in WallpaperKind.values)
                if (kind != WallpaperKind.plain) kind: kind.label,
            },
            value: style.drawing,
            onChanged: (v) => _change(style.copyWith(drawing: v)),
          ),
        ),
        _ => Setting(
          file == null
              ? (video ? 'Nessun video' : 'Nessuna immagine')
              : (video ? 'Il tuo video' : 'La tua immagine'),
          NumberButton(
            label: file == null ? 'Scegli un file' : 'Cambia file',
            onTap: () => look.pickForStyle(style, video: video),
          ),
        ),
      },
      if (background == SlideBackground.drawing)
        Setting(
          'Tinta',
          TintSwatches(
            value: style.tint,
            onChanged: (v) => _change(style.copyWith(tint: v)),
          ),
        ),
      if (background != SlideBackground.color)
        Setting(
          'Scurisci lo sfondo',
          SizedBox(
            width: 210,
            child: AppSlider(
              value: style.dim,
              min: SlideStyle.leastDim,
              max: SlideStyle.mostDim,
              semanticLabel: 'Scurisci lo sfondo',
              onDrag: (v) => _drag(style.copyWith(dim: v)),
              onChanged: (v) => _change(style.copyWith(dim: v)),
            ),
          ),
        ),
      Setting(
        'Carattere',
        SegmentedSelector(
          compact: true,
          options: {for (final font in SlideFont.values) font: font.label},
          value: style.font,
          onChanged: (v) => _change(style.copyWith(font: v)),
        ),
      ),
      Setting(
        'Colore del testo',
        _swatches(
          const {
            'Bianco': Color(0xFFFFFFFF),
            'Giallo': Color(0xFFFFE08A),
            'Pesca': Color(0xFFFFC9AD),
            'Scuro': Color(0xFF1D2A30),
          },
          style.ink,
          (c) => style.copyWith(ink: c),
        ),
      ),
      Setting(
        'Grandezza massima',
        SizedBox(
          width: 210,
          child: AppSlider(
            value: style.size,
            min: SlideStyle.leastSize,
            max: SlideStyle.mostSize,
            semanticLabel: 'Grandezza massima',
            onDrag: (v) => _drag(style.copyWith(size: v)),
            onChanged: (v) => _change(style.copyWith(size: v)),
          ),
        ),
      ),
      Setting(
        'Allineamento',
        SegmentedSelector(
          compact: true,
          options: const {true: 'A sinistra', false: 'Al centro'},
          value: style.left,
          onChanged: (v) => _change(style.copyWith(left: v)),
        ),
      ),
      Setting(
        'Posizione',
        SegmentedSelector(
          compact: true,
          options: const {false: 'Al centro', true: 'In basso'},
          value: style.bottom,
          onChanged: (v) => _change(style.copyWith(bottom: v)),
        ),
      ),
      Setting(
        'Ombra dietro al testo',
        AppSwitch(
          value: style.shadow,
          semanticLabel: 'Ombra dietro al testo',
          onChanged: (v) => _change(style.copyWith(shadow: v)),
        ),
      ),
      Setting(
        'Tutto maiuscolo',
        AppSwitch(
          value: style.uppercase,
          semanticLabel: 'Tutto maiuscolo',
          onChanged: (v) => _change(style.copyWith(uppercase: v)),
        ),
      ),
    ];
  }

  Widget _swatches(
    Map<String, Color> colors,
    Color value,
    SlideStyle Function(Color color) change,
  ) => Swatches([
    for (final MapEntry(key: name, value: color) in colors.entries)
      SwatchButton(
        color: color,
        semanticLabel: name,
        selected: color == value,
        onTap: () => _change(change(color)),
      ),
  ]);
}
