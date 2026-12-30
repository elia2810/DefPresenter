import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Titolo di un pannello, con ciò che sta sotto e il pulsante per chiudere.
class PanelHeader extends StatelessWidget {
  const PanelHeader({
    super.key,
    this.eyebrow = '',
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.closeLabel,
    required this.onClose,
  });

  /// Una riga piccola sopra al titolo.
  final String eyebrow;
  final String title;
  final Widget? subtitle;

  /// Altri pulsanti, prima di quello per chiudere.
  final List<Widget> actions;
  final String closeLabel;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) => switch (context.shape.look) {
    AppLook.simple => _drill(),
    AppLook.metro => _title(),
    AppLook.desk => _bar(),
  };

  Widget _close() => NumberButton(
    icon: IconPaths.close,
    semanticLabel: closeLabel,
    onTap: onClose,
  );

  Widget _name(TextStyle style) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (eyebrow.isNotEmpty) Eyebrow(eyebrow),
      Semantics(
        header: true,
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: style,
        ),
      ),
    ],
  );

  Widget _bar() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      DeskBar(title: title, actions: [...actions, _close()]),
      if (subtitle != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 2, 12, 4),
          child: Align(alignment: Alignment.centerLeft, child: subtitle),
        ),
    ],
  );

  Widget _title() => Padding(
    padding: const EdgeInsets.fromLTRB(18, 12, 10, 10),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _name(
                TextStyles.drill.copyWith(letterSpacing: -0.4, height: 1.25),
              ),
            ),
            ...actions,
            _close(),
          ],
        ),
        ?subtitle,
      ],
    ),
  );

  /// Prende il posto dei nomi in alto, con la freccia per tornare indietro.
  Widget _drill() => Padding(
    padding: const EdgeInsets.only(bottom: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          spacing: 16,
          children: [
            Padding(
              padding: const EdgeInsets.only(bottom: 3),
              child: AppButton(
                icon: IconPaths.previous,
                semanticLabel: closeLabel,
                height: Metrics.touch,
                onTap: onClose,
              ),
            ),
            Expanded(child: _name(TextStyles.drill)),
            ...actions,
          ],
        ),
        ?subtitle,
      ],
    ),
  );
}

/// Una frase al centro di un pannello senza contenuto.
class EmptyMessage extends StatelessWidget {
  const EmptyMessage(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    // Allineata al testo delle righe di un elenco.
    padding: context.shape(
      const EdgeInsets.symmetric(horizontal: 4, vertical: 16),
      const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    child: Text(
      text,
      style: TextStyles.body.copyWith(color: context.colors.muted),
    ),
  );
}
