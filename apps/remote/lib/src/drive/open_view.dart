import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/drive.dart';
import '../state/link.dart';
import '../widgets/page.dart';

/// Il canto o il capitolo aperto, con i blocchi da proiettare.
class OpenView extends ConsumerStatefulWidget {
  const OpenView({super.key});

  @override
  ConsumerState<OpenView> createState() => _OpenViewState();
}

class _OpenViewState extends ConsumerState<OpenView> {
  /// Resta visibile mentre la pagina esce.
  OpenItem? _item;

  @override
  Widget build(BuildContext context) {
    final item = _item = ref.watch(openItemProvider) ?? _item;
    if (item == null) return const _Nothing();
    final phone = FormFactor.of(context).isPhone;
    final (title, subtitle) = switch (item) {
      OpenSong(:final title, :final author) => (title, author),
      OpenChapter(:final book, :final number) => (
        '${book.name} $number',
        ref.watch(bibleNameProvider).value ?? '',
      ),
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: Row(
            spacing: 14,
            children: [
              if (phone)
                BackPill(
                  semanticLabel: 'Torna all’elenco',
                  onTap: ref.read(openItemProvider.notifier).close,
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (subtitle.isNotEmpty) Eyebrow(subtitle),
                    Semantics(
                      header: true,
                      child: Text(
                        title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyles.drill.copyWith(
                          fontSize: 30,
                          height: 36 / 30,
                          letterSpacing: -0.7,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        if (item is OpenChapter && item.book.chapters.length > 1)
          _Chapters(key: ValueKey(item.book.id), item),
        Expanded(child: _Blocks(key: ValueKey(item), item)),
      ],
    );
  }
}

/// Sul tablet, finché non si sceglie nulla.
class _Nothing extends StatelessWidget {
  const _Nothing();

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Text(
        'Scegli un canto o un libro.',
        textAlign: TextAlign.center,
        style: TextStyles.body.copyWith(color: context.colors.muted),
      ),
    ),
  );
}

/// I capitoli in fila, con quello aperto sempre in vista.
class _Chapters extends ConsumerStatefulWidget {
  const _Chapters(this.item, {super.key});

  final OpenChapter item;

  @override
  ConsumerState<_Chapters> createState() => _ChaptersState();
}

class _ChaptersState extends ConsumerState<_Chapters> {
  static const _width = 48.0;
  static const _gap = 6.0;
  static const _side = 0.0;

  ScrollController? _scroll;

  double _offset(double viewport) {
    final index = widget.item.book.chapters.indexOf(widget.item.number);
    final center = _side + index * (_width + _gap) + _width / 2;
    final count = widget.item.book.chapters.length;
    final all = 2 * _side + count * (_width + _gap) - _gap;
    return (center - viewport / 2).clamp(
      0.0,
      (all - viewport).clamp(0.0, double.infinity),
    );
  }

  @override
  void didUpdateWidget(_Chapters old) {
    super.didUpdateWidget(old);
    final scroll = _scroll;
    if (old.item.number != widget.item.number &&
        scroll != null &&
        scroll.hasClients) {
      scroll.animateTo(
        _offset(scroll.position.viewportDimension),
        duration: context.motion.fixed(Motion.follow),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _scroll?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final scroll = _scroll ??= ScrollController(
        initialScrollOffset: _offset(constraints.maxWidth),
      );
      final book = widget.item.book;
      return SizedBox(
        height: 56,
        child: ListView.separated(
          controller: scroll,
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.only(bottom: 12),
          itemCount: book.chapters.length,
          separatorBuilder: (_, _) => const SizedBox(width: _gap),
          itemBuilder: (context, i) => SizedBox(
            width: _width,
            child: NumberButton(
              label: '${book.chapters[i]}',
              semanticLabel: 'Capitolo ${book.chapters[i]}',
              selected: book.chapters[i] == widget.item.number,
              onTap: () => ref
                  .read(openItemProvider.notifier)
                  .open(OpenChapter(book, book.chapters[i])),
            ),
          ),
        ),
      );
    },
  );
}

class _Blocks extends ConsumerStatefulWidget {
  const _Blocks(this.item, {super.key});

  final OpenItem item;

  @override
  ConsumerState<_Blocks> createState() => _BlocksState();
}

class _BlocksState extends ConsumerState<_Blocks> {
  final _keys = <GlobalKey>[];
  int? _followed;

  /// Porta in vista il blocco a schermo quando si va avanti o indietro.
  void _follow(int? index) {
    if (index == null || index == _followed) {
      _followed = index;
      return;
    }
    final first = _followed == null;
    _followed = index;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = index < _keys.length ? _keys[index].currentContext : null;
      if (!mounted || target == null) return;
      Scrollable.ensureVisible(
        target,
        alignment: 0.2,
        duration: first ? Duration.zero : context.motion.fixed(Motion.follow),
        curve: Curves.easeOutCubic,
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final found = ref.watch(openSlidesProvider(item));
    // Se intanto è caduto il collegamento resta ciò che c'era.
    if (found.error case RequestFailed(reason: ErrorCode.notFound)) {
      return const _Gone('Sul PC non c’è più.');
    }
    final slides = found.value;
    if (slides == null) return const SizedBox();
    if (slides.isEmpty) return const _Gone('Questo canto non ha testo.');
    final (live, black) = ref.watch(
      linkProvider.select((l) => (l.live?.live, l.live?.black ?? false)),
    );
    final index = live?.indexIn(item, slides);
    _follow(index);
    while (_keys.length < slides.length) {
      _keys.add(GlobalKey());
    }
    final commands = ref.read(commandsProvider);
    return SingleChildScrollView(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          for (final (i, slide) in slides.indexed)
            RiseIn(
              key: _keys[i],
              index: i,
              delay: const Duration(milliseconds: 120),
              child: TextBlock(
                label: slide.label,
                text: slide.text,
                kind: item is OpenSong ? VerseKind.of(slide.label) : null,
                wide: false,
                status: i != index
                    ? BlockStatus.idle
                    : black
                    ? BlockStatus.black
                    : BlockStatus.live,
                // Toccare ciò che è a schermo lo toglie, come sul PC.
                onTap: () =>
                    i == index ? commands.clear() : commands.show(item, i),
              ),
            ),
        ],
      ),
    );
  }
}

class _Gone extends StatelessWidget {
  const _Gone(this.text);

  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.all(30),
    child: Text(
      text,
      style: TextStyles.body.copyWith(color: context.colors.muted),
    ),
  );
}
