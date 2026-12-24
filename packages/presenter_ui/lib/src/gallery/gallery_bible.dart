part of '../../gallery.dart';

/// La tavola dei libri con i colori dei gruppi.
class _BibleGallery extends StatefulWidget {
  const _BibleGallery({required this.onSongs});

  final VoidCallback onSongs;

  @override
  State<_BibleGallery> createState() => _BibleGalleryState();
}

class _BibleGalleryState extends State<_BibleGallery> {
  String _query = '';
  String? _hovered;
  String? _selected;

  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    return LayoutBuilder(
      builder: (context, constraints) =>
          _content(colors, _fullPanel(constraints.biggest)),
    );
  }

  Widget _content(PresenterColors colors, Rect panel) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(
          rect: panel,
          child: Panel(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  spacing: 24,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _hovered ?? 'Scegli un libro',
                            style: TextStyles.strong.copyWith(
                              fontSize: 26,
                              height: 1.2,
                            ),
                          ),
                          Text(
                            '66 libri',
                            style: TextStyles.small.copyWith(
                              color: colors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: panel.width < 600 ? 150 : 280,
                      child: SearchField(
                        hint: 'Cerca un libro',
                        height: 48,
                        onChanged: (value) =>
                            setState(() => _query = value.trim().toLowerCase()),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) => SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      clipBehavior: Clip.none,
                      child: SizedBox(
                        width: constraints.maxWidth < 860
                            ? 860
                            : constraints.maxWidth,
                        height: constraints.maxHeight,
                        child: _grid(colors),
                      ),
                    ),
                  ),
                ),
              ],
            ),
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

  Widget _grid(PresenterColors colors) => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - 12 * _gap) / 13;
      final height = (constraints.maxHeight - 44 - 6 * _gap) / 6;
      double left(int column) => column * (width + _gap);
      double top(int row) => 44 + _gap + row * (height + _gap);

      final cells = <Widget>[];
      final titles = <Widget>[];
      var number = 0;
      for (final (column, (group, books)) in _table.indexed) {
        final names = books.split(' ');
        final first = column == 0 || _table[column - 1].$1 != group;
        if (first) {
          final same = _table.where((c) => c.$1 == group);
          final tallest = same
              .map((c) => c.$2.split(' ').length)
              .reduce((a, b) => a > b ? a : b);
          titles.add(
            Positioned(
              left: left(column) + 2,
              width: width * same.length + _gap * (same.length - 1) - 4,
              bottom: constraints.maxHeight - top(6 - tallest) + _gap + 2,
              child: Text(
                group.label,
                style: TextStyles.body.copyWith(
                  fontSize: 13,
                  height: 1.2,
                  color: colors.muted,
                ),
              ),
            ),
          );
        }
        for (final (i, name) in names.indexed) {
          number++;
          final row = 6 - names.length + i;
          cells.add(
            Positioned(
              left: left(column),
              top: top(row),
              width: width,
              height: height,
              child: RiseIn(
                delay: Duration(milliseconds: 120 + column * 35 + row * 20),
                child: BookCell(
                  number: number,
                  abbreviation: name,
                  name: name,
                  group: group,
                  selected: name == _selected,
                  dimmed: !name.toLowerCase().startsWith(_query),
                  onHover: (value) =>
                      setState(() => _hovered = value ? name : null),
                  onTap: () => setState(
                    () => _selected = name == _selected ? null : name,
                  ),
                ),
              ),
            ),
          );
        }
      }
      return Stack(clipBehavior: Clip.none, children: [...titles, ...cells]);
    },
  );
}
