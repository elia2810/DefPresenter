import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/look.dart';
import '../state/settings.dart';
import 'page_body.dart';

/// Cosa si vede sul proiettore quando non si presenta nulla.
class IdlePage extends ConsumerWidget {
  const IdlePage({super.key});

  static const _drawings = {
    IdleKind.hills: 'Colline',
    IdleKind.stars: 'Stelle',
    IdleKind.rays: 'Raggi',
    IdleKind.arches: 'Arcate',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final idle = ref.watch(settingsProvider.select((s) => s.idle));
    final look = ref.read(lookProvider);
    void change(IdleScreen next) => ref
        .read(settingsProvider.notifier)
        .change((s) => s.copyWith(idle: next));

    Widget card(IdleKind kind, String title, String detail) {
      final shown = idle.copyWith(kind: kind);
      final video = kind == IdleKind.video;
      final needsFile =
          (video && idle.video == null) ||
          (kind == IdleKind.image && idle.image == null);
      final hasFile = video || kind == IdleKind.image;
      return OptionCard(
        compact: true,
        title: title,
        subtitle: detail,
        selected: idle.kind == kind,
        preview: ClipRRect(
          borderRadius: BorderRadius.circular(context.shape.picture),
          child: AspectRatio(
            aspectRatio: 16 / 9,
            child: needsFile
                ? ColoredBox(
                    color: context.colors.cardHover,
                    child: const Center(
                      child: AppIcon(IconPaths.add, strokeWidth: 1.8),
                    ),
                  )
                : BackdropView(shown.backdrop),
          ),
        ),
        // Se è già scelta, un altro clic la cambia.
        onTap: () => needsFile || (hasFile && idle.kind == kind)
            ? unawaited(look.pickForIdle(video: video))
            : change(shown),
      );
    }

    final drawing = idle.moving ? 'Disegno animato' : 'Disegno fermo';
    final muted = TextStyles.body.copyWith(color: context.colors.muted);
    return PageBody(
      title: 'Schermo d’attesa',
      children: [
        if (idle.free)
          Bare(
            InfoRow(
              title: 'Adesso lo schermo resta libero',
              detail:
                  'Quando non presenti si vede Windows. Questi sfondi compaiono '
                  'solo su telefoni e tablet in modalità Specchio.',
              stackBelow: 560,
              trailing: [
                AppButton(
                  label: 'Usa lo schermo d’attesa',
                  onTap: () => change(idle.copyWith(free: false)),
                ),
              ],
            ),
          )
        else
          Text(
            'Si vede quando il proiettore è acceso e non stai presentando '
            'nulla.',
            style: muted,
          ),
        CardGrid(
          minWidth: 170,
          children: [
            for (final MapEntry(key: kind, value: name) in _drawings.entries)
              card(kind, name, drawing),
            card(IdleKind.image, 'La tua immagine', 'Foto, anche GIF'),
            card(IdleKind.video, 'Il tuo video', 'MP4, senza audio'),
            card(IdleKind.black, 'Nero', 'Niente sullo schermo'),
          ],
        ),
        if (_drawings.containsKey(idle.kind)) ...[
          Setting(
            'Sfondo animato',
            AppSwitch(
              value: idle.moving,
              semanticLabel: 'Sfondo animato',
              onChanged: (v) => change(idle.copyWith(moving: v)),
            ),
          ),
          Setting(
            'Tinta',
            TintSwatches(
              value: idle.tint,
              onChanged: (v) => change(idle.copyWith(tint: v)),
            ),
          ),
        ],
        Text(
          idle.free
              ? 'Esc finisce la presentazione e si rivede Windows. N lascia lo '
                    'schermo nero.'
              : 'Esc finisce la presentazione e torna qui. N lascia lo schermo '
                    'nero.',
          style: muted,
        ),
      ],
    );
  }
}
