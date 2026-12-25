import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'cell_pages.dart';

/// I numeri dei capitoli o dei versetti. Quando non ci stanno tutti compaiono
/// le freccette, sempre in fondo a destra: così non cambiano mai posto e due
/// clic veloci non finiscono su un numero.
class NumberGrid extends StatefulWidget {
  const NumberGrid({
    super.key,
    required this.count,
    required this.focus,
    required this.name,
    this.leastColumns = 5,
    required this.cell,
  });

  final int count;

  /// Il numero da tenere in vista, se c'è.
  final int? focus;

  /// "Capitoli" o "Versetti", per i lettori di schermo.
  final String name;
  final int leastColumns;
  final Widget Function(int index, double fontSize) cell;

  @override
  State<NumberGrid> createState() => _NumberGridState();
}

class _NumberGridState extends State<NumberGrid> {
  /// La pagina scelta con le freccette. `null` se segue [NumberGrid.focus].
  int? _page;
  int? _perPage;

  @override
  void didUpdateWidget(NumberGrid old) {
    super.didUpdateWidget(old);
    if (old.focus != widget.focus || old.count != widget.count) _page = null;
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final pages = CellPages.of(
        widget.count,
        constraints.biggest,
        leastColumns: widget.leastColumns,
      );
      // In una finestra di un'altra misura le pagine sono diverse.
      if (_perPage != pages.perPage) _page = null;
      _perPage = pages.perPage;
      final page = (_page ?? pages.pageOf(widget.focus ?? 0)).clamp(
        0,
        pages.pages - 1,
      );
      final (from, to) = pages.range(page);
      final last = pages.columns * pages.rows - 1;

      Widget at(int position) {
        if (pages.paged && position >= last - 1) {
          final forward = position == last;
          final target = forward ? page + 1 : page - 1;
          final possible = target >= 0 && target < pages.pages;
          return ArrowCell(
            forward: forward,
            semanticLabel:
                '${widget.name} ${forward ? 'successivi' : 'precedenti'}',
            onTap: possible ? () => setState(() => _page = target) : null,
          );
        }
        final index = from + position;
        return index < to
            ? widget.cell(index, pages.fontSize)
            : const SizedBox();
      }

      return CellGrid(columns: pages.columns, rows: pages.rows, at: at);
    },
  );
}

/// Righe e colonne di caselle tutte uguali, a riempire lo spazio.
class CellGrid extends StatelessWidget {
  const CellGrid({
    super.key,
    required this.columns,
    required this.rows,
    required this.at,
  });

  final int columns;
  final int rows;
  final Widget Function(int position) at;

  @override
  Widget build(BuildContext context) => Column(
    spacing: CellPages.gap,
    children: [
      for (var r = 0; r < rows; r++)
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: CellPages.gap,
            children: [
              for (var c = 0; c < columns; c++)
                Expanded(child: at(r * columns + c)),
            ],
          ),
        ),
    ],
  );
}
