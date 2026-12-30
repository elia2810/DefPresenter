import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/link.dart';
import '../state/settings.dart';

/// Le scelte di questo telefono. Quelle del PC non cambiano.
class OptionsView extends ConsumerWidget {
  const OptionsView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = FormFactor.of(context);
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final appearance = settings.appearance;
    void look(Appearance next) =>
        controller.change((s) => s.copyWith(appearance: next));
    return SingleChildScrollView(
      padding: EdgeInsets.symmetric(horizontal: form.side),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              const _Pc(),
              _Card([
                _Switch(
                  'Mostra anche la strofa dopo',
                  settings.twoVerses,
                  (v) => controller.change((s) => s.copyWith(twoVerses: v)),
                ),
                _Switch(
                  'Cambia con i tasti volume',
                  settings.volumeKeys,
                  (v) => controller.change((s) => s.copyWith(volumeKeys: v)),
                ),
              ]),
              _Card([
                const _Name('Colore dell’app'),
                SegmentedSelector(
                  expand: true,
                  options: {
                    for (final g in Ground.values)
                      g: g == Ground.gray ? 'Grigio' : g.label,
                  },
                  value: appearance.ground,
                  onChanged: (v) => look(appearance.copyWith(ground: v)),
                ),
                Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    const _Name('In evidenza'),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        for (final accent in Accent.values)
                          SwatchButton(
                            color: accent.of(appearance.ground.brightness),
                            semanticLabel: accent.label,
                            selected: accent == appearance.accent,
                            onTap: () =>
                                look(appearance.copyWith(accent: accent)),
                          ),
                      ],
                    ),
                  ],
                ),
              ]),
              _Card([
                const _Name('Animazioni'),
                SegmentedSelector(
                  expand: true,
                  options: {for (final s in MotionSpeed.values) s: s.label},
                  value: appearance.speed,
                  onChanged: (v) => look(appearance.copyWith(speed: v)),
                ),
              ]),
              _Card([
                const _Name('Libri della Bibbia'),
                SegmentedSelector(
                  expand: true,
                  options: const {false: 'Tavola', true: 'Elenco'},
                  value: settings.bibleAsList,
                  onChanged: (v) =>
                      controller.change((s) => s.copyWith(bibleAsList: v)),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }
}

class _Card extends StatelessWidget {
  const _Card(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Panel(
    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: children,
    ),
  );
}

class _Name extends StatelessWidget {
  const _Name(this.text);

  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: TextStyles.medium.copyWith(fontSize: 17));
}

class _Switch extends StatelessWidget {
  const _Switch(this.label, this.value, this.onChanged);

  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 14,
    children: [
      Expanded(child: ExcludeSemantics(child: _Name(label))),
      SizedBox(
        height: Metrics.touch,
        child: Center(
          child: AppSwitch(
            value: value,
            semanticLabel: label,
            onChanged: onChanged,
          ),
        ),
      ),
    ],
  );
}

class _Pc extends ConsumerWidget {
  const _Pc();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = ref.watch(linkProvider);
    final pc = link.pc;
    return _Card([
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pc?.label ?? 'Nessun PC',
                  style: TextStyles.rowTitle.copyWith(fontSize: 18),
                ),
                Text(
                  '${pc?.host ?? ''}, '
                  '${link.connected ? 'collegato' : 'non risponde'}',
                  style: TextStyles.small.copyWith(color: context.colors.muted),
                ),
              ],
            ),
          ),
          AppButton(
            label: 'Scollega',
            height: 44,
            onTap: ref.read(linkProvider.notifier).forget,
          ),
        ],
      ),
    ]);
  }
}
