import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/navigation.dart';
import '../look/look_card.dart';
import '../state/settings.dart';
import '../state/theme_editor.dart';
import '../themes/theme_gallery.dart';
import '../widgets/section_button.dart';
import 'idle_page.dart';
import 'library_page.dart';
import 'outputs_page.dart';
import 'page_body.dart';
import 'previews.dart';
import 'projector_page.dart';
import 'remote_page.dart';

class SettingsSection extends ConsumerWidget {
  const SettingsSection({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final desk = context.shape.isDesk;
    final chosen = ref.watch(settingsPageProvider);
    final current = SettingsPages.shown(chosen, context.shape.look);
    final nav = _Nav(current);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        MovingPanel(
          rect: layout.settings,
          child: Panel(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final page = RiseIn(
                  key: ValueKey(current),
                  child: switch (current) {
                    SettingsPage.appearance => const _Appearance(),
                    SettingsPage.wallpaper => const _Wallpaper(),
                    SettingsPage.reading => const _Reading(),
                    SettingsPage.library => const LibraryPage(),
                    SettingsPage.projector => const ProjectorPage(),
                    SettingsPage.outputs => const OutputsPage(),
                    SettingsPage.themes => const ThemesPage(),
                    SettingsPage.idle => const IdlePage(),
                    SettingsPage.remote => const RemotePage(),
                  },
                );
                if (desk) return _desk(context, nav, current, page);
                if (constraints.maxWidth < 660) {
                  return SingleChildScrollView(
                    key: ValueKey(current),
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 28),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        nav,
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
                        child: nav,
                      ),
                    ),
                    Expanded(
                      child: SingleChildScrollView(
                        key: ValueKey(current),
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
        if (layout.sideButtons)
          SectionButton(
            layout: layout,
            left: true,
            target: Section.songs,
            icon: IconPaths.music,
            label: 'Torna ai canti',
          ),
      ],
    );
  }

  Widget _desk(
    BuildContext context,
    Widget nav,
    SettingsPage current,
    Widget page,
  ) => Row(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SizedBox(
        width: 180,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const DeskBar(title: 'Impostazioni'),
            Expanded(child: SingleChildScrollView(child: nav)),
          ],
        ),
      ),
      ColoredBox(
        color: context.colors.sky,
        child: const SizedBox(width: Splitter.thickness),
      ),
      Expanded(
        // Gli output hanno un elenco loro, e usano tutto il posto.
        child: current == SettingsPage.outputs
            ? page
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  DeskBar(title: current.label),
                  Expanded(
                    child: SingleChildScrollView(
                      key: ValueKey(current),
                      padding: const EdgeInsets.all(18),
                      child: Align(
                        alignment: Alignment.topLeft,
                        // Più larghe, nome e comando finirebbero troppo lontani.
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 760),
                          child: page,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    ],
  );
}

class _Nav extends ConsumerWidget {
  const _Nav(this.current);

  final SettingsPage current;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: context.shape(4, 0),
    children: [
      if (!context.shape.isDesk)
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 10),
          child: Semantics(
            header: true,
            child: Text('Impostazioni', style: TextStyles.title),
          ),
        ),
      for (final page in SettingsPage.of(context.shape.look))
        NavItem(
          icon: page.icon,
          label: page.label,
          selected: page == current,
          onTap: () => ref.read(settingsPageProvider.notifier).open(page),
        ),
    ],
  );
}

class _Appearance extends ConsumerWidget {
  const _Appearance();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(settingsProvider.select((s) => s.appearance));
    final desk = context.shape.isDesk;
    void change(Appearance next) => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(appearance: next));
    return PageBody(
      title: 'Aspetto',
      children: [
        CardGrid(
          minWidth: 200,
          children: [
            for (final look in AppLook.values)
              LookCard(
                look: look,
                selected: look == appearance.look,
                // Cambiando aspetto l'editor dei temi si chiude.
                onTap: () => ref
                    .read(themeEditorProvider.notifier)
                    .leave(() => change(appearance.copyWith(look: look))),
              ),
          ],
        ),
        Setting(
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
        if (!desk)
          Setting(
            'Animazioni',
            SegmentedSelector(
              options: {for (final s in MotionSpeed.values) s: s.label},
              value: appearance.speed,
              onChanged: (v) => change(appearance.copyWith(speed: v)),
            ),
          ),
        if (desk)
          Setting(
            'Colore di ciò che è scelto',
            TintSwatches(
              value: appearance.tint,
              onChanged: (tint) => change(appearance.copyWith(tint: tint)),
            ),
          )
        else
          Setting(
            'Colore in evidenza',
            Swatches([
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
    return PageBody(
      title: 'Sfondo',
      children: [
        CardGrid(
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
        Setting(
          'Tinta',
          Swatches([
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
        Setting(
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
        Setting(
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
    return PageBody(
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
      CardGrid(minWidth: 200, children: cards),
    ],
  );
}

class _WallpaperPreview extends StatelessWidget {
  const _WallpaperPreview({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(context.shape.small),
    child: SizedBox(height: 86, child: child),
  );
}
