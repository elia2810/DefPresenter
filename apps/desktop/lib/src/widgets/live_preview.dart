import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/look.dart';
import '../state/projection.dart';
import '../state/settings.dart';

/// La stessa slide che si vede sul proiettore.
class LivePreview extends ConsumerWidget {
  const LivePreview({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final slide = ref.watch(liveProvider)?.slide;
    final idle = ref.watch(settingsProvider.select((s) => s.idle));
    if (slide == null && idle.free) {
      return const ExcludeSemantics(child: FreeScreen());
    }
    return ExcludeSemantics(
      child: SlideView(
        text: slide?.text ?? '',
        reference: slide?.reference,
        black: ref.watch(
          projectionProvider.select((s) => s.value?.black ?? false),
        ),
        style: ref.watch(
          slide?.reference != null ? bibleStyleProvider : songStyleProvider,
        ),
        idle: idle,
      ),
    );
  }
}

/// Cosa c'è adesso sullo schermo, in due righe.
final nowProvider = Provider<(String, String)>((ref) {
  final live = ref.watch(liveProvider);
  final black = ref.watch(
    projectionProvider.select((s) => s.value?.black ?? false),
  );
  final (free, idleBlack) = ref.watch(
    settingsProvider.select((s) => (s.idle.free, s.idle.isBlack)),
  );
  return switch (live) {
    null when free => ('Niente in presentazione', 'Sul proiettore c’è Windows'),
    null when idleBlack => ('Niente in presentazione', 'Lo schermo è nero'),
    null => ('Niente in presentazione', 'Sul proiettore c’è lo sfondo'),
    _ when black => (BlockStatus.black.label, live.title),
    _ => (live.slide.label, live.title),
  };
});

/// "Poi Strofa 2", oppure che è finito.
String afterLabel(LiveContent live) => switch (live.next) {
  final next? => 'Poi ${next.label}',
  null => live.songId != null ? 'Fine del canto' : 'Fine del capitolo',
};
