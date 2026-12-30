import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/categories.dart';
import '../state/look.dart';
import '../state/settings.dart';
import '../text.dart';

/// Chi usa un tema: "Canti, Natale, 2 canti".
final themeUseProvider = Provider.family<String, String>((ref, id) {
  final (songs, bible) = ref.watch(
    settingsProvider.select((s) => (s.songTheme == id, s.bibleTheme == id)),
  );
  final categories =
      ref.watch(categoriesProvider).value ?? const <CategoryItem>[];
  final own = ref.watch(themeUsesProvider).value?[id] ?? 0;
  final uses = [
    if (songs) 'Canti',
    if (bible) 'Bibbia',
    for (final category in categories)
      if (category.theme == id) category.name,
    if (own > 0) countOf(own, 'canto', 'canti'),
  ];
  return uses.isEmpty ? 'Non usato' : uses.join(', ');
});

/// Un tema con la sua anteprima e chi lo usa.
class ThemeCard extends ConsumerWidget {
  const ThemeCard({
    super.key,
    required this.theme,
    this.title,
    this.subtitle,
    required this.selected,
    required this.onTap,
  });

  final SlideTheme theme;

  /// Al posto del nome e di chi lo usa. Vuoto per non dire nulla.
  final String? title;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) => OptionCard(
    compact: true,
    title: title ?? (theme.name.isEmpty ? 'Senza nome' : theme.name),
    subtitle: switch (subtitle) {
      '' => null,
      final subtitle => subtitle ?? ref.watch(themeUseProvider(theme.id)),
    },
    selected: selected,
    preview: ThemePreview.of(theme),
    onTap: onTap,
  );
}

class ThemePreview extends StatelessWidget {
  const ThemePreview(this.child, {super.key});

  /// Com'è [content] con questo tema. Dove è trasparente c'è una scacchiera.
  ThemePreview.of(
    SlideTheme theme, {
    super.key,
    SlideContent content = SlideContent.sample,
  }) : child = theme.background == SlideBackground.none
           ? ClearGround(
               child: SlideView(content, theme: theme, transparent: true),
             )
           : SlideView(content, theme: theme);

  final Widget child;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: BorderRadius.circular(context.shape.small),
    child: AspectRatio(aspectRatio: 16 / 9, child: child),
  );
}
