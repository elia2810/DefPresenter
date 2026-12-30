import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/theme.dart';
import 'app_icon.dart';
import 'icon_paths.dart';
import 'pressable.dart';

/// Il pulsante per andare avanti: dice anche dove si arriva.
class NextButton extends StatelessWidget {
  const NextButton({
    super.key,
    required this.title,
    required this.detail,
    this.compact = false,
    this.height = 60,
    this.radius,
    this.large = false,
    required this.onTap,
  });

  /// "Avanti", o perché non si può.
  final String title;

  /// La slide che arriva, per esempio "Strofa 2".
  final String detail;

  /// Solo la freccia.
  final bool compact;
  final double height;
  final double? radius;

  /// Scritte più grandi, per il telefono.
  final bool large;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    final radius = shape(this.radius ?? height / 2, shape.field);
    return AnimatedOpacity(
      duration: context.motion.fixed(Motion.color),
      opacity: onTap == null ? 0.4 : 1,
      child: Pressable(
        onTap: onTap,
        radius: radius,
        semanticLabel: '$title, $detail',
        builder: (context, state) => AnimatedScale(
          duration: context.motion.fixed(Motion.color),
          curve: Motion.pop,
          scale: state.pressed && !shape.isDense ? 0.97 : 1,
          child: Surface(
            color: colors.live,
            radius: radius,
            padding: EdgeInsets.symmetric(
              horizontal: shape(compact ? 10 : 26, 8),
            ),
            constraints: BoxConstraints(
              minHeight: shape(height, 38, shape.control),
            ),
            child: DefaultTextStyle.merge(
              style: TextStyle(color: colors.onLive),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                spacing: 8,
                children: [
                  if (!compact && shape.isDense)
                    Flexible(
                      child: Text(
                        detail,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: shape(null, TextStyles.strong, TextStyles.body),
                      ),
                    )
                  else if (!compact)
                    Expanded(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyles.strong.copyWith(
                              fontSize: large ? 20 : 18,
                              height: 1.25,
                            ),
                          ),
                          Text(
                            detail,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyles.body.copyWith(
                              fontSize: large ? 16 : 14,
                              height: 1.25,
                            ),
                          ),
                        ],
                      ),
                    ),
                  AppIcon(
                    IconPaths.next,
                    size: large ? 26 : 24,
                    strokeWidth: 2.2,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
