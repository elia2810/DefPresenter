import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'motion.dart';

/// Pagine una accanto all'altra dentro una schermata: quella attiva entra di
/// lato e le altre escono dalla loro parte.
///
/// Quelle nascoste restano vive, con la loro posizione e il loro testo.
class PageSlide extends StatelessWidget {
  const PageSlide({super.key, required this.index, required this.pages});

  final int index;
  final List<Widget> pages;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) => Stack(
      fit: StackFit.expand,
      clipBehavior: Clip.none,
      children: [
        for (final (i, page) in pages.indexed)
          TweenAnimationBuilder<double>(
            key: ValueKey(i),
            tween: Tween(end: (i - index).sign.toDouble()),
            duration: context.motion(Motion.panel),
            curve: Motion.standard,
            builder: (context, side, child) {
              final presence = (1 - side.abs()).clamp(0.0, 1.0);
              final active = i == index;
              return Visibility(
                visible: active || presence > 0,
                maintainState: true,
                child: ExcludeFocus(
                  excluding: !active,
                  child: ExcludeSemantics(
                    excluding: !active,
                    child: IgnorePointer(
                      ignoring: !active,
                      child: Transform.translate(
                        offset: Offset(side * 1.04 * constraints.maxWidth, 0),
                        child: Opacity(opacity: presence, child: child),
                      ),
                    ),
                  ),
                ),
              );
            },
            child: page,
          ),
      ],
    ),
  );
}
