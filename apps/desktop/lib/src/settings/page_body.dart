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
