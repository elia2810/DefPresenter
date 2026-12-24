import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../engine/engine.dart';
import '../state/bible.dart';
import '../state/importer.dart';
import '../state/library.dart';
import '../state/songs.dart';
import '../text.dart';
import 'page_body.dart';

/// Bibbie e canti presenti, importazione e copia di sicurezza.
class LibraryPage extends ConsumerWidget {
  const LibraryPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final importer = ref.read(importerProvider.notifier);
    final library = ref.read(libraryProvider);
    final bibles = ref.watch(biblesProvider).value ?? const <BibleItem>[];
    final active = ref.watch(activeBibleProvider).value?.id;
    final songs = ref.watch(songCountProvider).value ?? 0;
    return PageBody(
      title: 'Libreria',
      children: [
        _Group(
          'Bibbie',
          action: AppButton(
            label: 'Importa una Bibbia',
            onTap: importer.pickBible,
          ),
          children: [
            if (bibles.isEmpty)
              const InfoRow(
                title: 'Ancora nessuna Bibbia',
                detail: 'Zefania, OSIS, OpenSong, Beblia, USFX',
              ),
            for (final bible in bibles)
              _BibleRow(bible, active: bible.id == active),
          ],
        ),
        _Group(
          'Canti',
          children: [
            InfoRow(
              title: songs == 0
                  ? 'Ancora nessun canto'
                  : countOf(songs, 'canto', 'canti'),
              detail: 'TXT, OpenLyrics, OpenSong, ChordPro',
              stackBelow: 460,
              trailing: [
                NumberButton(
                  label: 'Importa file',
                  raised: true,
                  onTap: importer.pickSongs,
                ),
                NumberButton(
                  label: 'Importa cartella',
                  raised: true,
                  onTap: importer.pickFolder,
                ),
              ],
            ),
          ],
        ),
        _Group(
          'Copia di sicurezza',
          children: [
            InfoRow(
              detail:
                  'Canti, Bibbie e impostazioni in un solo file, anche per '
                  'passare a un altro PC',
              stackBelow: 460,
              trailing: [
                NumberButton(
                  label: 'Salva una copia',
                  raised: true,
                  onTap: library.saveCopy,
                ),
                ConfirmButton(
                  confirmation: const Confirmation(
                    title: 'Sostituire tutta la libreria?',
                    detail:
                        'Canti, Bibbie e impostazioni di adesso lasciano il '
                        'posto a quelli della copia. Non si può annullare.',
                    action: 'Scegli la copia',
                  ),
                  onConfirmed: library.restoreCopy,
                  anchor: (context, open) => NumberButton(
                    label: 'Ripristina',
                    raised: true,
                    onTap: open,
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group(this.title, {this.action, required this.children});

  final String title;
  final Widget? action;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 8,
    children: [
      Row(
        spacing: 12,
        children: [
          Expanded(child: Text(title, style: TextStyles.medium)),
          ?action,
        ],
      ),
      ...children,
    ],
  );
}

class _BibleRow extends ConsumerWidget {
  const _BibleRow(this.bible, {required this.active});

  final BibleItem bible;
  final bool active;

  @override
  Widget build(BuildContext context, WidgetRef ref) => InfoRow(
    title: bible.name,
    detail: [
      if (bible.abbreviation.isNotEmpty) bible.abbreviation,
      if (bible.language.isNotEmpty) languageName(bible.language),
      countOf(bible.bookCount, 'libro', 'libri'),
    ].join(', '),
    trailing: [
      NumberButton(
        label: active ? 'In uso' : 'Usa',
        semanticLabel: active ? '${bible.name}, in uso' : 'Usa ${bible.name}',
        selected: active,
        raised: true,
        onTap: () =>
            ref.read(openChapterProvider.notifier).changeBible(bible.id),
      ),
      ConfirmButton(
        confirmation: Confirmation(
          title: 'Rimuovere ${bible.name}?',
          detail: 'Per riaverla dovrai importarla di nuovo.',
          action: 'Rimuovi',
        ),
        onConfirmed: () => ref.read(libraryProvider).deleteBible(bible.id),
        anchor: (context, open) => NumberButton(
          icon: IconPaths.close,
          semanticLabel: 'Rimuovi ${bible.name}',
          onTap: open,
        ),
      ),
    ],
  );
}
