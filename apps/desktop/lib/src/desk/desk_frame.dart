import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../layout.dart';
import '../settings/outputs_page.dart';
import '../state/editor.dart';
import '../state/mode.dart';
import '../state/navigation.dart';
import '../state/output.dart';
import '../state/projection.dart';
import '../state/projector.dart';
import '../state/remote.dart';
import '../state/settings.dart';
import '../state/songs.dart';
import '../state/theme_editor.dart';
import '../text.dart';
import '../widgets/live_preview.dart';
import '../widgets/projection_bar.dart';
import '../widgets/projection_panel.dart';

/// Il guscio della Completa: i nomi delle sezioni in cima, o le schede se i
/// riquadri sono a filo, e la riga di stato in fondo.
class DeskFrame extends ConsumerStatefulWidget {
  const DeskFrame({
    super.key,
    required this.sections,
    required this.index,
    required this.toast,
  });

  /// Nell'ordine di [Section].
  final List<Widget> Function(DesktopLayout layout) sections;
  final int index;
  final Widget Function(double bottom) toast;

  @override
  ConsumerState<DeskFrame> createState() => _DeskFrameState();
}

class _DeskFrameState extends ConsumerState<DeskFrame> {
  static const _names = {
    Section.songs: 'Canti',
    Section.bible: 'Bibbia',
    Section.themes: 'Temi',
    Section.settings: 'Impostazioni',
  };

  /// Le larghezze mentre si trascina una fessura: si salvano solo alla fine.
  DeskColumns? _dragged;

  void _drag(
    DeskLayout layout, {
    double list = 0,
    double side = 0,
    double categories = 0,
  }) => setState(
    () => _dragged = layout.columns.drag(
      list: list,
      side: side,
      categories: categories,
    ),
  );

  void _save() {
    final columns = _dragged;
    if (columns == null) return;
    ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(deskColumns: columns));
    setState(() => _dragged = null);
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final flat = context.shape.isFlat;
      final layout = DeskLayout(
        constraints.biggest,
        _dragged ?? ref.watch(settingsProvider.select((s) => s.deskColumns)),
        flat: flat,
      );
      final section = Section.values[widget.index];
      final list = switch (section) {
        Section.songs => ref.watch(songCountProvider).value != 0,
        Section.bible => ref.watch(
          settingsProvider.select((s) => s.bibleAsList),
        ),
        Section.settings || Section.themes => false,
      };
      final themes = section == Section.themes;
      // L'aspetto di un canto si modifica dal canto.
      final shown =
          themes &&
              ref.watch(themeEditorProvider.select((d) => d?.song != null))
          ? Section.songs
          : section;
      final songs = section == Section.songs;
      final splitters = songs ? layout.forSongs : layout;
      final page = ref.watch(settingsPageProvider).inMode(AppMode.full);
      final chapter =
          section == Section.bible &&
          !ref.watch(settingsProvider.select((s) => s.bibleAsList));
      return ColoredBox(
        color: context.colors.page,
        child: Stack(
          fit: StackFit.expand,
          children: [
            SectionStack(
              index: widget.index,
              sections: widget.sections(layout),
            ),
            if (flat)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: DeskTabs(
                  tabs: _names,
                  value: shown,
                  onChanged: ref.read(sectionProvider.notifier).goTo,
                ),
              )
            else ...[
              Positioned(
                left: 24,
                right: 24,
                top: DeskLayout.namesTop,
                child: TitleStrip<Section>(
                  titles: _names,
                  value: shown,
                  onChanged: ref.read(sectionProvider.notifier).goTo,
                ),
              ),
              if (section == Section.settings)
                Positioned(
                  left: 24,
                  right: 24,
                  top: DeskLayout.namesTop + DeskLayout.names + 2,
                  child: TitleStrip<SettingsPage>(
                    second: true,
                    titles: {
                      for (final page in SettingsPage.of(AppMode.full))
                        page: page.label,
                    },
                    value: page,
                    onChanged: ref.read(settingsPageProvider.notifier).open,
                  ),
                ),
            ],
            // L'editor dei temi prende tutto il posto: lo schermo si comanda dalla
            // riga in fondo e con i tasti.
            if (themes)
              const SizedBox()
            else if (layout.projection case final rect?) ...[
              Positioned.fromRect(rect: rect, child: const ProjectionPanel()),
              // Sotto c'è già il testo del capitolo, la scaletta o le slide che si
              // scrivono.
              if (!chapter &&
                  (!songs || !list && ref.watch(editorProvider) == null))
                Positioned.fromRect(
                  rect: layout.under!,
                  child:
                      section == Section.settings &&
                          page == SettingsPage.outputs
                      ? const OutputsNow()
                      : const Panel(child: _Keys()),
                ),
              if (splitters.categoriesSplitter case final rect? when list)
                Positioned.fromRect(
                  rect: rect,
                  child: Splitter(
                    semanticLabel: 'Larghezza delle categorie',
                    onDrag: (dx) => _drag(layout, categories: dx),
                    onEnd: _save,
                  ),
                ),
              if (list)
                Positioned.fromRect(
                  rect: splitters.listSplitter,
                  child: Splitter(
                    semanticLabel: 'Larghezza dell’elenco',
                    onDrag: (dx) => _drag(layout, list: dx),
                    onEnd: _save,
                  ),
                ),
              Positioned.fromRect(
                rect: layout.sideSplitter,
                child: Splitter(
                  semanticLabel: 'Larghezza dell’anteprima',
                  onDrag: (dx) => _drag(layout, side: -dx),
                  onEnd: _save,
                ),
              ),
            ] else
              Positioned.fromRect(
                rect: layout.projectionBar,
                child: const ProjectionBar(narrow: false),
              ),
            const Positioned(left: 0, right: 0, bottom: 0, child: _Status()),
            widget.toast(layout.toastBottom),
          ],
        ),
      );
    },
  );
}

/// I tasti, per chi li sta ancora imparando.
class _Keys extends StatelessWidget {
  const _Keys();

  static const _all = [
    ('Avanti', '→  ↓  Spazio'),
    ('Indietro', '←  ↑'),
    ('Schermo nero', 'N'),
    ('Togli dallo schermo', 'Esc'),
    ('Cerca', 'Ctrl+F'),
    ('Modifica il canto aperto', 'F2'),
    ('Scegli più canti', 'Ctrl  Maiusc'),
    ('Sposta in scaletta', 'Alt+↑  ↓'),
    ('Canti, Bibbia, Temi, Impostazioni', 'Ctrl+1  2  3  4'),
  ];

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      const DeskBar(title: 'Tasti'),
      Expanded(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          children: [
            for (final (what, key) in _all)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: Text(
                        what,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    Text(
                      key,
                      style: TextStyles.small.copyWith(
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    ],
  );
}

class _Status extends ConsumerWidget {
  const _Status();

  /// Dove si vedono le slide: il nome dello schermo se è uno solo, altrimenti
  /// quanti sono, e se qualcosa non va.
  static String _outputs(AppSettings settings, ProjectorState? projector) {
    final windows = projector?.outputs ?? const <OutputState>[];
    for (final window in windows) {
      final name = windows.length == 1
          ? 'Il proiettore'
          : settings.output(window.id).name;
      switch (window.status) {
        case ProjectorStatus.opening:
          return '$name si apre';
        case ProjectorStatus.disconnected:
          return windows.length == 1
              ? 'Proiettore scollegato'
              : '$name: schermo scollegato';
        case ProjectorStatus.onControlScreen || ProjectorStatus.failed:
          return '$name non si apre';
        case ProjectorStatus.off || ProjectorStatus.showing:
          break;
      }
    }
    final drawn = settings.moreOutputs.where((o) => o.kind.isDrawn && o.on);
    final pages = drawn.length;
    final on = windows.length + pages;
    if (on > 1) return '$on output accesi';
    if (pages == 1) {
      return drawn.single.kind == OutputKind.ndi
          ? 'NDI acceso'
          : 'Pagina web accesa';
    }
    if (windows.isEmpty) return 'Proiettore spento';
    final name = settings.output(windows.single.id).screenName;
    return name.isEmpty ? 'Proiettore acceso' : name;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final live = ref.watch(liveProvider);
    final (title, detail) = ref.watch(nowProvider);
    final settings = ref.watch(settingsProvider);
    final projector = ref.watch(projectorProvider).value;
    final remote = ref.watch(remoteProvider).value;
    final devices = remote?.devices.where((d) => d.connected).length ?? 0;
    return DeskStatus(
      live: live != null,
      main: live == null ? title : 'In proiezione: $title, $detail',
      // Dove manca il riquadro della proiezione si deve poter togliere tutto.
      action: live != null && ref.watch(sectionProvider) == Section.themes
          ? Pressable(
              onTap: ref.read(projectionCommandsProvider).clear,
              radius: context.shape.small,
              semanticLabel: 'Togli dallo schermo',
              builder: (context, state) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8),
                child: Text(
                  'Togli',
                  style: TextStyles.label.copyWith(
                    color: state.hovered
                        ? context.colors.ink
                        : context.colors.live,
                  ),
                ),
              ),
            )
          : null,
      trailing: Pressable(
        onTap: () =>
            ref.read(modeQuestionProvider.notifier).ask(AppMode.simple),
        radius: context.shape.small,
        builder: (context, state) => Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Text(
            'Passa a Semplice',
            style: TextStyles.label.copyWith(
              color: state.hovered ? context.colors.ink : context.colors.muted,
            ),
          ),
        ),
      ),
      details: [
        _outputs(settings, projector),
        if (settings.remoteOn)
          countOf(devices, 'dispositivo collegato', 'dispositivi collegati'),
      ],
    );
  }
}
