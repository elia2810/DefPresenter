import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/projection.dart';
import 'live_preview.dart';

/// La barra in basso, nelle finestre dove non c'è posto per il
/// `ProjectionPanel`: cosa è a schermo e i comandi per cambiarlo.
///
/// Resta anche quando non c'è niente in proiezione, e allora dice da dove si
/// comincia.
class ProjectionBar extends ConsumerWidget {
  const ProjectionBar({super.key, required this.narrow});

  /// Senza anteprima e con meno testo.
  final bool narrow;

  /// Sotto questa larghezza non ci sta tutto. Conta anche mentre la finestra si
  /// allarga e la barra la segue.
  static const _roomy = 740.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, constraints) =>
        _bar(context, ref, narrow || constraints.maxWidth < _roomy),
  );

  Widget _bar(BuildContext context, WidgetRef ref, bool narrow) {
    final live = ref.watch(liveProvider);
    final black = ref.watch(
      projectionProvider.select((s) => s.value?.black ?? false),
    );
    final commands = ref.watch(projectionCommandsProvider);
    final height = narrow ? 52.0 : 60.0;

    return Semantics(
      container: true,
      label: 'Proiezione',
      child: Panel(
        padding: EdgeInsets.all(narrow ? 8 : 12),
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              child: Pressable(
                onTap: live == null ? null : commands.openLive,
                radius: context.shape.small,
                builder: (context, state) => _Now(narrow: narrow),
              ),
            ),
            AppButton(
              label: 'Nero',
              shortcut: narrow ? null : 'N',
              active: black,
              height: height,
              onTap: live == null ? null : commands.toggleBlack,
            ),
            if (!narrow)
              AppButton(
                label: 'Togli',
                shortcut: 'Esc',
                height: height,
                onTap: live == null ? null : commands.clear,
              ),
            AppButton(
              icon: IconPaths.previous,
              semanticLabel: 'Indietro',
              height: height,
              onTap: live == null || live.index == 0 ? null : commands.previous,
            ),
            SizedBox(
              width: narrow ? 76 : 190,
              child: live == null
                  ? _start(ref, commands, height, narrow)
                  : _next(live, commands, height, narrow),
            ),
          ],
        ),
      ),
    );
  }

  Widget _start(
    WidgetRef ref,
    ProjectionCommands commands,
    double height,
    bool narrow,
  ) {
    final start = ref.watch(startProvider);
    return NextButton(
      title: 'Proietta',
      detail: start?.label ?? 'Niente di aperto',
      compact: narrow,
      height: height,
      onTap: start == null ? null : commands.next,
    );
  }

  Widget _next(
    LiveContent live,
    ProjectionCommands commands,
    double height,
    bool narrow,
  ) {
    final next = live.next;
    return NextButton(
      title: next == null ? 'Fine' : 'Avanti',
      detail:
          next?.label ?? (live.songId != null ? 'del canto' : 'del capitolo'),
      compact: narrow,
      height: height,
      onTap: next == null ? null : commands.next,
    );
  }
}

/// Cosa si vede adesso sul proiettore.
class _Now extends ConsumerWidget {
  const _Now({required this.narrow});

  final bool narrow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, detail) = ref.watch(nowProvider);
    return Row(
      spacing: 14,
      children: [
        if (!narrow)
          ClipRRect(
            borderRadius: BorderRadius.circular(context.shape(10, 0)),
            child: const SizedBox(width: 106, height: 60, child: LivePreview()),
          ),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyles.strong.copyWith(height: 1.35),
              ),
              Text(
                detail,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyles.small.copyWith(
                  height: 1.35,
                  color: context.colors.muted,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
