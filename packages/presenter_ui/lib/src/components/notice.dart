import 'package:flutter/widgets.dart';

import '../theme/theme.dart';

/// Un problema da risolvere, spiegato dove serve e con cosa fare.
class Notice extends StatelessWidget {
  const Notice({
    super.key,
    required this.title,
    required this.detail,
    this.actions = const [],
  });

  final String title;
  final String detail;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return Semantics(
      container: true,
      liveRegion: true,
      explicitChildNodes: true,
      child: Container(
        padding: EdgeInsets.all(context.shape(16, 12)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(context.shape.card),
          border: Border.all(
            color: colors.highlight,
            width: context.shape(2, 1),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: TextStyles.strong),
                Text(
                  detail,
                  style: TextStyles.small.copyWith(color: colors.muted),
                ),
              ],
            ),
            if (actions.isNotEmpty)
              Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ),
      ),
    );
  }
}
