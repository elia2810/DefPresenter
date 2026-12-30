import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/look.dart';
import '../state/mode.dart';
import '../state/navigation.dart';
import '../state/output.dart';
import '../state/projector.dart';
import '../state/settings.dart';
import '../text.dart';
import 'page_body.dart';
import 'previews.dart';
import 'screens.dart';

/// In Semplice: lo schermo delle slide e cosa si vede quando non si presenta.
class ScreenPage extends ConsumerWidget {
  const ScreenPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final controller = ref.read(settingsProvider.notifier);
    final projector = ref.watch(projectorProvider).value;
    final screens = projector?.screens ?? const <ScreenItem>[];
    final notice = screenNotice(settings.mainOutput, projector);
    void change(Output output) =>
        controller.change((s) => s.withOutput(output));
    return PageBody(
      title: 'Schermo',
      children: [
        SwitchSetting(
          title: 'Mostra le slide',
          detail: 'Se lo spegni non si proietta nulla',
          value: settings.projectorOn,
          onChanged: (on) => change(settings.mainOutput.copyWith(on: on)),
        ),
        SettingGroup(
          'Quale schermo',
          action: NumberButton(
            label: 'Mostra i numeri sugli schermi',
            onTap: ref.read(engineProvider).showScreenNumbers,
          ),
          children: [
            CardGrid(
              minWidth: 170,
              children: [
                for (final (i, screen) in screens.indexed)
                  _ScreenCard(
                    number: i + 1,
                    screen: screen,
                    user: settings.moreOutputs
                        .where(
                          (o) =>
                              o.on &&
                              o.kind == OutputKind.screen &&
                              o.screen == screen.id,
                        )
                        .firstOrNull,
                    selected: screen.id == settings.projectorScreen,
                    onTap: () => change(
                      settings.mainOutput.copyWith(
                        on: true,
                        screen: screen.id,
                        screenName: screen.name,
                      ),
                    ),
                  ),
              ],
            ),
            if (notice case (final title, final detail))
              InfoRow(title: title, detail: detail),
          ],
        ),
        const Bare(_OtherOutputs()),
        const _Rest(),
      ],
    );
  }
}

/// Ciò che si è preparato in Completa resta acceso: qui lo si dice soltanto.
class _OtherOutputs extends ConsumerWidget {
  const _OtherOutputs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final others = ref.watch(
      settingsProvider.select(
        (s) => [
          for (final o in s.moreOutputs)
            if (o.on && o.kind != OutputKind.mirror) o.name,
        ].join(', '),
      ),
    );
    if (others.isEmpty) return const SizedBox();
    final count = others.split(', ').length;
    return InfoRow(
      title: count == 1
          ? 'È acceso anche un altro output'
          : 'Sono accesi anche ${countOf(count, 'altro output', 'altri output')}',
      detail: others,
      stackBelow: 460,
      trailing: [
        NumberButton(
          label: 'Aprili in Completa',
          raised: true,
          onTap: () => ref
              .read(modeQuestionProvider.notifier)
              .ask(
                AppMode.full,
                then: () => ref
                    .read(settingsPageProvider.notifier)
                    .open(SettingsPage.outputs),
              ),
        ),
      ],
    );
  }
}

/// Cosa resta sullo schermo tra una presentazione e l'altra.
class _Rest extends ConsumerWidget {
  const _Rest();

  static const _drawings = {
    IdleKind.hills: 'Colline',
    IdleKind.stars: 'Stelle',
    IdleKind.rays: 'Raggi',
    IdleKind.arches: 'Arcate',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final look = ref.read(lookProvider);
    final idle = settings.idle;
    final main = settings.mainOutput;
    final controller = ref.read(settingsProvider.notifier);
    final black =
        main.rest == OutputRest.black ||
        main.rest == OutputRest.idle && idle.kind == IdleKind.black;

    void rest(OutputRest rest) => controller.change(
      (s) => s.withOutput(s.mainOutput.copyWith(rest: rest)),
    );
    void show(IdleKind kind) => controller.change(
      (s) => s
          .withOutput(s.mainOutput.copyWith(rest: OutputRest.idle))
          .copyWith(idle: s.idle.copyWith(kind: kind, free: false)),
    );

    Widget card(
      String title,
      bool selected,
      Widget preview,
      VoidCallback tap,
    ) => OptionCard(
      compact: true,
      title: title,
      selected: selected,
      preview: ClipRRect(
        borderRadius: BorderRadius.circular(context.shape.picture),
        child: AspectRatio(aspectRatio: 16 / 9, child: preview),
      ),
      onTap: tap,
    );

    Widget file(IdleKind kind, String title, String? name) {
      final chosen = main.rest == OutputRest.idle && idle.kind == kind;
      return card(
        title,
        chosen,
        name == null
            ? ColoredBox(
                color: context.colors.cardHover,
                child: const Center(
                  child: AppIcon(IconPaths.add, strokeWidth: 1.8),
                ),
              )
            : BackdropView(idle.copyWith(kind: kind).backdrop, still: true),
        // Se è già scelta, un altro clic la cambia.
        () {
          show(kind);
          if (name == null || chosen) {
            unawaited(look.pickForIdle(video: kind == IdleKind.video));
          }
        },
      );
    }

    return SettingGroup(
      'Quando non presenti',
      children: [
        CardGrid(
          minWidth: 150,
          children: [
            card(
              'Nero',
              black,
              const ColoredBox(color: Color(0xFF000000)),
              () => rest(OutputRest.black),
            ),
            for (final MapEntry(key: kind, value: name) in _drawings.entries)
              card(
                name,
                main.rest == OutputRest.idle && idle.kind == kind,
                BackdropView(idle.copyWith(kind: kind).backdrop, still: true),
                () => show(kind),
              ),
            file(IdleKind.image, 'Una tua foto', idle.image),
            file(IdleKind.video, 'Un tuo video', idle.video),
            card(
              'Schermo libero',
              main.rest == OutputRest.free,
              const FreeScreen(),
              () => rest(OutputRest.free),
            ),
          ],
        ),
        Text(
          main.rest == OutputRest.free
              ? 'Si vede Windows. La slide compare solo mentre proietti.'
              : 'Esc finisce la presentazione e torna qui.',
          style: TextStyles.small.copyWith(color: context.colors.muted),
        ),
      ],
    );
  }
}

class _ScreenCard extends StatelessWidget {
  const _ScreenCard({
    required this.number,
    required this.screen,
    required this.user,
    required this.selected,
    required this.onTap,
  });

  final int number;
  final ScreenItem screen;

  /// L'output che lo sta già usando.
  final Output? user;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final free = !screen.control && user == null;
    return Opacity(
      opacity: free ? 1 : 0.55,
      child: OptionCard(
        title: 'Schermo $number',
        subtitle: screen.control
            ? 'Qui c’è la regia'
            : user != null
            ? 'Lo usa ${user!.name}'
            : [
                if (screen.name.isNotEmpty) screen.name,
                '${screen.width} × ${screen.height}',
              ].join(', '),
        selected: selected,
        preview: ScreenPreview(number),
        onTap: free ? onTap : null,
      ),
    );
  }
}
