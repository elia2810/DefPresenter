import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/metrics.dart';
import '../theme/theme.dart';
import 'app_icon.dart';
import 'icon_paths.dart';
import 'panel.dart';
import 'pressable.dart';

/// Pulsante con testo, icona o tutti e due.
class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    this.label,
    this.icon,
    this.semanticLabel,
    this.shortcut,
    this.primary = false,
    this.active,
    this.height = 48,
    this.radius = Metrics.fieldRadius,
    required this.onTap,
  }) : assert(label != null || semanticLabel != null);

  final String? label;
  final String? icon;

  /// Obbligatorio se c'è solo l'icona.
  final String? semanticLabel;

  /// Il tasto che fa la stessa cosa, scritto in piccolo.
  final String? shortcut;
  final bool primary;

  /// Per i pulsanti che restano accesi, come "Nero".
  final bool? active;
  final double height;
  final double radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      onTap: onTap,
      radius: radius,
      semanticLabel: semanticLabel,
      toggled: active,
      builder: (context, state) {
        final (background, foreground) = switch ((active ?? false, primary)) {
          (true, _) => (colors.ink, colors.panel),
          (_, true) => (colors.accent, colors.onAccent),
          _ => (state.hovered ? colors.cardHover : colors.card, colors.ink),
        };
        return AnimatedOpacity(
          duration: context.motion.fixed(Motion.color),
          opacity: onTap == null ? 0.4 : 1,
          child: AnimatedScale(
            duration: context.motion.fixed(Motion.color),
            curve: Motion.pop,
            scale: state.pressed ? 0.97 : 1,
            child: Surface(
              color: background,
              radius: radius,
              constraints: BoxConstraints(minHeight: height, minWidth: height),
              padding: EdgeInsets.symmetric(horizontal: label == null ? 0 : 18),
              child: DefaultTextStyle.merge(
                style: TextStyles.strong.copyWith(color: foreground),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 10,
                  children: [
                    if (icon != null) AppIcon(icon!, size: 22),
                    if (label != null)
                      Flexible(
                        child: Text(
                          label!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    if (shortcut != null)
                      ExcludeSemantics(
                        child: DecoratedBox(
                          decoration: BoxDecoration(
                            color: foreground.withValues(alpha: 0.13),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            child: Text(
                              shortcut!,
                              style: TextStyles.strong.copyWith(
                                fontSize: 13,
                                height: 1.2,
                                color: foreground,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

/// Pulsante basso per capitoli e piccole azioni.
class NumberButton extends StatelessWidget {
  const NumberButton({
    super.key,
    this.label,
    this.icon,
    this.semanticLabel,
    this.selected = false,
    this.raised = false,
    this.height = Metrics.touch,
    required this.onTap,
  }) : assert(label != null || semanticLabel != null);

  final String? label;
  final String? icon;
  final String? semanticLabel;
  final bool selected;

  /// Si stacca dal fondo di una scheda.
  final bool raised;
  final double height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      onTap: onTap,
      radius: Metrics.smallRadius,
      semanticLabel: semanticLabel,
      selected: selected,
      builder: (context, state) => Surface(
        color: selected
            ? colors.accent
            : state.hovered && raised
            ? Color.lerp(colors.cardHover, colors.ink, 0.1)!
            : state.hovered || raised
            ? colors.cardHover
            : colors.card,
        radius: Metrics.smallRadius,
        constraints: BoxConstraints(
          minHeight: height,
          maxHeight: height,
          minWidth: Metrics.touch,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: label == null
              ? 0
              : raised
              ? 18
              : label!.length > 3
              ? 14
              : 0,
        ),
        child: DefaultTextStyle.merge(
          style: TextStyles.medium.copyWith(
            color: selected ? colors.onAccent : colors.ink,
          ),
          child: Center(
            widthFactor: 1,
            child: icon != null
                ? AppIcon(
                    icon!,
                    size: icon == IconPaths.more ? 20 : 18,
                    strokeWidth: icon == IconPaths.more ? 3.8 : 2,
                  )
                : Text(label!),
          ),
        ),
      ),
    );
  }
}

/// Pulsante ai lati della finestra, per passare da una sezione all'altra.
class SideButton extends StatelessWidget {
  const SideButton({
    super.key,
    required this.icon,
    required this.semanticLabel,
    required this.onTap,
  });

  final String icon;
  final String semanticLabel;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Pressable(
      onTap: onTap,
      radius: Metrics.sideButtonRadius,
      semanticLabel: semanticLabel,
      builder: (context, state) => AnimatedScale(
        duration: context.motion.fixed(Motion.hover),
        curve: Motion.pop,
        scale: state.hovered ? 1.08 : 1,
        child: CustomPaint(
          painter: PanelShadow(colors.shadow, Metrics.sideButtonRadius),
          child: Surface(
            color: state.hovered ? colors.accent : colors.panel,
            radius: Metrics.sideButtonRadius,
            constraints: BoxConstraints.tight(
              const Size.square(Metrics.sideButton),
            ),
            alignment: Alignment.center,
            child: AppIcon(
              icon,
              size: 26,
              strokeWidth: 1.7,
              color: state.hovered ? colors.onAccent : colors.ink,
            ),
          ),
        ),
      ),
    );
  }
}

/// Campione tondo per scegliere tinta e colore in evidenza.
class SwatchButton extends StatelessWidget {
  const SwatchButton({
    super.key,
    required this.color,
    required this.semanticLabel,
    required this.selected,
    required this.onTap,
  });

  final Color color;
  final String semanticLabel;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    radius: 24,
    semanticLabel: semanticLabel,
    selected: selected,
    builder: (context, state) => Surface(
      color: const Color(0x00000000),
      radius: 24,
      ring: selected ? context.colors.ink : null,
      ringWidth: 3,
      constraints: BoxConstraints.tight(const Size.square(48)),
      alignment: Alignment.center,
      child: DecoratedBox(
        // Con un bordo si vede anche un colore uguale al fondo.
        decoration: BoxDecoration(
          color: color,
          shape: BoxShape.circle,
          border: Border.all(color: context.colors.ink.withValues(alpha: 0.3)),
        ),
        child: const SizedBox.square(dimension: 30),
      ),
    ),
  );
}
