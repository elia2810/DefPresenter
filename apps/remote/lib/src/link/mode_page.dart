import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/link.dart';
import '../state/navigation.dart';
import '../widgets/page.dart';

/// Il secondo passo: cosa fare con questo telefono.
class ModePage extends ConsumerWidget {
  const ModePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(linkProvider.select((l) => l.pc?.label ?? 'PC'));
    final mode = ref.read(modeProvider.notifier);
    final cards = [
      _ModeCard(
        title: 'Canto',
        text: 'Leggi le parole mentre canti, con la strofa dopo già pronta.',
        // Quello che serve a quasi tutti.
        usual: true,
        onTap: mode.sing,
      ),
      _ModeCard(
        title: 'Comando',
        text:
            'Scegli canti e versetti e cambi le slide da qui. Serve il codice.',
        onTap: mode.drive,
      ),
      _ModeCard(
        title: 'Specchio',
        text: 'Mostra a tutto schermo quello che c’è sulla TV.',
        onTap: mode.mirror,
      ),
    ];
    return BigPage(
      eyebrow: 'Collegato a $name',
      title: 'Cosa devi fare?',
      text: 'Puoi cambiare quando vuoi.',
      maxWidth: 900,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < 620
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 14,
                  children: [
                    for (final (i, card) in cards.indexed)
                      RiseIn(index: i, child: card),
                  ],
                )
              : IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 14,
                    children: [for (final card in cards) Expanded(child: card)],
                  ),
                ),
        ),
      ],
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.title,
    required this.text,
    this.usual = false,
    required this.onTap,
  });

  final String title;
  final String text;
  final bool usual;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = context.colors;
    final ink = usual ? colors.onLive : colors.ink;
    return Pressable(
      onTap: onTap,
      radius: Metrics.panelRadius,
      builder: (context, state) => AnimatedScale(
        duration: context.motion.fixed(Motion.color),
        scale: state.pressed ? 0.98 : 1,
        child: Surface(
          color: usual ? colors.live : colors.card,
          radius: Metrics.panelRadius,
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              Text(
                title,
                style: TextStyles.drill.copyWith(
                  fontSize: 30,
                  height: 36 / 30,
                  letterSpacing: -0.6,
                  color: ink,
                ),
              ),
              Text(
                text,
                style: TextStyles.body.copyWith(
                  color: usual ? ink : colors.muted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
