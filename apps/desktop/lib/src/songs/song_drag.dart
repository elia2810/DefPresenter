import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../text.dart';

/// I canti che si stanno trascinando, verso una categoria o in scaletta.
@immutable
class SongDrag {
  const SongDrag(this.ids);

  final List<int> ids;
}

/// Una riga che si può trascinare con il mouse.
class DraggableSong extends StatelessWidget {
  const DraggableSong({
    super.key,
    required this.ids,
    required this.title,
    this.sideways = false,
    required this.child,
  });

  final List<int> ids;
  final String title;

  /// Si comincia solo muovendosi di lato: in verticale, con il dito, si scorre
  /// l'elenco.
  final bool sideways;
  final Widget child;

  @override
  Widget build(BuildContext context) => Draggable<SongDrag>(
    data: SongDrag(ids),
    affinity: sideways ? Axis.horizontal : null,
    dragAnchorStrategy: pointerDragAnchorStrategy,
    feedback: Padding(
      // Accanto al puntatore, per non coprire dove si lascia.
      padding: const EdgeInsets.only(left: 14, top: 8),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 280),
        child: Panel(
          floating: true,
          radius: context.shape.small,
          padding: EdgeInsets.symmetric(
            horizontal: context.shape(16, 10),
            vertical: context.shape(10, 5),
          ),
          child: Text(
            ids.length == 1 ? title : countOf(ids.length, 'canto', 'canti'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyles.strong,
          ),
        ),
      ),
    ),
    child: child,
  );
}
