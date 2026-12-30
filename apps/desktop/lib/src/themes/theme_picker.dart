import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../settings/page_body.dart';
import '../state/categories.dart';
import '../state/look.dart';
import '../state/mode.dart';
import '../state/outputs.dart';
import '../state/settings.dart';
import '../state/songs.dart';
import '../state/theme_editor.dart';
import '../text.dart';
import 'theme_gallery.dart';

/// La finestra per dare un tema a un canto o a una categoria. Vale subito.
class ThemePicker extends ConsumerWidget {
  const ThemePicker({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final target = ref.watch(themeTargetProvider);
    if (target == null) return const SizedBox();
    final close = ref.read(themeTargetProvider.notifier).close;
    return ModalLayer(
      label: 'Scegli il tema',
      maxWidth: 860,
      onDismiss: close,
      child: _Choices(target: target, close: close),
    );
  }
}

class _Choices extends ConsumerWidget {
  const _Choices({required this.target, required this.close});

  final ThemeTarget target;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final categories =
        ref.watch(categoriesProvider).value ?? const <CategoryItem>[];
    final look = ref.read(lookProvider);

    /// Il tema scelto, quello che vale senza, e da dove viene.
    final (
      String title,
      String detail,
      String? chosen,
      String? usual,
      String? usualName,
      void Function(String?) choose,
    ) = switch (target) {
      SongThemeTarget(:final songs) => () {
        final song = songs.length == 1
            ? ref.watch(songProvider(songs.single)).value
            : null;
        final own = song?.categories ?? const <int>[];
        final from = categories
            .where((c) => own.contains(c.id) && c.theme != null)
            .firstOrNull;
        return (
          song == null
              ? 'Tema di ${countOf(songs.length, 'canto', 'canti')}'
              : 'Tema di «${song.title}»',
          songs.length == 1
              ? 'Vale solo per questo canto.'
              : 'Vale solo per questi canti.',
          song?.ownTheme,
          from?.theme,
          from != null ? 'Come «${from.name}»' : 'Come gli altri canti',
          (String? id) => song != null && id == null
              ? look.useUsual(song.id)
              : look.useForSong(songs, id),
        );
      }(),
      CategoryThemeTarget(:final id) => () {
        final category = categories.where((c) => c.id == id).firstOrNull;
        return (
          'Tema di «${category?.name ?? ''}»',
          'Vale per i canti della categoria che non ne hanno uno loro.',
          category?.theme,
          null,
          'Come gli altri canti',
          (String? theme) => look.useForCategory(id, theme),
        );
      }(),
      OutputThemeTarget(:final output, :final bible) => () {
        // Un telefono appena collegato non è ancora tra quelli salvati.
        final now =
            settings.outputs.where((o) => o.id == output.id).firstOrNull ??
            output;
        final chosen = bible ? now.bible : now.songs;
        return (
          'Tema ${bible ? 'della Bibbia' : 'dei canti'} su ${output.name}',
          bible
              ? 'Vale per i versetti che si vedono lì.'
              : 'Vale per i canti che non hanno un aspetto loro.',
          themeOf(settings, chosen, bible: bible).id,
          null,
          null,
          (String? theme) => ref
              .read(outputActionsProvider)
              .save(
                bible ? now.copyWith(bible: theme) : now.copyWith(songs: theme),
              ),
        );
      }(),
    };
    final base = themeOf(settings, usual);
    // Un tema che non c'è più vale come se non fosse stato scelto.
    final known = settings.slideThemes.any((t) => t.id == chosen);
    final current = known ? themeOf(settings, chosen) : base;
    final edge = context.shape(24.0, 14.0);
    final full = context.shape.look.mode == AppMode.full;
    // Un aspetto fatto apposta in Completa: qui lo si vede e basta.
    final made = switch (target) {
      SongThemeTarget(songs: [final id]) =>
        ref.watch(songProvider(id)).value?.look == null
            ? null
            : ref.watch(songProvider(id)).value,
      _ => null,
    };
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(edge, edge, edge, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyles.title,
              ),
              Text(
                detail,
                style: TextStyles.small.copyWith(color: context.colors.muted),
              ),
            ],
          ),
        ),
        if (made != null)
          Padding(
            padding: EdgeInsets.fromLTRB(edge, 0, edge, 12),
            child: _Made(made, close: close),
          ),
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: edge, vertical: 2),
            child: CardGrid(
              minWidth: 160,
              children: [
                if (usualName != null)
                  ThemeCard(
                    theme: base,
                    title: usualName,
                    subtitle: base.name,
                    selected: !known && made == null,
                    onTap: () => choose(null),
                  ),
                for (final theme in settings.slideThemes)
                  ThemeCard(
                    theme: theme,
                    selected: theme.id == chosen && made == null,
                    onTap: () => choose(theme.id),
                  ),
              ],
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(edge, 14, edge, edge),
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            spacing: 10,
            runSpacing: 10,
            children: [
              if (full && made == null)
                AppButton(
                  label: 'Modifica questo tema',
                  onTap: () {
                    close();
                    ref.read(themeEditorProvider.notifier).show(current);
                  },
                ),
              AppButton(label: 'Fatto', primary: true, onTap: close),
            ],
          ),
        ),
      ],
    );
  }
}

/// Il canto ha un aspetto fatto apposta, che si cambia solo in Completa.
class _Made extends ConsumerWidget {
  const _Made(this.song, {required this.close});

  final SongDetails song;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(
      songStyleProvider((theme: song.theme, look: song.look)),
    );
    final full = context.shape.look.mode == AppMode.full;
    return InfoRow(
      leading: SizedBox(
        width: 120,
        child: ThemePreview.of(style.of(song.slides.firstOrNull?.text ?? '')),
      ),
      title: 'Ha un aspetto tutto suo',
      detail: 'Se scegli un tema qui sotto, prende il suo posto.',
      stackBelow: 520,
      trailing: [
        NumberButton(
          label: full ? 'Cambialo' : 'Cambialo in Completa',
          raised: true,
          onTap: () {
            // Chiudendo questa finestra `ref` non vale più.
            final editor = ref.read(themeEditorProvider.notifier);
            ref
                .read(modeQuestionProvider.notifier)
                .ask(AppMode.full, then: () => editor.showSong(song));
            close();
          },
        ),
      ],
    );
  }
}
