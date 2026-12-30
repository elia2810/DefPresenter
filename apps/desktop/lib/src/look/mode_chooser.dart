import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/mode.dart';
import '../state/settings.dart';
import 'mode_card.dart';

/// Al primo avvio chiede come si userà l'app. Dietro si vede subito com'è.
class ModeChooser extends ConsumerWidget {
  const ModeChooser({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (!settings.asksLook) return const SizedBox();
    final controller = ref.read(settingsProvider.notifier);
    final shape = context.shape;
    final mode = settings.appearance.look.mode;
    return ModalLayer(
      label: 'Come userai DefPresenter?',
      maxWidth: shape(780, 680),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(shape(28, 20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: shape(20, 14),
          children: [
            const _Title(
              'Come userai DefPresenter?',
              'Puoi cambiare quando vuoi. Quello che prepari vale in tutte e '
                  'due.',
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                for (final choice in AppMode.values)
                  Expanded(
                    child: ModeCard(
                      mode: choice,
                      selected: choice == mode,
                      onTap: () => controller.change(
                        (s) => s.copyWith(
                          appearance: s.appearance.copyWith(
                            look: s.lookOf(choice),
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                label: 'Inizia con ${mode.label}',
                primary: true,
                onTap: () =>
                    controller.change((s) => s.copyWith(asksLook: false)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  const _Title(this.title, this.detail);

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 4,
    children: [
      Semantics(header: true, child: Text(title, style: TextStyles.title)),
      Text(
        detail,
        style: TextStyles.body.copyWith(color: context.colors.muted),
      ),
    ],
  );
}

/// Dice cosa cambia prima di passare all'altra modalità.
class ModeDialog extends ConsumerWidget {
  const ModeDialog({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final to = ref.watch(modeQuestionProvider)?.to;
    if (to == null) return const SizedBox();
    final mode = ref.read(modeQuestionProvider.notifier);
    final full = to == AppMode.full;
    final from = full ? AppMode.simple : AppMode.full;
    return ModalLayer(
      label: 'Passare a ${to.label}?',
      maxWidth: context.shape(560, 500),
      onDismiss: mode.stay,
      child: SingleChildScrollView(
        padding: EdgeInsets.all(context.shape(28, 20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.shape(18, 14),
          children: [
            Text('Passare a ${to.label}?', style: TextStyles.title),
            ExcludeSemantics(child: ModePicture(to)),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Text(
                  full
                      ? 'In più trovi l’editor dei temi, l’aspetto del singolo '
                            'canto, più schermi e la diretta.'
                      : 'Restano canti, Bibbia e le scelte di base. Schermi, '
                            'temi e aspetti che hai preparato continuano a '
                            'funzionare.',
                  style: TextStyles.medium,
                ),
                Text(
                  'Sugli schermi non cambia nulla, e puoi tornare a '
                  '${from.label} quando vuoi.',
                  style: TextStyles.small.copyWith(color: context.colors.muted),
                ),
              ],
            ),
            Wrap(
              alignment: WrapAlignment.end,
              spacing: 8,
              runSpacing: 8,
              children: [
                AppButton(label: 'Resta in ${from.label}', onTap: mode.stay),
                AppButton(
                  label: 'Passa a ${to.label}',
                  primary: true,
                  onTap: mode.go,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
