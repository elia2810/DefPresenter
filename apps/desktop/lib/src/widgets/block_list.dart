import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import 'follow.dart';

/// Le strofe o i versetti da proiettare, uno sotto l'altro o in griglia.
///
/// Quando si va avanti o indietro, scorre da solo fino al blocco a schermo.
class BlockList extends StatefulWidget {
  const BlockList({
    super.key,
    required this.slides,
    required this.liveIndex,
    required this.black,
    required this.grid,
    required this.onTap,
  });

  final List<SlideData> slides;

  /// Il blocco in proiezione, se è uno di questi.
  final int? liveIndex;
  final bool black;
  final bool grid;
  final ValueChanged<int> onTap;

  @override
  State<BlockList> createState() => _BlockListState();
}

class _BlockListState extends State<BlockList> {
  late final List<GlobalKey> _keys = [
    for (final _ in widget.slides) GlobalKey(),
  ];

  static const _gap = 12.0;
  static const _minColumn = 260.0;

  @override
  void initState() {
    super.initState();
    if ((widget.liveIndex ?? 0) > 0) _follow(Duration.zero);
  }

  @override
  void didUpdateWidget(BlockList old) {
    super.didUpdateWidget(old);
    while (_keys.length < widget.slides.length) {
      _keys.add(GlobalKey());
    }
    if (widget.liveIndex != null && widget.liveIndex != old.liveIndex) {
      _follow(Motion.follow);
    }
  }

  void _follow(Duration duration) =>
      followBlock(this, _keys, () => widget.liveIndex, duration: duration);

  @override
  Widget build(BuildContext context) => SingleChildScrollView(
    padding: const EdgeInsets.fromLTRB(24, 6, 24, 24),
    child: LayoutBuilder(
      builder: (context, constraints) {
        final columns = widget.grid
            ? ((constraints.maxWidth + _gap) / (_minColumn + _gap))
                  .floor()
                  .clamp(1, 8)
            : 1;
        final count = widget.slides.length;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: _gap,
          children: [
            for (var start = 0; start < count; start += columns)
              if (columns == 1)
                _block(start)
              else
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: _gap,
                    children: [
                      for (var i = start; i < start + columns; i++)
                        Expanded(
                          child: i < count ? _block(i) : const SizedBox(),
                        ),
                    ],
                  ),
                ),
          ],
        );
      },
    ),
  );

  Widget _block(int index) {
    final slide = widget.slides[index];
    final live = widget.liveIndex == index;
    return RiseIn(
      key: _keys[index],
      index: index,
      delay: const Duration(milliseconds: 180),
      child: TextBlock(
        label: slide.label,
        text: slide.text,
        wide: !widget.grid,
        status: !live
            ? BlockStatus.idle
            : widget.black
            ? BlockStatus.black
            : BlockStatus.live,
        onTap: () => widget.onTap(index),
      ),
    );
  }
}
