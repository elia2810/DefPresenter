import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Una pagina delle impostazioni: il titolo e ciò che si può scegliere.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 20,
    children: [
      Semantics(header: true, child: Text(title, style: TextStyles.heading)),
      ...children,
    ],
  );
}

/// Schede affiancate, quante ne entrano, tutte larghe uguali.
class CardGrid extends StatelessWidget {
  const CardGrid({super.key, required this.minWidth, required this.children});

  final double minWidth;
  final List<Widget> children;

  static const _gap = 12.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = math.max(
        1,
        ((constraints.maxWidth + _gap) / (minWidth + _gap)).floor(),
      );
      final width = (constraints.maxWidth - _gap * (columns - 1)) / columns;
      return Wrap(
        spacing: _gap,
        runSpacing: _gap,
        children: [
          for (final child in children)
            SizedBox(width: width - 0.01, child: child),
        ],
      );
    },
  );
}
