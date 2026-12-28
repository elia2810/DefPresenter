import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/projection.dart';
import 'live_preview.dart';

/// Cosa è a schermo e i comandi per cambiarlo, in alto a destra. Dove non c'è
/// posto al suo posto c'è la `ProjectionBar`.
class ProjectionPanel extends ConsumerWidget {
  const ProjectionPanel({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shape = context.shape;
    final live = ref.watch(liveProvider);
    final black = ref.watch(
      projectionProvider.select((s) => s.value?.black ?? false),
    );
    final commands = ref.watch(projectionCommandsProvider);
    return Semantics(
      container: true,
      label: 'Proiezione',
      child: Panel(
        padding: EdgeInsets.all(shape(14, 0)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: Pressable(
                onTap: live == null ? null : commands.openLive,
                radius: shape.small,
                builder: (context, state) => Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(shape(14, 0)),
                      child: const AspectRatio(
                        aspectRatio: 16 / 9,
                        child: LivePreview(),
                      ),
                    ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: shape(4, 10)),
                        child: shape.isDesk ? _Line(live) : _Lines(live),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Padding(
              padding: shape(
                EdgeInsets.zero,
                const EdgeInsets.fromLTRB(8, 0, 8, 8),
              ),
              child: _Buttons(live: live, black: black, commands: commands),
            ),
          ],
        ),
      ),
    );
  }
}

/// Il nome di ciò che è a schermo, con cosa viene dopo.
class _Lines extends ConsumerWidget {
  const _Lines(this.live);

  final LiveContent? live;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, detail) = ref.watch(nowProvider);
    final muted = TextStyles.small.copyWith(color: context.colors.muted);
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          spacing: 8,
          children: [
            Expanded(
              flex: 3,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyles.strong.copyWith(height: 1.35),
              ),
            ),
            if (live case final live?)
              Expanded(
                flex: 2,
                child: Text(
                  afterLabel(live),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: muted,
                ),
              ),
          ],
        ),
        Text(
          detail,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: muted.copyWith(height: 1.35),
        ),
      ],
    );
  }
}

/// Lo stesso, su una riga sola.
class _Line extends ConsumerWidget {
  const _Line(this.live);

  final LiveContent? live;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, detail) = ref.watch(nowProvider);
    return Row(
      spacing: 8,
      children: [
        if (live != null) Flexible(child: LiveTag(title)),
        Expanded(
          child: Text(
            live == null ? title : detail,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }
}

class _Buttons extends ConsumerWidget {
  const _Buttons({
    required this.live,
    required this.black,
    required this.commands,
  });

  final LiveContent? live;
  final bool black;
  final ProjectionCommands commands;

  @override
  Widget build(BuildContext context, WidgetRef ref) => LayoutBuilder(
    builder: (context, constraints) {
      final live = this.live;
      final start = ref.watch(startProvider);
      final desk = context.shape.isDesk;
      // I tasti si scrivono solo dove ci stanno.
      final keys = desk && constraints.maxWidth >= 300;
      return Row(
        spacing: context.shape(8, 4),
        children: [
          AppButton(
            icon: IconPaths.previous,
            semanticLabel: 'Indietro',
            height: 44,
            onTap: live == null || live.index == 0 ? null : commands.previous,
          ),
          Expanded(
            child: live == null
                ? NextButton(
                    title: 'Proietta',
                    detail: start?.label ?? 'Niente di aperto',
                    compact: !desk,
                    height: 44,
                    onTap: start == null ? null : commands.next,
                  )
                : NextButton(
                    title: live.next == null ? 'Fine' : 'Avanti',
                    detail:
                        live.next?.label ??
                        (live.songId != null ? 'del canto' : 'del capitolo'),
                    compact: !desk,
                    height: 44,
                    onTap: live.next == null ? null : commands.next,
                  ),
          ),
          AppButton(
            label: 'Nero',
            shortcut: keys ? 'N' : null,
            compact: true,
            active: black,
            height: 44,
            onTap: live == null ? null : commands.toggleBlack,
          ),
          AppButton(
            label: 'Togli',
            shortcut: keys ? 'Esc' : null,
            compact: true,
            height: 44,
            onTap: live == null ? null : commands.clear,
          ),
        ],
      );
    },
  );
}
