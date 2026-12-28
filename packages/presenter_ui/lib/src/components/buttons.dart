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
    this.compact = false,
    this.active,
    this.height,
    this.radius,
    required this.onTap,
  }) : assert(label != null || semanticLabel != null);

  final String? label;
  final String? icon;

  /// Obbligatorio se c'è solo l'icona.
  final String? semanticLabel;

  /// Il tasto che fa la stessa cosa, scritto in piccolo.
  final String? shortcut;
  final bool primary;

  /// Più stretto, per quando sono tanti in fila.
  final bool compact;

  /// Per i pulsanti che restano accesi, come "Nero".
  final bool? active;

  /// Solo per l'aspetto classico: da scrivania sono tutti uguali.
  final double? height;
  final double? radius;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    final height = shape(this.height ?? 48, shape.control);
    final radius = shape(this.radius ?? shape.field, shape.field);
    final desk = shape.isDesk;
    return Pressable(
      onTap: onTap,
      radius: radius,
      semanticLabel: semanticLabel,
      toggled: active,
      builder: (context, state) {
        final (background, foreground) = switch ((active ?? false, primary)) {
          (true, _) => (colors.ink, colors.panel),
          (_, true) => (colors.accent, colors.onAccent),
          _ when desk => (
            state.hovered ? colors.line : colors.cardHover,
            colors.ink,
          ),
          _ => (state.hovered ? colors.cardHover : colors.card, colors.ink),
        };
        return AnimatedOpacity(
          duration: context.motion.fixed(Motion.color),
          opacity: onTap == null ? 0.4 : 1,
          child: AnimatedScale(
            duration: context.motion.fixed(Motion.color),
            curve: Motion.pop,
            scale: state.pressed && !desk ? 0.97 : 1,
            child: Surface(
              color: background,
              radius: radius,
              ring: desk && !primary ? colors.line : null,
              ringWidth: shape(2, 1),
              constraints: BoxConstraints(minHeight: height, minWidth: height),
              padding: EdgeInsets.symmetric(
                horizontal: label == null
                    ? 0
                    : shape(compact ? 11 : 18, compact ? 8 : 11),
              ),
              child: DefaultTextStyle.merge(
                style: shape(
                  TextStyles.strong,
                  TextStyles.body,
                ).copyWith(color: foreground),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: shape(10, 6),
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
                            color: foreground.withValues(alpha: shape(0.13, 0)),
                            borderRadius: BorderRadius.circular(7),
                          ),
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: shape(8, 0),
                              vertical: 3,
                            ),
                            child: Text(
                              shortcut!,
                              style: TextStyles.strong.copyWith(
                                fontSize: 13,
                                height: 1.2,
                                fontWeight: shape(null, FontWeight.w400),
                                color: foreground.withValues(
                                  alpha: shape(1, 0.65),
                                ),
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
    this.height,
    required this.onTap,
  }) : assert(label != null || semanticLabel != null);

  final String? label;
  final String? icon;
  final String? semanticLabel;
  final bool selected;

  /// Si stacca dal fondo di una scheda.
  final bool raised;

  /// Solo per l'aspetto classico.
  final double? height;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final shape = context.shape;
    final height = shape(this.height ?? shape.control, shape.control);
    // Da scrivania le icone stanno senza fondo finché non ci si passa sopra.
    final bare = shape.isDesk && label == null && !selected;
    return Pressable(
      onTap: onTap,
      radius: shape.small,
      semanticLabel: semanticLabel,
      selected: selected,
      builder: (context, state) => Surface(
        color: selected
            ? colors.accent
            : bare
            ? colors.cardHover.withValues(alpha: state.hovered ? 1 : 0)
            : shape.isDesk
            ? (state.hovered ? colors.line : colors.cardHover)
            : state.hovered && raised
            ? Color.lerp(colors.cardHover, colors.ink, 0.1)!
            : state.hovered || raised
            ? colors.cardHover
            : colors.card,
        radius: shape.small,
        ring: shape.isDesk && !bare && !selected ? colors.line : null,
        ringWidth: shape(2, 1),
        constraints: BoxConstraints(
          minHeight: height,
          maxHeight: height,
          minWidth: shape.control,
        ),
        padding: EdgeInsets.symmetric(
          horizontal: label == null
              ? 0
              : raised
              ? shape(18, 11)
              : label!.length > 3
              ? shape(14, 11)
              : 0,
        ),
        child: DefaultTextStyle.merge(
          style: shape(
            TextStyles.medium,
            TextStyles.body,
          ).copyWith(color: selected ? colors.onAccent : colors.ink),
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

/// Campione per scegliere tinta e colore in evidenza.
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
    radius: context.shape(24, 3),
    semanticLabel: semanticLabel,
    selected: selected,
    builder: (context, state) => Surface(
      color: const Color(0x00000000),
      radius: context.shape(24, 3),
      ring: selected ? context.colors.ink : null,
      ringWidth: context.shape(3, 2),
      constraints: BoxConstraints.tight(Size.square(context.shape(48, 28))),
      alignment: Alignment.center,
      child: DecoratedBox(
        // Con un bordo si vede anche un colore uguale al fondo.
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(context.shape(15, 1)),
          border: Border.all(color: context.colors.ink.withValues(alpha: 0.3)),
        ),
        child: SizedBox.square(dimension: context.shape(30, 18)),
      ),
    ),
  );
}
