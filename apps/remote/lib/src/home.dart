import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'drive/drive_view.dart';
import 'layout.dart';
import 'mirror/mirror_view.dart';
import 'settings/options_view.dart';
import 'sing/sing_view.dart';
import 'state/drive.dart';
import 'state/link.dart';
import 'state/navigation.dart';

/// Le sezioni con i nomi in alto. Lo Specchio può prendere tutto lo schermo.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = FormFactor.of(context);
    final phase = ref.watch(linkProvider.select((l) => l.phase));
    final section = ref.watch(sectionProvider);
    if (section == Section.mirror && isMirrorFull(context, ref)) {
      return const MirrorView();
    }
    // Aperto un canto, sul telefono il suo nome prende il posto delle sezioni.
    final opened =
        form.isPhone &&
        section == Section.drive &&
        ref.watch(openItemProvider) != null;
    final sides = EdgeInsets.symmetric(horizontal: form.side);
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(
          top: form.top,
          // La tastiera della ricerca non deve coprire i risultati.
          bottom: form.bottom + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: PageArea(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: form.gap,
            children: [
              if (!opened) Padding(padding: sides, child: _Names(form)),
              if (phase == LinkPhase.lost)
                Padding(
                  padding: sides,
                  child: const RiseIn(child: _Lost()),
                ),
              Expanded(
                child: SectionStack(
                  index: section.index,
                  sections: const [
                    SingView(),
                    DriveView(),
                    MirrorPage(),
                    OptionsView(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Names extends ConsumerWidget {
  const _Names(this.form);

  final FormFactor form;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final link = ref.watch(linkProvider);
    final section = ref.watch(sectionProvider);
    final pc = link.pc?.label ?? 'PC';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Eyebrow(
          !link.connected
              ? 'Non collegato'
              : section == Section.sing
              ? link.live?.live?.title ?? pc
              : pc,
        ),
        TitleStrip<Section>(
          slides: form.isPhone,
          titles: {for (final s in Section.values) s: s.label},
          value: section,
          onChanged: ref.read(navigationProvider).goTo,
        ),
      ],
    );
  }
}

/// Il PC non risponde. Le parole restano, e si riprova da soli.
class _Lost extends ConsumerWidget {
  const _Lost();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasWords = ref.watch(linkProvider.select((l) => l.live != null));
    final name = ref.watch(linkProvider.select((l) => l.pc?.label ?? 'il PC'));
    final colors = context.colors;
    return Semantics(
      liveRegion: true,
      container: true,
      child: Surface(
        color: colors.card,
        radius: Metrics.cardRadius,
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
        child: Row(
          spacing: 14,
          children: [
            const _Pulse(),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hasWords ? 'Connessione persa' : 'Cerco $name',
                    style: TextStyles.strong.copyWith(height: 1.35),
                  ),
                  Text(
                    hasWords
                        ? 'Riprovo da solo. Le parole restano qui.'
                        : 'Riprovo da solo. Per cambiare PC vai in Opzioni.',
                    style: TextStyles.small.copyWith(
                      height: 1.35,
                      color: colors.muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Un puntino che respira.
class _Pulse extends StatefulWidget {
  const _Pulse();

  @override
  State<_Pulse> createState() => _PulseState();
}

class _PulseState extends State<_Pulse> with SingleTickerProviderStateMixin {
  late final _controller = AnimationController(
    vsync: this,
    duration: Motion.pulse,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (context.motion.reduced) {
      _controller.stop();
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => FadeTransition(
    opacity: Tween(
      begin: 1.0,
      end: 0.25,
    ).animate(CurvedAnimation(parent: _controller, curve: Curves.easeInOut)),
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: context.colors.lost,
        shape: BoxShape.circle,
      ),
      child: const SizedBox.square(dimension: 10),
    ),
  );
}
