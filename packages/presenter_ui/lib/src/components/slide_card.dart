import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import '../theme/verse_kind.dart';
import 'pressable.dart';
import 'text_block.dart';
import 'verse_tag.dart';

/// Una slide com'è sullo schermo, con il suo nome sotto. Un clic la proietta.
class SlideCard extends StatelessWidget {
  const SlideCard({
    super.key,
    required this.label,
    required this.slide,
    this.status = BlockStatus.idle,
    this.kind,
    required this.onTap,
  });

  final String label;

  /// Di solito una `SlideView`.
  final Widget slide;
  final BlockStatus status;
  final VerseKind? kind;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    final live = status != BlockStatus.idle;
    final ink = live ? colors.onLive : colors.ink;
    return Pressable(
      onTap: onTap,
      radius: shape.card,
      selected: live,
      builder: (context, state) => Surface(
        color: live
            ? colors.live
            : state.hovered
            ? colors.cardHover
            : colors.card,
        radius: shape.card,
        ring: shape.isFlat ? (live ? colors.live : colors.line) : null,
        ringWidth: live ? 2 : 1,
        padding: EdgeInsets.all(shape(8, 5, 2)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(shape.picture),
              child: AspectRatio(
                aspectRatio: 16 / 9,
                child: ExcludeSemantics(child: slide),
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(8, shape(7, 4), 8, shape(5, 3)),
              child: Row(
                spacing: 8,
                children: [
                  if (kind != null && !live) VerseMark(kind),
                  Expanded(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyles.label.copyWith(color: ink),
                    ),
                  ),
                  if (live)
                    Flexible(
                      flex: 0,
                      child: Text(
                        status.label,
                        maxLines: 1,
                        style: TextStyles.small.copyWith(color: ink),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
