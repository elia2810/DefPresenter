import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../settings/page_body.dart';
import '../state/look.dart';
import '../state/mode.dart';
import '../state/navigation.dart';
import '../state/settings.dart';
import '../state/theme_editor.dart';
import 'theme_gallery.dart';

/// I temi in Semplice: scuro o chiaro, i colori, il carattere e la grandezza.
///
/// Un tema già pronto non si tocca: la prima modifica ne fa una copia, una per i
/// canti e una per la Bibbia.
class SimpleThemesPage extends ConsumerStatefulWidget {
  const SimpleThemesPage({super.key});

  @override
  ConsumerState<SimpleThemesPage> createState() => _SimpleThemesPageState();
}

/// I colori tra cui scegliere, che insieme si leggono sempre.
const _dark = (
  grounds: {
    'Nero': Color(0xFF000000),
    'Grafite': Color(0xFF252528),
    'Blu notte': Color(0xFF1B2350),
    'Prugna': Color(0xFF47203A),
  },
  inks: {
    'Bianco': Color(0xFFFFFFFF),
    'Giallo': Color(0xFFFFE08A),
    'Pesca': Color(0xFFFFC9AD),
    'Lilla': Color(0xFFD6C6FF),
  },
);
const _light = (
  grounds: {
    'Bianco': Color(0xFFFFFFFF),
    'Carta': Color(0xFFF6F1E7),
    'Grigio chiaro': Color(0xFFE6E6EA),
    'Pesca chiaro': Color(0xFFFFE9DD),
  },
  inks: {
    'Nero': Color(0xFF0B0B10),
    'Blu': Color(0xFF1B2F7A),
    'Rosso scuro': Color(0xFF7A1F2B),
    'Ruggine': Color(0xFF8A3A16),
  },
);

class _SimpleThemesPageState extends ConsumerState<SimpleThemesPage> {
  bool _bible = false;

  String get _ownId => _bible ? 'semplice-bibbia' : 'semplice-canti';

  SlideTheme _theme(AppSettings s) =>
      themeOf(s, _bible ? s.bibleTheme : s.songTheme, bible: _bible);

  void _use(String id) => ref
      .read(settingsProvider.notifier)
      .change(
        (s) => _bible ? s.copyWith(bibleTheme: id) : s.copyWith(songTheme: id),
      );

  void _change(SlideTheme Function(SlideTheme theme) edit) {
    final theme = _theme(ref.read(settingsProvider));
    ref
        .read(lookProvider)
        .save(
          edit(theme).copyWith(
            id: _ownId,
            name: _bible ? 'Il tuo, per la Bibbia' : 'Il tuo, per i canti',
          ),
        );
    _use(_ownId);
  }

  /// Tutte le scritte: il titolo su uno sfondo diverso non si leggerebbe più.
  static SlideTheme _inked(SlideTheme theme, Color ink) => theme.copyWith(
    elements: [
      for (final e in theme.elements)
        e.kind.isText || e.kind == ElementKind.dots ? e.copyWith(ink: ink) : e,
    ],
  );

  static SlideTheme _painted(SlideTheme theme, Color color) =>
      theme.copyWith(background: SlideBackground.color, color: color);

  /// Vero se il fondo è chiaro. Disegni e foto sono sempre scuriti.
  static bool _isLight(SlideTheme theme) =>
      theme.background == SlideBackground.color &&
      theme.color.computeLuminance() > 0.4;

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider);
    final theme = _theme(settings);
    final light = _isLight(theme);
    final colors = light ? _light : _dark;
    final words = theme.words;
    return PageBody(
      title: 'Temi',
      children: [
        LayoutBuilder(
          builder: (context, constraints) {
            final preview = _preview(theme);
            final choices = _choices(theme, words, light, colors);
            return constraints.maxWidth < 640
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 20,
                    children: [preview, choices],
                  )
                : Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 24,
                    children: [
                      Expanded(child: preview),
                      Expanded(child: choices),
                    ],
                  );
          },
        ),
        SettingGroup(
          'Oppure un tema già pronto',
          children: [
            CardGrid(
              minWidth: 150,
              children: [
                for (final other in settings.slideThemes)
                  if (!other.id.startsWith('semplice-') || other.id == _ownId)
                    ThemeCard(
                      theme: other,
                      subtitle: '',
                      selected: other.id == theme.id,
                      onTap: () => _use(other.id),
                    ),
              ],
            ),
          ],
        ),
      ],
    );
  }

  Widget _preview(SlideTheme theme) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      ThemePreview.of(
        theme,
        content: _bible ? SlideContent.verseSample : SlideContent.sample,
      ),
      SegmentedSelector(
        expand: true,
        options: const {false: 'Per i canti', true: 'Per la Bibbia'},
        value: _bible,
        onChanged: (bible) => setState(() => _bible = bible),
      ),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 10,
        runSpacing: 6,
        children: [
          Text(
            'Per spostare le parole o aggiungere un logo',
            style: TextStyles.small.copyWith(color: context.colors.muted),
          ),
          NumberButton(
            label: 'Apri in Completa',
            onTap: () => ref
                .read(modeQuestionProvider.notifier)
                .ask(
                  AppMode.full,
                  then: () {
                    ref.read(themeEditorProvider.notifier).open(theme);
                    ref.read(sectionProvider.notifier).goTo(Section.themes);
                  },
                ),
          ),
        ],
      ),
    ],
  );

  Widget _choices(
    SlideTheme theme,
    SlideElement words,
    bool light,
    ({Map<String, Color> grounds, Map<String, Color> inks}) colors,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      Row(
        spacing: 12,
        children: [
          for (final choice in [false, true])
            Expanded(
              child: _Ground(
                light: choice,
                selected:
                    theme.background == SlideBackground.color &&
                    light == choice,
                onTap: () => _change((t) {
                  final colors = choice ? _light : _dark;
                  return _inked(
                    _painted(t, colors.grounds.values.first),
                    colors.inks.values.first,
                  );
                }),
              ),
            ),
        ],
      ),
      Setting(
        'Sfondo',
        Swatches([
          for (final MapEntry(key: name, value: color)
              in colors.grounds.entries)
            SwatchButton(
              color: color,
              semanticLabel: 'Sfondo $name',
              selected:
                  theme.background == SlideBackground.color &&
                  theme.color == color,
              onTap: () => _change((t) => _painted(t, color)),
            ),
        ]),
      ),
      Setting(
        'Parole',
        Swatches([
          for (final MapEntry(key: name, value: color) in colors.inks.entries)
            SwatchButton(
              color: color,
              semanticLabel: 'Parole $name',
              selected: words.ink == color,
              onTap: () => _change((t) => _inked(t, color)),
            ),
        ]),
      ),
      SegmentedSelector(
        expand: true,
        options: {for (final font in SlideFont.values) font: font.label},
        value: words.font,
        onChanged: (font) => _change(
          (t) => t.copyWith(
            elements: [
              for (final e in t.elements)
                e.kind.isText ? e.copyWith(font: font) : e,
            ],
          ),
        ),
      ),
      Row(
        children: [
          ExcludeSemantics(child: Text('Grandezza', style: TextStyles.medium)),
          Expanded(
            child: AppSlider(
              // Dal più piccolo che si legge al massimo.
              value: (words.size * 10).round().clamp(36, 100),
              min: 36,
              max: 100,
              step: 4,
              semanticLabel: 'Grandezza',
              onChanged: (v) =>
                  _change((t) => t.withElement(t.words.copyWith(size: v / 10))),
            ),
          ),
        ],
      ),
    ],
  );
}

/// Un pulsante grande che è già com'è lo sfondo.
class _Ground extends StatelessWidget {
  const _Ground({
    required this.light,
    required this.selected,
    required this.onTap,
  });

  final bool light;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    radius: context.shape.card,
    selected: selected,
    builder: (context, state) => Surface(
      color: Color(light ? 0xFFFFFFFF : 0xFF000000),
      radius: context.shape.card,
      ring: selected ? context.colors.accent : context.colors.line,
      ringWidth: selected ? 3 : 1,
      constraints: const BoxConstraints(minHeight: 80),
      alignment: Alignment.center,
      child: Text(
        light ? 'Chiaro' : 'Scuro',
        style: TextStyles.heading.copyWith(
          color: Color(light ? 0xFF0B0B10 : 0xFFFFFFFF),
        ),
      ),
    ),
  );
}
