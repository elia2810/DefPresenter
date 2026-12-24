part of '../../gallery.dart';

/// Elenco che si sposta di lato e blocchi, come nella schermata dei canti.
class _SongsGallery extends StatefulWidget {
  const _SongsGallery({required this.onBible, required this.onSettings});

  final VoidCallback onBible;
  final VoidCallback onSettings;

  @override
  State<_SongsGallery> createState() => _SongsGalleryState();
}

class _SongsGalleryState extends State<_SongsGallery> {
  _Song? _open = _songs.first;
  (_Song, int)? _live = (_songs.first, 0);
  bool _black = false;
  bool _grid = false;
  String _query = '';

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final size = constraints.biggest;
      final height = size.height;
      final open = _open;
      final narrow = size.width < _narrowWidth;
      final list = narrow
          ? _fullPanel(size)
          : open == null
          ? Rect.fromLTWH(size.width / 2 - 280, 56, 560, height - 112)
          : Rect.fromLTWH(92, 28, 320, height - 56);
      final side = narrow
          ? _fullPanel(size)
          : Rect.fromLTRB(428, 28, size.width - 92, height - 28);
      return Stack(
        clipBehavior: Clip.none,
        children: [
          MovingPanel(
            rect: list,
            visible: !narrow || open == null,
            hiddenOffset: const Offset(-60, 0),
            child: GrowIn(child: Panel(child: _list())),
          ),
          MovingPanel(
            rect: side,
            visible: open != null,
            hiddenOffset: const Offset(70, 0),
            child: Panel(child: _blocks(open ?? _songs.first, narrow: narrow)),
          ),
          _Side(
            left: true,
            icon: IconPaths.bible,
            label: 'Apri la Bibbia',
            onTap: widget.onBible,
          ),
          _Side(
            left: false,
            icon: IconPaths.settings,
            label: 'Apri le impostazioni',
            onTap: widget.onSettings,
          ),
        ],
      );
    },
  );

  Widget _list() {
    final songs = _songs
        .where((s) => s.title.toLowerCase().contains(_query))
        .toList();
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 12),
          child: Row(
            spacing: 8,
            children: [
              Expanded(
                child: SearchField(
                  hint: 'Titolo o parole',
                  onChanged: (value) =>
                      setState(() => _query = value.trim().toLowerCase()),
                ),
              ),
              AppButton(
                icon: IconPaths.add,
                semanticLabel: 'Aggiungi un canto',
                height: 52,
                onTap: () {},
              ),
            ],
          ),
        ),
        Expanded(
          child: ListView.separated(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
            itemCount: songs.length,
            separatorBuilder: (_, _) => const SizedBox(height: 4),
            itemBuilder: (context, i) => RiseIn(
              index: i,
              child: ListRow(
                title: songs[i].title,
                subtitle: songs[i].author,
                selected: songs[i] == _open,
                live: songs[i] == _live?.$1,
                onTap: () => setState(() => _open = songs[i]),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _blocks(_Song song, {required bool narrow}) {
    final colors = context.colors;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 14),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(song.title, style: TextStyles.title),
                    Text(
                      song.author,
                      style: TextStyles.small.copyWith(color: colors.muted),
                    ),
                  ],
                ),
              ),
              if (!narrow)
                NumberButton(
                  label: _grid ? 'Verticale' : 'Griglia',
                  onTap: () => setState(() => _grid = !_grid),
                ),
              NumberButton(
                label: 'Nero',
                selected: _black,
                onTap: () => setState(() => _black = !_black),
              ),
              NumberButton(
                icon: IconPaths.close,
                semanticLabel: 'Chiudi il canto',
                onTap: () => setState(() => _open = null),
              ),
            ],
          ),
        ),
        Expanded(
          child: SingleChildScrollView(
            key: ValueKey(song),
            padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final columns = _grid && !narrow
                    ? ((constraints.maxWidth + 12) / 272).floor().clamp(1, 6)
                    : 1;
                final width =
                    (constraints.maxWidth - 12 * (columns - 1)) / columns;
                return Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final (i, (label, count, from)) in song.blocks.indexed)
                      SizedBox(
                        width: width,
                        child: RiseIn(
                          index: i,
                          delay: const Duration(milliseconds: 180),
                          child: _block(
                            song,
                            i,
                            label,
                            _sample(count, from),
                            wide: !_grid && !narrow,
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ),
      ],
    );
  }

  Widget _block(
    _Song song,
    int index,
    String label,
    String text, {
    required bool wide,
  }) {
    final live = _live == (song, index);
    return TextBlock(
      label: label,
      text: text,
      wide: wide,
      status: !live
          ? BlockStatus.idle
          : _black
          ? BlockStatus.black
          : BlockStatus.live,
      onTap: () => setState(() {
        _live = live ? null : (song, index);
        _black = false;
      }),
    );
  }
}
