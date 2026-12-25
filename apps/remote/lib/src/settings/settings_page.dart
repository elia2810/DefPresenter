import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/link.dart';
import '../state/navigation.dart';
import '../state/settings.dart';

/// Le scelte di questo telefono. Quelle del PC non cambiano.
class SettingsPage extends ConsumerWidget {
  const SettingsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final appearance = settings.appearance;
    void look(Appearance next) =>
        controller.change((s) => s.copyWith(appearance: next));

    return SafeArea(
      child: Padding(
        padding: FormFactor.of(context).padding,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 620, maxHeight: 820),
            child: Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(14, 14, 16, 6),
                    child: Row(
                      spacing: 12,
                      children: [
                        AppButton(
                          icon: IconPaths.previous,
                          semanticLabel: 'Chiudi le impostazioni',
                          onTap: () => ref
                              .read(settingsOpenProvider.notifier)
                              .set(false),
                        ),
                        Semantics(
                          header: true,
                          child: Text(
                            'Impostazioni',
                            style: TextStyles.strong.copyWith(
                              fontSize: 24,
                              height: 1.2,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(18, 10, 18, 20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 18,
                        children: [
                          const _Pc(),
                          _Row(
                            'Modalità canto',
                            SegmentedSelector(
                              options: const {true: 'Due strofe', false: 'Una'},
                              value: settings.twoVerses,
                              onChanged: (v) => controller.change(
                                (s) => s.copyWith(twoVerses: v),
                              ),
                            ),
                          ),
                          _Row(
                            'Cambia con i tasti volume',
                            SegmentedSelector(
                              options: const {true: 'Sì', false: 'No'},
                              value: settings.volumeKeys,
                              onChanged: (v) => controller.change(
                                (s) => s.copyWith(volumeKeys: v),
                              ),
                            ),
                          ),
                          _Row(
                            'Vista della Bibbia',
                            SegmentedSelector(
                              options: const {false: 'Tavola', true: 'Elenco'},
                              value: settings.bibleAsList,
                              onChanged: (v) => controller.change(
                                (s) => s.copyWith(bibleAsList: v),
                              ),
                            ),
                          ),
                          _Row(
                            'Tema',
                            SegmentedSelector(
                              options: const {
                                Brightness.dark: 'Scuro',
                                Brightness.light: 'Chiaro',
                              },
                              value: appearance.brightness,
                              onChanged: (v) =>
                                  look(appearance.copyWith(brightness: v)),
                            ),
                          ),
                          _Row(
                            'Animazioni',
                            SegmentedSelector(
                              options: {
                                for (final s in MotionSpeed.values) s: s.label,
                              },
                              value: appearance.speed,
                              onChanged: (v) =>
                                  look(appearance.copyWith(speed: v)),
                            ),
                          ),
                          _Row(
                            'Colore',
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final accent in Accent.values)
                                  SwatchButton(
                                    color: accent.of(appearance.brightness),
                                    semanticLabel: accent.label,
                                    selected: accent == appearance.accent,
                                    onTap: () => look(
                                      appearance.copyWith(accent: accent),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          _Row(
                            'Tinta',
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                for (final tint in Tint.values)
                                  SwatchButton(
                                    color: tint.sample(appearance.brightness),
                                    semanticLabel: tint.label,
                                    selected: tint == appearance.tint,
                                    onTap: () =>
                                        look(appearance.copyWith(tint: tint)),
                                  ),
                              ],
                            ),
                          ),
                          _Wallpapers(settings.wallpaper),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.control);

  final String label;
  final Widget control;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    runSpacing: 8,
    children: [
      Text(label, style: TextStyles.medium),
      control,
    ],
  );
}

class _Pc extends ConsumerWidget {
  const _Pc();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = ref.watch(linkProvider);
    final pc = link.pc;
    return InfoRow(
      title: pc?.label ?? 'Nessun PC',
      detail:
          '${pc?.host ?? ''}, '
          '${link.connected ? 'collegato' : 'non risponde'}',
      trailing: [
        NumberButton(
          label: 'Scollega',
          raised: true,
          onTap: () {
            ref.read(settingsOpenProvider.notifier).set(false);
            ref.read(linkProvider.notifier).forget();
          },
        ),
      ],
    );
  }
}

class _Wallpapers extends ConsumerWidget {
  const _Wallpapers(this.selected);

  final WallpaperKind selected;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Text('Sfondo', style: TextStyles.medium),
      Row(
        spacing: 8,
        children: [
          for (final kind in WallpaperKind.values.where(
            (k) => k != WallpaperKind.plain,
          ))
            Expanded(
              child: Pressable(
                onTap: () => ref
                    .read(settingsProvider.notifier)
                    .change((s) => s.copyWith(wallpaper: kind)),
                radius: Metrics.fieldRadius,
                selected: kind == selected,
                builder: (context, state) => Surface(
                  color: context.colors.card,
                  radius: Metrics.fieldRadius,
                  ring: kind == selected ? context.colors.accent : null,
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 8),
                  child: Column(
                    spacing: 6,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(11),
                        child: SizedBox(
                          height: 64,
                          width: double.infinity,
                          child: Wallpaper(kind),
                        ),
                      ),
                      Text(
                        kind.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyles.small,
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    ],
  );
}
