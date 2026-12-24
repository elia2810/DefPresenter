import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/bible.dart';

/// Il nome della Bibbia attiva. Con più di una, apre la scelta.
class VersionMenu extends ConsumerWidget {
  const VersionMenu({super.key, this.small = false});

  /// Sotto al titolo di un capitolo.
  final bool small;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(activeBibleProvider).value;
    final bibles = ref.watch(biblesProvider).value ?? const [];
    if (active == null) return const SizedBox();
    if (bibles.length < 2) {
      return Padding(
        padding: small
            ? const EdgeInsets.only(top: 4)
            : const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          active.name,
          style: TextStyles.small.copyWith(color: context.colors.muted),
        ),
      );
    }
    final menu = MenuButton<int>(
      label: active.name,
      small: small,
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
    return small
        ? Transform.translate(offset: const Offset(-12, 0), child: menu)
        : menu;
  }
}
