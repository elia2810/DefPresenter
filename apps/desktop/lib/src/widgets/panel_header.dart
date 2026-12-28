import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Titolo di un pannello, con ciò che sta sotto e il pulsante per chiudere.
class PanelHeader extends StatelessWidget {
  const PanelHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.actions = const [],
    required this.closeLabel,
    required this.onClose,
  });

  final String title;
  final Widget? subtitle;

  /// Altri pulsanti, prima di quello per chiudere.
  final List<Widget> actions;
  final String closeLabel;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) =>
      context.shape.isDesk ? _bar() : _title();

  Widget _close() => NumberButton(
    icon: IconPaths.close,
    semanticLabel: closeLabel,
    onTap: onClose,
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
    padding: const EdgeInsets.fromLTRB(24, 24, 24, 14),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: TextStyles.title),
              ),
              ?subtitle,
            ],
          ),
        ),
        Row(spacing: 8, children: [...actions, _close()]),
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
      const EdgeInsets.symmetric(horizontal: 36, vertical: 24),
      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
    ),
    child: Text(
      text,
      style: TextStyles.body.copyWith(color: context.colors.muted),
    ),
  );
}
