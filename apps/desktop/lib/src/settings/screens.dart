import '../engine/engine.dart';
import '../state/output.dart';
import '../state/projector.dart';

/// Cosa impedisce di proiettare su uno schermo, e come rimediare.
(String, String)? screenNotice(Output output, ProjectorState? projector) {
  if (projector == null) return null;
  final name = output.screenName;
  final window = projector.windowOf(output.id);
  return switch (window.status) {
    ProjectorStatus.disconnected => (
      name.isEmpty
          ? 'Lo schermo scelto non è collegato'
          : '$name non è collegato',
      'Appena lo ricolleghi le slide tornano lì.',
    ),
    ProjectorStatus.onControlScreen => (
      'Sullo schermo scelto c’è la regia',
      'Sposta questa finestra su un altro schermo, oppure scegline un altro.',
    ),
    ProjectorStatus.failed => (
      'Il proiettore non si apre',
      window.problem ?? '',
    ),
    _ when projector.screens.length < 2 => (
      'C’è un solo schermo',
      'Collega il proiettore. Se è già acceso, premi Windows + P e scegli '
          '«Estendi».',
    ),
    _ => null,
  };
}
