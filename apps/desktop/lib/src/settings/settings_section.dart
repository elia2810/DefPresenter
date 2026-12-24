import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/navigation.dart';
import '../state/settings.dart';
import '../widgets/section_button.dart';
import 'previews.dart';

enum _Page {
  appearance('Aspetto', IconPaths.appearance),
  wallpaper('Sfondo', IconPaths.picture),
  reading('Canti e Bibbia', IconPaths.lines);

  const _Page(this.label, this.icon);

  final String label;
  final String icon;
}

class SettingsSection extends StatefulWidget {
  const SettingsSection({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  State<SettingsSection> createState() => _SettingsSectionState();
}

class _SettingsSectionState extends State<SettingsSection> {
  _Page _page = _Page.appearance;

  @override
  Widget build(BuildContext context) => Stack(
    clipBehavior: Clip.none,
    children: [
      MovingPanel(
        rect: widget.layout.settings,
        child: Panel(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final page = RiseIn(
                key: ValueKey(_page),
                child: switch (_page) {
                  _Page.appearance => const _Appearance(),
                  _Page.wallpaper => const _Wallpaper(),
                  _Page.reading => const _Reading(),
                },
              );
              if (constraints.maxWidth < 660) {
                return SingleChildScrollView(
                  key: ValueKey(_page),
                  padding: const EdgeInsets.fromLTRB(16, 24, 16, 28),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      _nav(),
                      Padding(
                        padding: const EdgeInsets.fromLTRB(12, 28, 12, 0),
                        child: page,
                      ),
                    ],
                  ),
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 240,
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                      child: _nav(),
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(_page),
                      padding: const EdgeInsets.fromLTRB(16, 30, 28, 28),
                      child: page,
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
      SectionButton(
        layout: widget.layout,
        left: true,
        target: Section.songs,
        icon: IconPaths.music,
        label: 'Torna ai canti',
      ),
    ],
  );

  Widget _nav() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 4,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
        child: Semantics(
          header: true,
          child: Text('Impostazioni', style: TextStyles.title),
        ),
      ),
      for (final page in _Page.values)
        NavItem(
          icon: page.icon,
          label: page.label,
          selected: page == _page,
          onTap: () => setState(() => _page = page),
        ),
    ],
  );
}

class _Appearance extends ConsumerWidget {
  const _Appearance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(settingsProvider.select((s) => s.appearance));
    void change(Appearance next) => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(appearance: next));
    return _PageBody(
      title: 'Aspetto',
      children: [
        _Setting(
          'Tema',
          SegmentedSelector(
            options: const {
              Brightness.dark: 'Scuro',
              Brightness.light: 'Chiaro',
            },
            value: appearance.brightness,
            onChanged: (v) => change(appearance.copyWith(brightness: v)),
          ),
        ),
        _Setting(
          'Animazioni',
          SegmentedSelector(
            options: {for (final s in MotionSpeed.values) s: s.label},
            value: appearance.speed,
            onChanged: (v) => change(appearance.copyWith(speed: v)),
          ),
        ),
        _Setting(
          'Colore in evidenza',
          _Swatches([
            for (final accent in Accent.values)
              SwatchButton(
                color: accent.of(appearance.brightness),
                semanticLabel: accent.label,
                selected: accent == appearance.accent,
                onTap: () => change(appearance.copyWith(accent: accent)),
              ),
          ]),
        ),
      ],
    );
  }
}

class _Wallpaper extends ConsumerWidget {
  const _Wallpaper();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final image = ref.watch(wallpaperImageProvider);
    final controller = ref.read(settingsProvider.notifier);
    final appearance = settings.appearance;
    return _PageBody(
      title: 'Sfondo',
      children: [
        _CardGrid(
          minWidth: 170,
          children: [
            for (final kind in WallpaperKind.values)
              OptionCard(
                compact: true,
                title: kind.label,
                selected: !settings.useImage && kind == settings.wallpaper,
                preview: _WallpaperPreview(child: Wallpaper(kind)),
                onTap: () => controller.change(
                  (s) => s.copyWith(wallpaper: kind, useImage: false),
                ),
              ),
            OptionCard(
              compact: true,
              title: 'La tua immagine',
              selected: settings.useImage,
              // Se è già scelta, un altro clic la cambia.
              onTap: () => image != null && !settings.useImage
                  ? controller.change((s) => s.copyWith(useImage: true))
                  : unawaited(controller.pickImage()),
              preview: _WallpaperPreview(
                child: image != null
                    ? Wallpaper.image(FileImage(image))
                    : ColoredBox(
                        color: context.colors.cardHover,
                        child: const Center(
                          child: AppIcon(IconPaths.add, strokeWidth: 1.8),
                        ),
                      ),
              ),
            ),
          ],
        ),
        _Setting(
          'Tinta',
          _Swatches([
            for (final tint in Tint.values)
              SwatchButton(
                color: tint.sample(appearance.brightness),
                semanticLabel: tint.label,
                selected: tint == appearance.tint,
                onTap: () => controller.change(
                  (s) =>
                      s.copyWith(appearance: appearance.copyWith(tint: tint)),
                ),
              ),
          ]),
        ),
        _Setting(
          'Pannelli',
          SegmentedSelector(
            options: const {false: 'Pieni', true: 'Trasparenti'},
            value: appearance.transparentPanels,
            onChanged: (v) => controller.change(
              (s) => s.copyWith(
                appearance: appearance.copyWith(transparentPanels: v),
              ),
            ),
          ),
        ),
        _Setting(
          'Lo sfondo segue lo scorrimento',
          SegmentedSelector(
            options: const {true: 'Sì', false: 'No'},
            value: settings.wallpaperMoves,
            onChanged: (v) =>
                controller.change((s) => s.copyWith(wallpaperMoves: v)),
          ),
        ),
      ],
    );
  }
}

class _Reading extends ConsumerWidget {
  const _Reading();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    return _PageBody(
      title: 'Canti e Bibbia',
      children: [
        _Choice('Strofe e versetti', [
          OptionCard(
            title: 'Verticale',
            subtitle: "Uno sotto l'altro",
            selected: !settings.blocksInGrid,
            preview: const LayoutPreview(LayoutPreviewKind.vertical),
            onTap: () =>
                controller.change((s) => s.copyWith(blocksInGrid: false)),
          ),
          OptionCard(
            title: 'Griglia',
            subtitle: 'Affiancati su più colonne',
            selected: settings.blocksInGrid,
            preview: const LayoutPreview(LayoutPreviewKind.grid),
            onTap: () =>
                controller.change((s) => s.copyWith(blocksInGrid: true)),
          ),
        ]),
        _Choice('Vista della Bibbia', [
          OptionCard(
            title: 'Tavola',
            subtitle: "Tutti i libri a colpo d'occhio",
            selected: !settings.bibleAsList,
            preview: const LayoutPreview(LayoutPreviewKind.table),
            onTap: () =>
                controller.change((s) => s.copyWith(bibleAsList: false)),
          ),
          OptionCard(
            title: 'Elenco',
            subtitle: 'Uguale ai canti',
            selected: settings.bibleAsList,
            preview: const LayoutPreview(LayoutPreviewKind.list),
            onTap: () =>
                controller.change((s) => s.copyWith(bibleAsList: true)),
          ),
        ]),
      ],
    );
  }
}

class _PageBody extends StatelessWidget {
  const _PageBody({required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 20,
    children: [
      Semantics(header: true, child: Text(title, style: TextStyles.heading)),
      ...children,
    ],
  );
}

class _Setting extends StatelessWidget {
  const _Setting(this.label, this.control);

  final String label;
  final Widget control;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    runSpacing: 12,
    children: [
      Text(label, style: TextStyles.medium),
      control,
    ],
  );
}

class _Swatches extends StatelessWidget {
  const _Swatches(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: children);
}

class _Choice extends StatelessWidget {
  const _Choice(this.label, this.cards);

  final String label;
  final List<Widget> cards;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      Text(label, style: TextStyles.medium),
      _CardGrid(minWidth: 200, children: cards),
    ],
  );
}

/// Schede affiancate, quante ne entrano, tutte larghe uguali.
class _CardGrid extends StatelessWidget {
  const _CardGrid({required this.minWidth, required this.children});

  final double minWidth;
  final List<Widget> children;

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = math.max(
        1,
        ((constraints.maxWidth + _gap) / (minWidth + _gap)).floor(),
      );
      final width = (constraints.maxWidth - _gap * (columns - 1)) / columns;
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final child in children)
            SizedBox(width: width - 0.01, child: child),
        ],
      );
    },
  );
}

class _WallpaperPreview extends StatelessWidget {
  const _WallpaperPreview({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(Metrics.smallRadius),
    child: SizedBox(height: 86, child: child),
  );
}
