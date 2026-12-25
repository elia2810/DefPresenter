import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Un pannello al centro dello schermo, che scorre se non ci sta tutto. Con la
/// tastiera aperta si alza.
class CenterPanel extends StatelessWidget {
  const CenterPanel({
    super.key,
    required this.title,
    required this.text,
    this.maxWidth = 420,
    this.spacing = 16,
    required this.children,
  });

  final String title;
  final String text;
  final double maxWidth;
  final double spacing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: EdgeInsets.fromLTRB(
        16,
        16,
        16,
        16 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: GrowIn(
            child: Panel(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 24, 20, 20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: spacing,
                  children: [
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Heading(title, text),
                    ),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class Heading extends StatelessWidget {
  const Heading(this.title, this.text, {super.key});

  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Semantics(header: true, child: Text(title, style: TextStyles.title)),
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
  Widget build(BuildContext context) => AppButton(
    label: label,
    primary: primary,
    height: 52,
    radius: Metrics.blockRadius,
    onTap: onTap,
  );
}
