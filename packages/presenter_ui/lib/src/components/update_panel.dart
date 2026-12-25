import 'package:flutter/widgets.dart';

import '../motion/motion.dart';
import '../theme/metrics.dart';
import '../theme/theme.dart';
import 'buttons.dart';

/// Il contenuto della finestra di aggiornamento, a ogni passo.
class UpdatePanel extends StatelessWidget {
  const UpdatePanel({
    super.key,
    required this.title,
    required this.detail,
    this.notes = '',
    this.keeps,
    this.progress,
    this.action,
    this.onAction,
    this.dismiss,
    this.onDismiss,
  });

  final String title;
  final String detail;

  /// Cosa cambia nella versione nuova.
  final String notes;

  /// Cosa resta com'è: è la prima domanda di chi aggiorna.
  final String? keeps;

  /// Da 0 a 1.
  final double? progress;
  final String? action;
  final VoidCallback? onAction;
  final String? dismiss;
  final VoidCallback? onDismiss;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) {
        final narrow = constraints.maxWidth < 420;
        final buttons = [
          if (action != null)
            AppButton(
              label: action,
              primary: true,
              height: 54,
              onTap: onAction,
            ),
          if (dismiss != null)
            AppButton(label: dismiss, height: 54, onTap: onDismiss),
        ];
        return SingleChildScrollView(
          padding: EdgeInsets.all(narrow ? 20 : 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 18,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 4,
                children: [
                  Semantics(
                    header: true,
                    child: Text(title, style: TextStyles.title),
                  ),
                  Semantics(
                    liveRegion: progress == null,
                    child: Text(
                      detail,
                      style: TextStyles.body.copyWith(color: colors.muted),
                    ),
                  ),
                ],
              ),
              if (notes.isNotEmpty)
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: colors.card,
                    borderRadius: BorderRadius.circular(Metrics.fieldRadius),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 4,
                      children: [
                        Text('Cosa cambia', style: TextStyles.strong),
                        Text(notes),
                      ],
                    ),
                  ),
                ),
              if (keeps case final keeps?) Text(keeps),
              if (progress case final progress?) _Bar(progress),
              if (buttons.isNotEmpty)
                narrow
                    ? Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        spacing: 10,
                        children: buttons,
                      )
                    : Row(
                        spacing: 10,
                        children: [
                          for (final (i, button) in buttons.indexed)
                            if (i == 0) Expanded(child: button) else button,
                        ],
                      ),
            ],
          ),
        );
      },
    );
  }
}

class _Bar extends StatelessWidget {
  const _Bar(this.value);

  final double value;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    const radius = BorderRadius.all(Radius.circular(5));
    return Semantics(
      label: 'Scaricamento',
      value: '${(value * 100).round()}%',
      child: SizedBox(
        height: 10,
        child: DecoratedBox(
          decoration: BoxDecoration(color: colors.card, borderRadius: radius),
          child: AnimatedFractionallySizedBox(
            duration: context.motion.fixed(Motion.color),
            alignment: Alignment.centerLeft,
            widthFactor: value.clamp(0, 1),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: colors.accent,
                borderRadius: radius,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
