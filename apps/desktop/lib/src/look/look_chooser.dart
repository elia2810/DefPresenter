import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/settings.dart';
import 'look_card.dart';

/// Al primo avvio chiede come deve essere l'app. Dietro si vede subito com'è.
class LookChooser extends ConsumerWidget {
  const LookChooser({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    if (!settings.asksLook) return const SizedBox();
    final controller = ref.read(settingsProvider.notifier);
    final shape = context.shape;
    return ModalLayer(
      label: 'Scegli l’aspetto',
      maxWidth: shape(720, 620),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(shape(28, 20)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: shape(20, 14),
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 4,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Come vuoi DefPresenter?',
                    style: TextStyles.title,
                  ),
                ),
                Text(
                  'Le funzioni sono le stesse. Puoi cambiare idea quando vuoi '
                  'in Impostazioni, Aspetto.',
                  style: TextStyles.body.copyWith(color: context.colors.muted),
                ),
              ],
            ),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                for (final look in AppLook.values)
                  Expanded(
                    child: LookCard(
                      look: look,
                      selected: look == settings.appearance.look,
                      onTap: () => controller.change(
                        (s) => s.copyWith(
                          appearance: s.appearance.copyWith(look: look),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            Align(
              alignment: Alignment.centerRight,
              child: AppButton(
                label: 'Usa questo',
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
