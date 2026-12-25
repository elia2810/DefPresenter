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
            SizedBox(
              width: narrow ? 76 : 180,
              child: NextButton(
                title: next == null ? 'Fine' : 'Avanti',
                detail:
                    next?.label ??
                    (live.songId != null ? 'del canto' : 'del capitolo'),
                compact: narrow,
                height: height,
                onTap: next == null ? null : commands.next,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
