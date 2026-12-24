import 'package:flutter/widgets.dart';

import '../theme/theme.dart';
import 'slide_layout.dart';

/// Una slide, uguale ovunque: proiettore, anteprime e barra in basso.
///
/// Disegna su una tela fissa 1920×1080 e la adatta allo spazio, quindi gli a
/// capo non cambiano mai. Non usa colori né scala del tema.
class SlideView extends StatelessWidget {
  const SlideView({
    super.key,
    required this.text,
    this.reference,
    this.black = false,
  });

  final String text;

  /// Per i versetti, per esempio "Giovanni 3:16". Compare in piccolo.
  final String? reference;
  final bool black;

  @override
  Widget build(BuildContext context) {
    const background = Color(0xFF000000);
    if (black || text.isEmpty) return const ColoredBox(color: background);
    final layout = SlideLayout.of(text, reference: reference);
    return ColoredBox(
      color: background,
      child: FittedBox(
        child: SizedBox.fromSize(
          size: SlideLayout.canvas,
          child: Padding(
            padding: SlideLayout.margin,
            child: Column(
              children: [
                Expanded(
                  child: Center(
                    child: Text(
                      text,
                      textAlign: TextAlign.center,
                      textScaler: TextScaler.noScaling,
                      style: SlideLayout.style(layout.fontSize),
                    ),
                  ),
                ),
                if (reference != null)
                  SizedBox(
                    height: SlideLayout.referenceHeight,
                    child: Align(
                      alignment: Alignment.bottomCenter,
                      child: Text(
                        reference!,
                        maxLines: 1,
                        textScaler: TextScaler.noScaling,
                        style: TextStyles.medium.copyWith(
                          fontSize: 40,
                          height: 1.2,
                          color: const Color(0xFFBDBDBD),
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
  }
}
