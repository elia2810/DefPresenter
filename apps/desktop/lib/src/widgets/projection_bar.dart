import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/projection.dart';

/// La barra in basso: cosa è a schermo e i comandi per cambiarlo.
class ProjectionBar extends ConsumerStatefulWidget {
  const ProjectionBar({super.key, required this.narrow});

  /// Senza anteprima e con meno testo.
  final bool narrow;

  @override
  ConsumerState<ProjectionBar> createState() => _ProjectionBarState();
}

class _ProjectionBarState extends ConsumerState<ProjectionBar> {
  /// Mentre la barra scivola via mostra ancora l'ultimo contenuto.
  LiveContent? _last;

  @override
  Widget build(BuildContext context) {
    final live = _last = ref.watch(liveProvider) ?? _last;
    if (live == null) return const SizedBox();
    final black = ref.watch(
      projectionProvider.select((s) => s.value?.black ?? false),
    );
    final commands = ref.watch(projectionCommandsProvider);
    final colors = context.colors;
    final narrow = widget.narrow;
    final height = narrow ? 52.0 : 60.0;
    final next = live.next;

    return Semantics(
      container: true,
      label: 'In proiezione',
      child: Panel(
        padding: EdgeInsets.all(narrow ? 8 : 12),
        child: Row(
          spacing: 10,
          children: [
            Expanded(
              child: Pressable(
                onTap: commands.openLive,
                radius: Metrics.smallRadius,
                builder: (context, state) => Row(
                  spacing: 14,
                  children: [
                    if (!narrow)
                      ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: ExcludeSemantics(
                          child: SizedBox(
                            width: 106,
                            height: 60,
                            child: SlideView(
                              text: live.slide.text,
                              reference: live.slide.reference,
                              black: black,
                            ),
                          ),
                        ),
                      ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            black ? BlockStatus.black.label : live.slide.label,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyles.strong.copyWith(height: 1.35),
                          ),
                          Text(
                            live.title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyles.small.copyWith(
                              height: 1.35,
                              color: colors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            AppButton(
              label: 'Nero',
              active: black,
              height: height,
              onTap: commands.toggleBlack,
            ),
            if (!narrow)
              AppButton(label: 'Togli', height: height, onTap: commands.clear),
            AppButton(
              icon: IconPaths.previous,
              semanticLabel: 'Indietro',
              height: height,
              onTap: live.index == 0 ? null : commands.previous,
            ),
            _NextButton(
              next: next?.label,
              isSong: live.songId != null,
              compact: narrow,
              height: height,
              onTap: next == null ? null : commands.next,
            ),
          ],
        ),
      ),
    );
  }
}

class _NextButton extends StatelessWidget {
  const _NextButton({
    required this.next,
    required this.isSong,
    required this.compact,
    required this.height,
    required this.onTap,
  });

  /// L'etichetta della slide dopo, se c'è.
  final String? next;
  final bool isSong;
  final bool compact;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final (title, detail) = switch (next) {
      final label? => ('Avanti', label),
      null => ('Fine', isSong ? 'del canto' : 'del capitolo'),
    };
    return AnimatedOpacity(
      duration: context.motion.fixed(Motion.color),
      opacity: onTap == null ? 0.4 : 1,
      child: Pressable(
        onTap: onTap,
        radius: Metrics.fieldRadius,
        semanticLabel: '$title, $detail',
        builder: (context, state) => AnimatedScale(
          duration: context.motion.fixed(Motion.color),
          curve: Motion.pop,
          scale: state.pressed ? 0.97 : 1,
          child: Surface(
            color: colors.accent,
            radius: Metrics.fieldRadius,
            padding: const EdgeInsets.symmetric(horizontal: 18),
            constraints: BoxConstraints(
              minWidth: compact ? 76 : 180,
              maxWidth: compact ? 76 : 180,
              minHeight: height,
              maxHeight: height,
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: colors.onAccent),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  if (!compact)
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            style: TextStyles.medium.copyWith(
                              fontSize: 13,
                              height: 1.25,
                            ),
                          ),
                          Text(
                            detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyles.strong.copyWith(height: 1.25),
                          ),
                        ],
                      ),
                    ),
                  const AppIcon(IconPaths.next, size: 24, strokeWidth: 2.2),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
