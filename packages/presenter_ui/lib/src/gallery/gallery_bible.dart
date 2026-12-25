part of '../../gallery.dart';

/// La tavola della Bibbia, con capitoli, versetti e la colonna del testo.
class _BibleGallery extends StatefulWidget {
  const _BibleGallery({required this.onSongs});

  final VoidCallback onSongs;

  @override
  State<_BibleGallery> createState() => _BibleGalleryState();
}

class _BibleGalleryState extends State<_BibleGallery> {
  String _query = '';
  String _book = 'Gv';
  int _chapter = 3;
  int _verse = 5;
  int _live = 7;
  int _version = 1;

  static const _gap = 4.0;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _content(_fullPanel(constraints.biggest)),
  );

  Widget _content(Rect panel) {
    final roomy = panel.width >= 760;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(
          rect: panel,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Expanded(
                child: Panel(
                  padding: const EdgeInsets.all(14),
                  child: _tablePanel(roomy),
                ),
              ),
              if (roomy) SizedBox(width: 330, child: Panel(child: _text())),
            ],
          ),
        ),
        _Side(
          left: false,
          icon: IconPaths.music,
          label: 'Torna ai canti',
          onTap: widget.onSongs,
        ),
      ],
    );
  }

  Widget _tablePanel(bool roomy) {
    final books = [
      for (final (group, names) in _table)
        for (final name in names.split(' ')) (group, name),
    ];
    final group = books.firstWhere((b) => b.$2 == _book).$1;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: Text(
                '$_book $_chapter:$_verse',
                style: TextStyles.strong.copyWith(fontSize: 24, height: 1.2),
              ),
            ),
            SizedBox(
              width: roomy ? 240 : 150,
              child: SearchField(
                hint: 'Cerca un libro',
                height: 48,
                onChanged: (value) =>
                    setState(() => _query = value.trim().toLowerCase()),
              ),
            ),
          ],
        ),
        Expanded(
          flex: 6,
          child: _grid(11, [
            for (final (i, (group, name)) in books.indexed)
              RiseIn(
                delay: Duration(milliseconds: 80 + i ~/ 11 * 40 + i % 11 * 15),
                child: GridCell(
                  label: name,
                  name: roomy ? 'Libro $name' : null,
                  semanticLabel: name,
                  group: group,
                  shade: CellShade.book,
                  fontSize: roomy ? 20 : 15,
                  selected: name == _book,
                  dimmed: !name.toLowerCase().startsWith(_query),
                  onTap: () => setState(() => _book = name),
                ),
              ),
          ]),
        ),
        Expanded(
          flex: 5,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 10,
            children: [
              Expanded(
                child: _grid(6, [
                  for (var c = 1; c <= 21; c++)
                    GridCell(
                      label: '$c',
                      semanticLabel: 'Capitolo $c',
                      group: group,
                      shade: CellShade.chapter,
                      fontSize: 18,
                      selected: c == _chapter,
                      onTap: () => setState(() => _chapter = c),
                    ),
                ]),
              ),
              Expanded(
                child: _grid(6, [
                  for (var v = 1; v <= 22; v++)
                    GridCell(
                      label: '$v',
                      semanticLabel: 'Versetto $v',
                      group: group,
                      shade: CellShade.verse,
                      fontSize: 18,
                      selected: v == _verse,
                      live: v == _live,
                      onTap: () => setState(() => _verse = v),
                      onDoubleTap: () => setState(() => _live = v),
                    ),
                  const ArrowCell(
                    forward: false,
                    semanticLabel: 'Versetti precedenti',
                    onTap: null,
                  ),
                  ArrowCell(
                    forward: true,
                    semanticLabel: 'Versetti successivi',
                    onTap: () {},
                  ),
                ]),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// Le caselle in [columns] colonne, a riempire lo spazio.
  Widget _grid(int columns, List<Widget> cells) => Column(
    spacing: _gap,
    children: [
      for (var start = 0; start < cells.length; start += columns)
        Expanded(
          child: Row(
            spacing: _gap,
            children: [
              for (var i = start; i < start + columns; i++)
                Expanded(child: i < cells.length ? cells[i] : const SizedBox()),
            ],
          ),
        ),
    ],
  );

  Widget _text() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 8),
        child: SourceTabs(
          tabs: const [(1, 'UNO'), (2, 'DUE'), (3, 'TRE')],
          value: _version,
          options: const [
            MenuOption(value: 1, label: 'Prima Bibbia', detail: 'UNO'),
            MenuOption(value: 2, label: 'Seconda Bibbia', detail: 'DUE'),
            MenuOption(value: 3, label: 'Terza Bibbia', detail: 'TRE'),
            MenuOption(value: 4, label: 'Quarta Bibbia', detail: 'QUA'),
          ],
          onChanged: (v) => setState(() => _version = v),
          onReplace: (_, _) {},
        ),
      ),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(10, 0, 10, 14),
          children: [
            for (var v = 1; v <= 22; v++)
              VerseRow(
                number: '$v',
                text: _sample(1 + v % 2, v).replaceAll('\n', ' '),
                selected: v == _verse,
                live: v == _live,
                onTap: () => setState(() => _verse = v),
                onDoubleTap: () => setState(() => _live = v),
              ),
          ],
        ),
      ),
    ],
  );
}
