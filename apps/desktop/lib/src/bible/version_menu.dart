import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/bible.dart';

/// Il nome della Bibbia attiva, sotto al titolo di un capitolo. Con più di una,
/// apre la scelta.
class VersionMenu extends ConsumerWidget {
  const VersionMenu({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeBibleProvider).value;
    final bibles = ref.watch(biblesProvider).value ?? const [];
    if (active == null) return const SizedBox();
    if (bibles.length < 2) {
      return Padding(
        padding: const EdgeInsets.only(top: 4),
        child: Text(
          active.name,
          style: TextStyles.small.copyWith(color: context.colors.muted),
        ),
      );
    }
    final menu = MenuButton<int>(
      label: active.name,
      small: true,
      value: active.id,
      onSelected: ref.read(openChapterProvider.notifier).changeBible,
      options: [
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
    // Il testo si allinea al titolo, non il bordo del pulsante.
    return Transform.translate(offset: const Offset(-12, 0), child: menu);
  }
}
