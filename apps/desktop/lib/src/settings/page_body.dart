import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Una pagina delle impostazioni: un riquadro per ogni cosa che si può scegliere.
class PageBody extends StatelessWidget {
  const PageBody({super.key, required this.title, required this.children});

  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Semantics(
    // Il titolo si vede già in alto.
    label: title,
    explicitChildNodes: true,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: context.shape(12, 10, 20),
      children: [
        for (final child in children)
          context.shape.isFlat || child is Text || child is Bare
              ? child
              : Panel(
                  padding: EdgeInsets.all(context.shape(20, 16)),
                  child: child,
                ),
      ],
    ),
  );
}

/// Un elemento della pagina che ha già il suo fondo, o che può non esserci: non
/// va dentro a un riquadro.
class Bare extends StatelessWidget {
  const Bare(this.child, {super.key});

  final Widget child;

  @override
  Widget build(BuildContext context) => child;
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

/// Un interruttore con il nome e una riga che dice cosa succede.
class SwitchSetting extends StatelessWidget {
  const SwitchSetting({
    super.key,
    required this.title,
    required this.detail,
    required this.value,
    required this.onChanged,
  });

  final String title;
  final String detail;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 16,
    children: [
      Expanded(
        // Il nome lo dice già l'interruttore.
        child: ExcludeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: TextStyles.medium),
              Text(
                detail,
                style: TextStyles.small.copyWith(color: context.colors.muted),
              ),
            ],
          ),
        ),
      ),
      AppSwitch(value: value, semanticLabel: title, onChanged: onChanged),
    ],
  );
}

/// Una scelta: il nome a sinistra e il comando a destra.
class Setting extends StatelessWidget {
  const Setting(this.label, this.control, {super.key, this.detail});

  final String label;

  /// Una riga che dice a cosa serve.
  final String? detail;
  final Widget control;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    runSpacing: 12,
    children: [
      if (detail case final detail?)
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(label, style: TextStyles.medium),
              Text(
                detail,
                style: TextStyles.small.copyWith(color: context.colors.muted),
              ),
            ],
          ),
        )
      else
        Text(label, style: TextStyles.medium),
      control,
    ],
  );
}

/// Più scelte sullo stesso argomento, con il nome sopra.
class SettingGroup extends StatelessWidget {
  const SettingGroup(
    this.title, {
    super.key,
    this.action,
    required this.children,
  });

  final String title;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              title,
              style: context.shape(
                TextStyles.heading.copyWith(fontWeight: FontWeight.w500),
                TextStyles.strong,
                TextStyles.medium,
              ),
            ),
          ),
          ?action,
        ],
      ),
      ...children,
    ],
  );
}

/// Colori tra cui scegliere, in fila.
class Swatches extends StatelessWidget {
  const Swatches(this.children, {super.key});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Row(mainAxisSize: MainAxisSize.min, spacing: 4, children: children);
}

/// Le tinte dei disegni, com'è sul proiettore: sempre quelle scure.
class TintSwatches extends StatelessWidget {
  const TintSwatches({super.key, required this.value, required this.onChanged});

  final Tint value;
  final ValueChanged<Tint> onChanged;

  @override
  Widget build(BuildContext context) => Swatches([
    for (final tint in Tint.values)
      SwatchButton(
        color: tint.sample,
        semanticLabel: tint.label,
        selected: tint == value,
        onTap: () => onChanged(tint),
      ),
  ]);
}
