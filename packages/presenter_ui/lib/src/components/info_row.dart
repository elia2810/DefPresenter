import 'package:flutter/widgets.dart';

import '../theme/metrics.dart';
import '../theme/theme.dart';

/// Una riga con un testo e ciò che si può farne, per elenchi di file, Bibbie
/// e copie.
class InfoRow extends StatelessWidget {
  const InfoRow({
    super.key,
    this.leading,
    this.title,
    this.detail,
    this.trailing = const [],
    this.stackBelow = 0,
  }) : assert(title != null || detail != null);

  final Widget? leading;
  final String? title;
  final String? detail;
  final List<Widget> trailing;

  /// Sotto questa larghezza i pulsanti vanno a capo.
  final double stackBelow;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final text = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (title != null)
          Text(title!, style: TextStyles.medium.copyWith(height: 1.35)),
        if (detail != null)
          Text(
            detail!,
            style: TextStyles.small.copyWith(height: 1.4, color: colors.muted),
          ),
      ],
    );
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.card,
        borderRadius: BorderRadius.circular(Metrics.blockRadius),
      ),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 64),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
          child: LayoutBuilder(
            builder: (context, constraints) =>
                trailing.isNotEmpty && constraints.maxWidth < stackBelow
                ? Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      text,
                      Wrap(spacing: 8, runSpacing: 8, children: trailing),
                    ],
                  )
                : Row(
                    spacing: 8,
                    children: [
                      if (leading != null)
                        Padding(
                          padding: const EdgeInsets.only(right: 4),
                          child: leading,
                        ),
                      Expanded(child: text),
                      ...trailing,
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}
