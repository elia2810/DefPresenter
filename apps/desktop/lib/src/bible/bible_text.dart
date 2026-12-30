import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/bible.dart';
import '../state/projection.dart';
import '../state/versions.dart';
import '../widgets/follow.dart';

/// La colonna accanto alla tavola: le versioni e il testo del capitolo.
class BibleText extends ConsumerWidget {
  const BibleText({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chapter = ref.watch(shownDetailsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: context.shape(
            const EdgeInsets.fromLTRB(14, 14, 14, 8),
            const EdgeInsets.fromLTRB(10, 10, 10, 6),
            const EdgeInsets.all(6),
          ),
          child: const _Versions(),
        ),
        if (chapter != null)
          Expanded(
            child: _Verses(
              key: ValueKey((chapter.bookId, chapter.number)),
              chapter: chapter,
            ),
          ),
      ],
    );
  }
}

class _Versions extends ConsumerWidget {
  const _Versions();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tabs = ref.watch(versionTabsProvider);
    final bibles = ref.watch(biblesProvider).value ?? const <BibleItem>[];
    final active = ref.watch(activeBibleProvider).value;
    if (tabs.isEmpty || active == null) return const SizedBox();
    return SourceTabs<int>(
      tabs: [for (final b in tabs) (b.id, shortName(b))],
      value: active.id,
      onChanged: ref.read(versionsProvider).open,
      onReplace: ref.read(versionsProvider).replace,
      options: [
        // Se si vedono già tutte non c'è niente da scegliere.
        if (bibles.length > tabs.length)
          for (final bible in bibles)
            MenuOption(
              value: bible.id,
              label: bible.name,
              detail: [
                if (bible.abbreviation.isNotEmpty) bible.abbreviation,
                '${bible.bookCount} libri',
              ].join(', '),
            ),
      ],
    );
  }
}

/// I versetti, uno sotto l'altro. Scorre da solo fino a quello scelto o in
/// proiezione.
class _Verses extends ConsumerStatefulWidget {
  const _Verses({super.key, required this.chapter});

  final ChapterDetails chapter;

  @override
  ConsumerState<_Verses> createState() => _VersesState();
}

class _VersesState extends ConsumerState<_Verses> {
  late final _keys = [for (final _ in widget.chapter.slides) GlobalKey()];

  int? get _focus {
    final live = ref.read(liveProvider);
    return live.isIn(widget.chapter)
        ? live!.index
        : ref.read(selectedVerseProvider);
  }

  @override
  void initState() {
    super.initState();
    if ((_focus ?? 0) > 0) followBlock(this, _keys, () => _focus);
  }

  @override
  Widget build(BuildContext context) {
    final chapter = widget.chapter;
    final selected = ref.watch(selectedVerseProvider);
    final live = ref.watch(liveProvider);
    final liveIndex = live.isIn(chapter) ? live!.index : null;
    void follow() =>
        followBlock(this, _keys, () => _focus, duration: Motion.follow);
    ref
      ..listen(selectedVerseProvider, (_, _) => follow())
      ..listen(liveProvider, (_, _) => follow());
    return SingleChildScrollView(
      padding: context.shape(
        const EdgeInsets.fromLTRB(10, 0, 10, 14),
        const EdgeInsets.fromLTRB(6, 0, 6, 10),
        EdgeInsets.zero,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: context.shape(2, 0),
        children: [
          for (final (i, slide) in chapter.slides.indexed)
            VerseRow(
              key: _keys[i],
              number: verseNumber(slide),
              text: slide.text,
              selected: i == selected,
              live: i == liveIndex,
              onTap: () => ref.read(selectedVerseProvider.notifier).select(i),
              onDoubleTap: () =>
                  ref.read(projectionCommandsProvider).showVerse(chapter, i),
            ),
        ],
      ),
    );
  }
}
