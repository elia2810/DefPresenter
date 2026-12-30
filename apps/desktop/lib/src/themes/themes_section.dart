import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../state/look.dart';
import '../state/settings.dart';
import '../state/theme_editor.dart';
import 'theme_editor_view.dart';
import 'theme_gallery.dart';

/// La scheda dei temi, da scrivania: l'elenco a sinistra e l'editor accanto.
class ThemesSection extends ConsumerWidget {
  const ThemesSection({super.key, required this.layout});

  final DesktopLayout layout;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final draft = ref.watch(themeEditorProvider);
    final themes = ref.watch(settingsProvider.select((s) => s.slideThemes));
    final editor = ref.read(themeEditorProvider.notifier);
    if (draft == null) return const SizedBox();
    final narrow = layout.narrow;
    final gallery = Panel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          DeskBar(
            title: 'Temi',
            actions: [
              if (themes.length < LookActions.mostThemes)
                NumberButton(
                  label: 'Nuovo',
                  onTap: () => editor.leave(() => editor.create(draft.theme)),
                ),
            ],
          ),
          Expanded(
            child: ListView.separated(
              scrollDirection: narrow ? Axis.horizontal : Axis.vertical,
              padding: EdgeInsets.fromLTRB(
                context.shape(10, 10, 8),
                context.shape(2, 2, 8),
                context.shape(10, 10, 8),
                10,
              ),
              itemCount: themes.length,
              separatorBuilder: (_, _) => const SizedBox.square(dimension: 8),
              itemBuilder: (context, i) => SizedBox(
                width: narrow ? 120 : null,
                child: ThemeCard(
                  theme: themes[i],
                  selected: themes[i].id == draft.theme.id,
                  onTap: () {
                    if (themes[i].id == draft.theme.id) return;
                    editor.leave(() => editor.open(themes[i]));
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    );
    final view = ThemeEditorView(
      // Aprendo un altro tema l'editor resta com'è, scheda compresa.
      draft: draft,
    );
    // L'aspetto di un canto non sta nell'elenco dei temi.
    if (draft.song != null) {
      return Stack(
        children: [Positioned.fromRect(rect: layout.themes, child: view)],
      );
    }
    return Stack(
      children: [
        Positioned.fromRect(
          rect: layout.themes,
          child: narrow
              ? Column(
                  spacing: Splitter.thicknessOf(context.shape),
                  children: [
                    SizedBox(
                      height: context.shape(182, 182, 176),
                      child: gallery,
                    ),
                    Expanded(child: view),
                  ],
                )
              : Row(
                  spacing: Splitter.thicknessOf(context.shape),
                  children: [
                    SizedBox(width: 184, child: gallery),
                    Expanded(child: view),
                  ],
                ),
        ),
      ],
    );
  }
}
