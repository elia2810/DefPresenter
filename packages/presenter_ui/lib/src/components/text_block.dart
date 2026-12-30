import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/theme.dart';
import '../theme/verse_kind.dart';
import 'live_tag.dart';
import 'pressable.dart';
import 'verse_tag.dart';

enum BlockStatus {
  idle(''),
  live('In proiezione'),
  black('Schermo nero');

  const BlockStatus(this.label);

  final String label;
}

/// Una strofa o un versetto da proiettare.
class TextBlock extends StatelessWidget {
  const TextBlock({
    super.key,
    required this.label,
    required this.text,
    this.status = BlockStatus.idle,
    this.kind,
    this.wide = true,
    required this.onTap,
  });

  final String label;
  final String text;
  final BlockStatus status;

  /// Che parte del canto è: ne prende il colore.
  final VerseKind? kind;

  /// Etichetta a sinistra del testo. Con `false` sta sopra, come nella griglia
  /// e sul telefono.
  final bool wide;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      context.shape.isFlat ? _flat(context) : _card(context);

  /// Un riquadro a filo con gli altri. A schermo si tinge appena, con il bordo:
  /// il testo resta leggibile come prima.
  Widget _flat(BuildContext context) {
    final colors = context.colors;
    final live = status != BlockStatus.idle;
    final name = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 7,
      children: [
        if (kind != null) VerseMark(kind),
        Flexible(
          child: Text(
            label,
            style: TextStyles.label.copyWith(color: colors.ink, height: 1.72),
          ),
        ),
      ],
    );
    final tag = LiveTag(status.label);
    final body = Text(
      text,
      style: TextStyles.body.copyWith(fontSize: 18, color: colors.ink),
    );
    return Pressable(
      onTap: onTap,
      radius: context.shape.block,
      selected: live,
      builder: (context, state) => Surface(
        color: live
            ? colors.liveCard
            : state.hovered
            ? colors.cardHover
            : colors.panel,
        radius: context.shape.block,
        ring: live ? colors.live : null,
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: wide
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 14,
                children: [
                  SizedBox(
                    width: 116,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 3,
                      children: [name, if (live) tag],
                    ),
                  ),
                  Expanded(child: body),
                ],
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 4,
                children: [
                  Row(
                    spacing: 8,
                    children: [
                      Flexible(child: name),
                      if (live) tag,
                    ],
                  ),
                  body,
                ],
              ),
      ),
    );
  }

  Widget _card(BuildContext context) {
    final colors = context.colors;
    final live = status != BlockStatus.idle;
    final shape = context.shape;
    final labelStyle = TextStyles.label.copyWith(
      color: live ? colors.onLive : colors.verseMark(kind),
      height: wide ? 1.72 : null,
    );
    final body = Text(
      text,
      style: TextStyles.body.copyWith(
        fontSize: shape(18, 18),
        color: live ? colors.onLive : colors.ink,
      ),
    );
    return Pressable(
      onTap: onTap,
      radius: shape.block,
      selected: live,
      builder: (context, state) => AnimatedScale(
        duration: context.motion.fixed(Motion.color),
        scale: state.pressed && !shape.isDense ? 0.98 : 1,
        child: Surface(
          color: live
              ? colors.live
              : state.hovered
              ? colors.cardHover
              : colors.card,
          radius: shape.block,
          padding: shape(
            const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
          ),
          child: wide
              ? Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 20,
                  children: [
                    SizedBox(
                      width: 104,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: 2,
                        children: [
                          Text(label, style: labelStyle),
                          if (live) Text(status.label, style: labelStyle),
                        ],
                      ),
                    ),
                    Expanded(child: body),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 10,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(child: Text(label, style: labelStyle)),
                        if (live) Text(status.label, style: labelStyle),
                      ],
                    ),
                    body,
                  ],
                ),
        ),
      ),
    );
  }
}
