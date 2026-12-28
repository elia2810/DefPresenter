import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/projector.dart';
import '../state/settings.dart';
import 'page_body.dart';
import 'previews.dart';

/// Dove si vedono le slide.
class ProjectorPage extends ConsumerWidget {
  const ProjectorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final projector = ref.watch(projectorProvider).value;
    final screens = projector?.screens ?? const <ScreenItem>[];
    final colors = context.colors;
    final notice = _notice(settings, projector);
    return PageBody(
      title: 'Proiettore',
      children: [
        SwitchSetting(
          title: 'Mostra le slide sul proiettore',
          detail: 'Se lo spegni non si proietta nulla, nemmeno i canti',
          value: settings.projectorOn,
          onChanged: (on) =>
              controller.change((s) => s.copyWith(projectorOn: on)),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text('Quando non presenti nulla', style: TextStyles.medium),
            CardGrid(
              minWidth: 220,
              children: [
                for (final free in [false, true])
                  _RestCard(
                    free: free,
                    idle: settings.idle,
                    onTap: () => controller.change(
                      (s) => s.copyWith(idle: s.idle.copyWith(free: free)),
                    ),
                  ),
              ],
            ),
          ],
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Text('Schermo del proiettore', style: TextStyles.medium),
            CardGrid(
              minWidth: 170,
              children: [
                for (final (i, screen) in screens.indexed)
                  _ScreenCard(
                    number: i + 1,
                    screen: screen,
                    selected: screen.id == settings.projectorScreen,
                    onTap: () => controller.change(
                      (s) => s.copyWith(
                        projectorOn: true,
                        projectorScreen: screen.id,
                        projectorName: screen.name,
                      ),
                    ),
                  ),
              ],
            ),
            if (notice case (final title, final detail))
              InfoRow(title: title, detail: detail),
          ],
        ),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 12,
          children: [
            Text(
              'La scelta resta anche al prossimo avvio.',
              style: TextStyles.small.copyWith(color: colors.muted),
            ),
            AppButton(
              label: 'Mostra i numeri sugli schermi',
              onTap: ref.read(engineProvider).showScreenNumbers,
            ),
          ],
        ),
      ],
    );
  }

  /// Cosa impedisce di proiettare, e come rimediare.
  static (String, String)? _notice(
    AppSettings settings,
    ProjectorState? projector,
  ) {
    if (projector == null) return null;
    final name = settings.projectorName;
    return switch (projector.status) {
      ProjectorStatus.disconnected => (
        name.isEmpty
            ? 'Lo schermo scelto non è collegato'
            : '$name non è collegato',
        'Appena lo ricolleghi le slide tornano lì.',
      ),
      ProjectorStatus.onControlScreen => (
        'Sullo schermo scelto c’è la regia',
        'Sposta questa finestra su un altro schermo, oppure scegline un altro.',
      ),
      ProjectorStatus.failed => (
        'Il proiettore non si apre',
        projector.problem ?? '',
      ),
      _ when projector.screens.length < 2 => (
        'C’è un solo schermo',
        'Collega il proiettore. Se è già acceso, premi Windows + P e scegli '
            '«Estendi».',
      ),
      _ => null,
    };
  }
}

/// Cosa resta sullo schermo tra una presentazione e l'altra.
class _RestCard extends StatelessWidget {
  const _RestCard({
    required this.free,
    required this.idle,
    required this.onTap,
  });

  final bool free;
  final IdleScreen idle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => OptionCard(
    compact: true,
    title: free ? 'Schermo libero' : 'Schermo d’attesa',
    subtitle: free
        ? 'Si vede Windows. La slide compare solo mentre proietti, poi se ne va'
        : 'Il tuo sfondo copre sempre lo schermo',
    selected: idle.free == free,
    preview: ClipRRect(
      borderRadius: BorderRadius.circular(context.shape.small),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: free
            ? const FreeScreen()
            : BackdropView(idle.backdrop, still: true),
      ),
    ),
    onTap: onTap,
  );
}

class _ScreenCard extends StatelessWidget {
  const _ScreenCard({
    required this.number,
    required this.screen,
    required this.selected,
    required this.onTap,
  });

  final int number;
  final ScreenItem screen;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Opacity(
    opacity: screen.control ? 0.55 : 1,
    child: OptionCard(
      title: 'Schermo $number',
      subtitle: screen.control
          ? 'Qui c’è la regia'
          : [
              if (screen.name.isNotEmpty) screen.name,
              '${screen.width} × ${screen.height}',
            ].join(', '),
      selected: selected,
      preview: ScreenPreview(number),
      onTap: screen.control ? null : onTap,
    ),
  );
}
