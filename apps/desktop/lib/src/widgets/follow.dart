import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Scorre fino al blocco indicato da [index], quando il disegno è pronto.
///
/// Se lui e quello dopo si vedono già per intero non si muove nulla: spostarli
/// sotto al mouse darebbe solo fastidio.
void followBlock(
  State state,
  List<GlobalKey> keys,
  int? Function() index, {
  Duration duration = Duration.zero,
}) {
  WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!state.mounted) return;
    final i = index();
    if (i == null || i >= keys.length) return;
    final target = keys[i].currentContext;
    if (target == null || _inView(keys, i)) return;
    Scrollable.ensureVisible(
      target,
      // Resta in vista anche ciò che viene prima.
      alignment: 0.25,
      duration: state.context.motion.fixed(duration),
      curve: Curves.easeOutCubic,
    );
  });
}

bool _inView(List<GlobalKey> keys, int index) {
  final position = Scrollable.of(keys[index].currentContext!).position;
  double reveal(int i, double alignment) {
    final box = keys[i].currentContext!.findRenderObject()!;
    return RenderAbstractViewport.of(box)
        .getOffsetToReveal(box, alignment)
        .offset;
  }

  // Dopo una modifica i blocchi possono essere meno delle chiavi.
  final hasNext =
      index + 1 < keys.length && keys[index + 1].currentContext != null;
  final last = hasNext ? index + 1 : index;
  return position.pixels <= reveal(index, 0) &&
      position.pixels >= reveal(last, 1);
}
