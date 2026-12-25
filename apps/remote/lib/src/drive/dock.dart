import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/drive.dart';
import '../state/link.dart';

/// Cosa è a schermo e i pulsanti per cambiarlo, sempre sotto al pollice.
class Dock extends ConsumerWidget {
  const Dock({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context).isPhone;
    final (state, connected) = ref.watch(
      linkProvider.select((l) => (l.live, l.connected)),
    );
    final commands = ref.watch(commandsProvider);
    final live = state?.live;
    final black = state?.black ?? false;

    final now = Row(
      spacing: 12,
      children: [
        ExcludeSemantics(
          child: ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 92,
              height: 52,
              child: SlideView(
                text: live?.slide.text ?? '',
                reference: live?.slide.reference,
                black: black,
                style: SlideStyle.parse(state?.style) ?? SlideStyle.classic,
                idle: IdleScreen.parse(state?.idle),
              ),
            ),
          ),
        ),
        Expanded(
          child: _Now(live: live, black: black),
        ),
        AppButton(
          label: 'Nero',
          active: black,
          radius: Metrics.blockRadius,
          onTap: connected && live != null ? commands.toggleBlack : null,
        ),
      ],
    );
    final steps = Row(
      spacing: 10,
      children: [
        Expanded(
          child: AppButton(
            icon: IconPaths.previous,
            semanticLabel: 'Precedente',
            height: 68,
            radius: Metrics.blockRadius,
            onTap: connected && live != null && live.index > 0
                ? commands.previous
                : null,
          ),
        ),
        Expanded(
          flex: 3,
          child: _Next(live: live, connected: connected),
        ),
      ],
    );
    return Semantics(
      container: true,
      label: 'In proiezione',
      child: Panel(
        padding: const EdgeInsets.all(12),
        child: phone
            ? Column(spacing: 10, children: [now, steps])
            : Row(
                spacing: 10,
                children: [
                  Expanded(child: now),
                  SizedBox(
                    width: FormFactor.of(context).stepsWidth,
                    child: steps,
                  ),
                ],
              ),
      ),
    );
  }
}

class _Now extends ConsumerWidget {
  const _Now({required this.live, required this.black});

  final LiveItem? live;
  final bool black;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = this.live;
    final (title, detail) = switch (live) {
      null => (
        'Niente in proiezione',
        ref.watch(openItemProvider) != null
            ? 'Tocca un blocco per iniziare'
            : ref.watch(songsProvider).value?.isEmpty ?? false
            ? 'Nessun canto trovato'
            : 'Scegli cosa mostrare',
      ),
      _ => (black ? BlockStatus.black.label : live.slide.label, live.title),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyles.strong.copyWith(height: 1.3),
        ),
        Text(
          detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyles.small.copyWith(
            height: 1.3,
            color: context.colors.muted,
          ),
        ),
      ],
    );
  }
}

class _Next extends ConsumerWidget {
  const _Next({required this.live, required this.connected});

  final LiveItem? live;
  final bool connected;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = this.live;
    final open = ref.watch(openItemProvider);
    final first = live != null || open == null
        ? null
        : ref.watch(openSlidesProvider(open)).value?.firstOrNull;
    final (title, detail, active) = switch ((live, first)) {
      (final live?, _) when live.next != null => (
        'Avanti',
        live.next!.label,
        true,
      ),
      (final live?, _) => (
        'Non c’è altro',
        live.bookId == null ? 'Fine del canto' : 'Fine del capitolo',
        false,
      ),
      (null, final first?) => ('Inizia', first.label, true),
      (null, null) => ('Inizia', 'Scegli un canto', false),
    };
    return NextButton(
      title: title,
      detail: detail,
      height: 68,
      radius: Metrics.blockRadius,
      large: true,
      onTap: connected && active ? ref.read(commandsProvider).next : null,
    );
  }
}
