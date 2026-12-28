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
                  onTap: () => editor.create(draft.theme),
                ),
            ],
          ),
          Expanded(
            child: ListView.separated(
              scrollDirection: narrow ? Axis.horizontal : Axis.vertical,
              padding: const EdgeInsets.all(8),
              itemCount: themes.length,
              separatorBuilder: (_, _) => const SizedBox.square(dimension: 8),
              itemBuilder: (context, i) => SizedBox(
                width: narrow ? 120 : null,
                child: ThemeCard(
                  theme: themes[i],
                  selected: themes[i].id == draft.theme.id,
                  onTap: () => editor.open(themes[i]),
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
    return Stack(
      children: [
        Positioned.fromRect(
          rect: layout.themes,
          child: narrow
              ? Column(
                  spacing: Splitter.thickness,
                  children: [
                    SizedBox(height: 176, child: gallery),
                    Expanded(child: view),
                  ],
                )
              : Row(
                  spacing: Splitter.thickness,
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
