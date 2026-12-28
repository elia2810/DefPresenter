import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'buttons.dart';
import 'icon_paths.dart';
import 'panel.dart';

/// Un avviso in basso, che non interrompe ciò che si sta facendo.
class Toast extends StatelessWidget {
  const Toast({
    super.key,
    required this.title,
    this.detail,
    this.action,
    this.onAction,
    this.onClose,
  });

  final String title;
  final String? detail;
  final String? action;
  final VoidCallback? onAction;

  /// Con `null` non si può chiudere: sparisce da solo.
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final radius = context.shape.popover;
    return CustomPaint(
      painter: PanelShadow(colors.shadow, radius),
      foregroundPainter: context.shape.isDesk
          ? PanelBorder(colors.line, radius)
          : null,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: colors.cardHover,
          borderRadius: BorderRadius.circular(radius),
        ),
        child: DefaultTextStyle.merge(
          style: TextStyles.body.copyWith(color: colors.ink),
          child: Padding(
            padding: context.shape(
              const EdgeInsets.fromLTRB(20, 12, 12, 12),
              const EdgeInsets.fromLTRB(14, 8, 8, 8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 14,
              children: [
                Flexible(
                  child: Semantics(
                    // Il lettore di schermo lo annuncia, separato dai pulsanti.
                    container: true,
                    liveRegion: true,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyles.strong.copyWith(height: 1.35),
                        ),
                        if (detail != null)
                          Text(
                            detail!,
                            style: TextStyles.small.copyWith(
                              height: 1.35,
                              color: colors.muted,
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (action != null) AppButton(label: action, onTap: onAction),
                if (onClose != null)
                  NumberButton(
                    icon: IconPaths.close,
                    semanticLabel: 'Chiudi l’avviso',
                    onTap: onClose,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
