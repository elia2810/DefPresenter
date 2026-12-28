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
        idle: ref.watch(settingsProvider.select((s) => s.idle)),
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
  final idleBlack = ref.watch(settingsProvider.select((s) => s.idle.isBlack));
  return switch (live) {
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
