import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/look.dart';
import '../state/songs.dart';
import '../state/theme_editor.dart';

/// Come si può vedere un canto: come gli altri, con un altro tema, o con un
/// aspetto fatto apposta. Quest'ultimo solo da scrivania.
List<MenuAction> songLookActions(
  WidgetRef ref,
  int id, {
  required bool personalize,
}) {
  final song = ref.watch(songProvider(id)).value;
  final made = song?.look != null;
  final look = ref.read(lookProvider);
  final themes = ref.read(themeTargetProvider.notifier);
  // Un aspetto fatto apposta coprirebbe il tema: prima lo si toglie.
  final confirmation = made
      ? const Confirmation(
          title: 'Togliere l’aspetto di questo canto?',
          detail: 'Ciò che hai personalizzato si perde.',
          action: 'Togli',
        )
      : null;
  return [
    MenuAction(
      label: 'Come gli altri canti',
      checked: song != null && !made && song.ownTheme == null,
      confirmation: confirmation,
      onSelected: () => look.useUsual(id),
    ),
    MenuAction(
      label: 'Un altro tema…',
      checked: !made && song?.ownTheme != null,
      confirmation: confirmation,
      onSelected: () async {
        if (made) await look.makeForSong(id, null);
        themes.open(SongThemeTarget([id]));
      },
    ),
    if (personalize)
      MenuAction(
        label: 'Personalizza solo questo canto…',
        checked: made,
        onSelected: () async {
          final song = await ref.read(songProvider(id).future);
          if (song != null) {
            ref.read(themeEditorProvider.notifier).showSong(song);
          }
        },
      ),
  ];
}

/// Il pulsante accanto al titolo del canto: dice com'è e lo fa cambiare.
class SongLookButton extends ConsumerWidget {
  const SongLookButton(this.song, {super.key});

  final SongDetails song;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final style = ref.watch(songStyleProvider((theme: song.theme, look: null)));
    final button = song.look != null
        ? 'Aspetto solo suo'
        : 'Tema: ${style.base.name}';
    if (!context.shape.isDesk && song.look == null) {
      return AppButton(
        label: button,
        compact: true,
        height: 44,
        onTap: () => ref
            .read(themeTargetProvider.notifier)
            .open(SongThemeTarget([song.id])),
      );
    }
    return ActionMenu(
      width: context.shape(320, 260),
      alignEnd: false,
      anchor: (context, open) =>
          AppButton(label: button, compact: true, height: 44, onTap: open),
      actions: songLookActions(ref, song.id, personalize: context.shape.isDesk),
    );
  }
}
