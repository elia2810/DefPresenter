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
    this.slideStyle,
    required this.onTap,
  });

  final List<SlideData> slides;

  /// Il blocco in proiezione, se è uno di questi.
  final int? liveIndex;
  final bool black;
  final bool grid;

  /// Se c'è, i blocchi si vedono come slide con questo stile.
  final SlideStyle? slideStyle;
  final ValueChanged<int> onTap;

  @override
  State<BlockList> createState() => _BlockListState();
}

class _BlockListState extends State<BlockList> {
  late final List<GlobalKey> _keys = [
    for (final _ in widget.slides) GlobalKey(),
  ];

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
  Widget build(BuildContext context) {
    final shape = context.shape;
    final slides = widget.slideStyle != null;
    // Da scrivania i testi stanno a filo, con il fondo che fa da riga.
    final flush = shape.isDesk && !slides;
    final gap = flush ? 1.0 : shape(12.0, 10.0);
    final minColumn = slides ? 200.0 : 260.0;
    return SingleChildScrollView(
      padding: flush
          ? EdgeInsets.zero
          : shape(
              const EdgeInsets.fromLTRB(24, 6, 24, 24),
              const EdgeInsets.all(10),
            ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = widget.grid || slides
              ? ((constraints.maxWidth + gap) / (minColumn + gap))
                    .floor()
                    .clamp(1, 8)
              : 1;
          final count = widget.slides.length;
          final blocks = Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              for (var start = 0; start < count; start += columns)
                if (columns == 1)
                  _block(start)
                else
                  IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: gap,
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
          return flush
              ? ColoredBox(
                  color: context.colors.sky,
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 1),
                    child: blocks,
                  ),
                )
              : blocks;
        },
      ),
    );
  }

  Widget _block(int index) {
    final slide = widget.slides[index];
    final live = widget.liveIndex == index;
    final status = !live
        ? BlockStatus.idle
        : widget.black
        ? BlockStatus.black
        : BlockStatus.live;
    return RiseIn(
      key: _keys[index],
      index: index,
      delay: const Duration(milliseconds: 180),
      child: widget.slideStyle == null
          ? TextBlock(
              label: slide.label,
              text: slide.text,
              kind: VerseKind.of(slide.label),
              wide: !widget.grid,
              status: status,
              onTap: () => widget.onTap(index),
            )
          : SlideCard(
              label: slide.label,
              kind: VerseKind.of(slide.label),
              status: status,
              slide: SlideView(
                text: slide.text,
                reference: slide.reference,
                style: widget.slideStyle!,
              ),
              onTap: () => widget.onTap(index),
            ),
    );
  }
}
