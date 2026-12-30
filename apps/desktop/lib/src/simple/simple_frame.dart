import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../library/import_menu.dart';
import '../state/bible.dart';
import '../state/editor.dart';
import '../state/mode.dart';
import '../state/navigation.dart';
import '../state/picks.dart';
import '../state/settings.dart';
import '../state/songs.dart';
import '../text.dart';
import '../widgets/projection_bar.dart';
import '../widgets/projection_panel.dart';

/// Vero quando ciò che si è aperto prende il posto dei nomi: un canto, la sua
/// scrittura, un capitolo dell'elenco.
final _coversNamesProvider = Provider<bool>((ref) {
  switch (ref.watch(sectionProvider)) {
    case Section.songs:
      return ref.watch(editorProvider) != null ||
          ref.watch(openSongProvider) != null &&
              ref.watch(songPicksProvider) == null;
    case Section.bible:
      return ref.watch(settingsProvider.select((s) => s.bibleAsList)) &&
          ref.watch(openChapterProvider) != null;
    case Section.settings || Section.themes:
      return false;
  }
});

/// Il guscio della Semplice: i nomi in alto, le sezioni sotto e a destra ciò che è
/// in proiezione.
class SimpleFrame extends ConsumerWidget {
  const SimpleFrame({
    super.key,
    required this.layout,
    required this.index,
    required this.sections,
    required this.toast,
  });

  final SimpleLayout layout;
  final int index;

  /// Nell'ordine di [Section].
  final List<Widget> sections;
  final Widget toast;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final section = Section.values[index];
    final covered = ref.watch(_coversNamesProvider);
    return Stack(
      fit: StackFit.expand,
      children: [
        SectionStack(index: index, sections: sections),
        Positioned.fromRect(
          rect: layout.header(settings: section == Section.settings),
          child: ExcludeFocus(
            excluding: covered,
            child: IgnorePointer(
              ignoring: covered,
              child: ExcludeSemantics(
                excluding: covered,
                child: AnimatedOpacity(
                  duration: context.motion.fixed(Motion.color),
                  opacity: covered ? 0 : 1,
                  child: _Header(section: section, below: layout.toolsBelow),
                ),
              ),
            ),
          ),
        ),
        if (layout.projection case final rect?)
          Positioned.fromRect(rect: rect, child: const ProjectionPanel())
        else
          Positioned.fromRect(
            rect: layout.projectionBar,
            child: ProjectionBar(narrow: layout.narrow),
          ),
        toast,
      ],
    );
  }
}

class _Header extends ConsumerWidget {
  const _Header({required this.section, required this.below});

  final Section section;

  /// La ricerca va sotto ai nomi.
  final bool below;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final tools = switch (section) {
      Section.songs => const _SongTools(),
      Section.bible => const _BibleTools(),
      Section.settings || Section.themes => null,
    };
    final names = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Eyebrow(_eyebrow(ref)),
        TitleStrip<Section>(
          titles: const {
            Section.songs: 'Canti',
            Section.bible: 'Bibbia',
            Section.settings: 'Impostazioni',
          },
          value: section,
          onChanged: ref.read(sectionProvider.notifier).goTo,
        ),
      ],
    );
    return PageArea(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            spacing: 16,
            children: [
              Expanded(child: names),
              if (section == Section.settings)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: AppButton(
                    label: 'Passa a Completa',
                    height: Metrics.touch,
                    onTap: () => ref
                        .read(modeQuestionProvider.notifier)
                        .ask(AppMode.full),
                  ),
                )
              else if (tools != null && !below)
                Padding(
                  padding: const EdgeInsets.only(bottom: 4),
                  child: SizedBox(width: 264, child: tools),
                ),
            ],
          ),
          if (section == Section.settings)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: TitleStrip<SettingsPage>(
                second: true,
                titles: {
                  for (final page in SettingsPage.of(AppMode.simple))
                    page: page.label,
                },
                value: ref.watch(settingsPageProvider).inMode(AppMode.simple),
                onChanged: ref.read(settingsPageProvider.notifier).open,
              ),
            )
          else if (tools != null && below)
            Padding(padding: const EdgeInsets.only(top: 12), child: tools),
        ],
      ),
    );
  }

  String _eyebrow(WidgetRef ref) => switch (section) {
    Section.songs => switch (ref.watch(songCountProvider).value) {
      null || 0 => 'DefPresenter',
      final count => countOf(count, 'canto', 'canti'),
    },
    Section.bible =>
      ref.watch(selectedSlideProvider)?.reference ??
          ref.watch(shownDetailsProvider)?.title ??
          'Bibbia',
    Section.settings || Section.themes => 'Modalità Semplice',
  };
}

class _SongTools extends ConsumerWidget {
  const _SongTools();

  @override
  Widget build(BuildContext context, WidgetRef ref) => Row(
    spacing: 8,
    children: [
      Expanded(
        child: SearchField(
          hint: 'Titolo o parole',
          focusNode: ref.watch(searchFocusProvider(Section.songs)),
          onChanged: ref.read(songQueryProvider.notifier).set,
        ),
      ),
      AddSongMenu(
        anchor: (context, open) => AppButton(
          icon: IconPaths.add,
          semanticLabel: 'Aggiungi un canto',
          primary: true,
          onTap: open,
        ),
      ),
    ],
  );
}

class _BibleTools extends ConsumerWidget {
  const _BibleTools();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SearchField(
    hint: 'Cerca un libro',
    focusNode: ref.watch(searchFocusProvider(Section.bible)),
    onChanged: ref.read(bookQueryProvider.notifier).set,
  );
}
