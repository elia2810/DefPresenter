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
    final now = Pressable(
      onTap: live == null ? null : commands.openLive,
      radius: shape.picture,
      builder: (context, state) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(shape.picture),
            child: const AspectRatio(aspectRatio: 16 / 9, child: LivePreview()),
          ),
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: shape(6, 6, 10)),
              child: shape.isFlat ? _Line(live) : _Lines(live),
            ),
          ),
        ],
      ),
    );
    final buttons = _Buttons(live: live, black: black, commands: commands);
    return Semantics(
      container: true,
      label: 'Proiezione',
      child: Panel(
        padding: EdgeInsets.all(shape(16, 10, 0)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(child: now),
            Padding(
              padding: shape(
                EdgeInsets.zero,
                EdgeInsets.zero,
                const EdgeInsets.fromLTRB(8, 0, 8, 8),
              ),
              child: buttons,
            ),
          ],
        ),
      ),
    );
  }
}

/// Il nome di ciò che è a schermo.
class _Lines extends ConsumerWidget {
  const _Lines(this.live);

  final LiveContent? live;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (title, detail) = ref.watch(nowProvider);
    final colors = context.colors;
    final small = TextStyles.small.copyWith(color: colors.muted);
    final on = live != null;
    final name = Text(
      title,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyles.heading.copyWith(
        fontWeight: context.shape(FontWeight.w500, FontWeight.w600),
        color: colors.ink,
      ),
    );
    final what = Text(
      detail,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: small,
    );
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 1,
      children: [
        Eyebrow(
          on ? 'In proiezione' : 'Schermo',
          color: on ? null : colors.muted,
        ),
        if (context.shape.isDense)
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            spacing: 8,
            children: [
              Flexible(flex: 3, child: name),
              Flexible(flex: 2, child: what),
            ],
          )
        else ...[
          name,
          what,
        ],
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
      final step = ref.watch(nextStepProvider);
      final shape = context.shape;
      // I tasti si scrivono solo dove ci stanno.
      final keys = shape.isDense && constraints.maxWidth >= 250;
      final previous = AppButton(
        icon: IconPaths.previous,
        semanticLabel: 'Indietro',
        onTap: live == null || live.index == 0 ? null : commands.previous,
      );
      final next = NextButton(
        title: step.title,
        detail: step.detail,
        onTap: step.enabled ? commands.next : null,
      );
      final nero = AppButton(
        label: 'Nero',
        shortcut: keys ? 'N' : null,
        compact: true,
        active: black,
        onTap: live == null ? null : commands.toggleBlack,
      );
      final togli = AppButton(
        label: 'Togli',
        shortcut: keys ? 'Esc' : null,
        compact: true,
        onTap: live == null ? null : commands.clear,
      );
      final gap = shape(8.0, 6.0, 4.0);
      return switch (shape.look) {
        // Avanti è il pulsante che si usa di più: prende tutta la riga.
        AppLook.simple => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            next,
            Row(
              spacing: gap,
              children: [
                previous,
                Expanded(child: nero),
                Expanded(child: togli),
              ],
            ),
          ],
        ),
        AppLook.metro => Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: gap,
          children: [
            Row(
              spacing: gap,
              children: [
                previous,
                Expanded(child: next),
              ],
            ),
            Row(
              spacing: gap,
              children: [
                Expanded(child: nero),
                Expanded(child: togli),
              ],
            ),
          ],
        ),
        AppLook.desk => Row(
          spacing: gap,
          children: [
            previous,
            Expanded(child: next),
            nero,
            togli,
          ],
        ),
      };
    },
  );
}
