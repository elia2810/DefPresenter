import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Il posto di una sezione: un riquadro nella Completa, la pagina nella
/// Semplice, dove le schede stanno direttamente sul fondo.
class Pane extends StatelessWidget {
  const Pane({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      context.shape.isDense ? Panel(child: child) : PageArea(child: child);
}
