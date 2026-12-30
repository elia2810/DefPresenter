import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Una pagina intera con il suo titolo grande, prima di arrivare alle sezioni:
/// il collegamento, l'indirizzo e la scelta di cosa fare. Scorre se non ci sta
/// tutto, e con la tastiera aperta si alza.
class BigPage extends StatelessWidget {
  const BigPage({
    super.key,
    required this.eyebrow,
    required this.title,
    required this.text,
    this.maxWidth = 520,
    this.onBack,
    this.backLabel = 'Indietro',
    this.bottom,
    required this.children,
  });

  final String eyebrow;
  final String title;
  final String text;
  final double maxWidth;
  final VoidCallback? onBack;
  final String backLabel;

  /// Un pulsante che sta in fondo, se c'è posto.
  final Widget? bottom;
  final List<Widget> children;

  static const _padding = EdgeInsets.fromLTRB(24, 28, 24, 24);

  Widget _content(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (onBack != null)
        Padding(
          padding: const EdgeInsets.only(bottom: 18),
          child: Align(
            alignment: Alignment.centerLeft,
            child: BackPill(semanticLabel: backLabel, onTap: onBack!),
          ),
        ),
      Eyebrow(eyebrow),
      Semantics(
        header: true,
        child: Text(
          title,
          style: TextStyles.drill.copyWith(
            fontSize: 42,
            height: 46 / 42,
            letterSpacing: -1.1,
          ),
        ),
      ),
      const SizedBox(height: 8),
      Text(text, style: TextStyles.body.copyWith(color: context.colors.muted)),
      for (final child in children)
        Padding(padding: const EdgeInsets.only(top: 18), child: child),
    ],
  );

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: PageArea(
          child: Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: maxWidth),
              child: LayoutBuilder(
                builder: (context, constraints) => SingleChildScrollView(
                  padding: _padding,
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: math.max(
                        0,
                        constraints.maxHeight - _padding.vertical,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _content(context),
                        if (bottom != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 18),
                            child: bottom,
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Il pulsante tondo per tornare indietro.
class BackPill extends StatelessWidget {
  const BackPill({super.key, required this.semanticLabel, required this.onTap});

  final String semanticLabel;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => AppButton(
    icon: IconPaths.previous,
    semanticLabel: semanticLabel,
    onTap: onTap,
  );
}

/// Il titolo di una finestra, con ciò che serve sapere.
class Heading extends StatelessWidget {
  const Heading(this.eyebrow, this.title, this.text, {super.key});

  final String eyebrow;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Eyebrow(eyebrow),
      Semantics(
        header: true,
        child: Text(
          title,
          style: TextStyles.drill.copyWith(
            fontSize: 30,
            height: 36 / 30,
            letterSpacing: -0.6,
          ),
        ),
      ),
      const SizedBox(height: 6),
      Text(text, style: TextStyles.body.copyWith(color: context.colors.muted)),
    ],
  );
}

/// I pulsanti larghi del telefono.
class WideButton extends StatelessWidget {
  const WideButton({
    super.key,
    required this.label,
    this.primary = false,
    required this.onTap,
  });

  final String label;
  final bool primary;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) =>
      AppButton(label: label, primary: primary, height: 56, onTap: onTap);
}
