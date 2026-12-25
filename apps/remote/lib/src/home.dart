import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'drive/drive_view.dart';
import 'layout.dart';
import 'mirror/mirror_view.dart';
import 'sing/sing_view.dart';
import 'state/link.dart';
import 'state/navigation.dart';

/// Canto e Comando, con la barra per cambiare modalità. Lo Specchio invece
/// prende tutto lo schermo.
class HomePage extends ConsumerWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final form = FormFactor.of(context);
    final phase = ref.watch(linkProvider.select((l) => l.phase));
    if (ref.watch(modeProvider) == Mode.mirror) return const MirrorView();
    return SafeArea(
      child: Padding(
        padding: form.padding.copyWith(
          // La tastiera della ricerca non deve coprire i risultati.
          bottom: form.padding.bottom + MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: form.gap,
          children: [
            _TopBar(form),
            if (phase == LinkPhase.lost) const RiseIn(child: _Lost()),
            Expanded(
              child: PageSlide(
                index: ref.watch(modeProvider) == Mode.drive ? 1 : 0,
                pages: const [SingView(), DriveView()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TopBar extends ConsumerWidget {
  const _TopBar(this.form);

  final FormFactor form;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final colors = context.colors;
    final link = ref.watch(linkProvider);
    final mode = ref.read(modeProvider.notifier);
    final switcher = Panel(
      radius: 20,
      padding: const EdgeInsets.all(2),
      child: SegmentedSelector(
        expand: true,
        onCard: true,
        compact: true,
        options: const {
          Mode.sing: 'Canto',
          Mode.drive: 'Comando',
          Mode.mirror: 'Specchio',
        },
        value: ref.watch(modeProvider) ?? Mode.sing,
        onChanged: (to) => switch (to) {
          Mode.sing => mode.sing(),
          Mode.drive => mode.drive(),
          Mode.mirror => mode.mirror(),
        },
      ),
    );
    final gear = _Gear(
      onTap: () => ref.read(settingsOpenProvider.notifier).set(true),
    );
    if (form.isPhone) {
      return Row(
        spacing: 12,
        children: [
          Expanded(child: switcher),
          gear,
        ],
      );
    }
    return Row(
      spacing: 12,
      children: [
        Expanded(
          child: Row(
            spacing: 10,
            children: [
              DecoratedBox(
                decoration: BoxDecoration(
                  color: link.connected ? colors.accent : colors.line,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 10),
              ),
              Flexible(
                child: Text(
                  link.connected
                      ? 'Collegato a ${link.pc?.label}'
                      : 'Non collegato',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyles.medium.copyWith(color: colors.ink),
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: 380, child: switcher),
        Expanded(
          child: Align(alignment: Alignment.centerRight, child: gear),
        ),
      ],
    );
  }
}

class _Gear extends StatelessWidget {
  const _Gear({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    radius: 20,
    semanticLabel: 'Impostazioni',
    builder: (context, state) => AnimatedScale(
      duration: context.motion.fixed(Motion.color),
      scale: state.pressed ? 0.95 : 1,
      child: const Panel(
        radius: 20,
        child: SizedBox.square(
          dimension: 56,
          child: Center(
            child: AppIcon(IconPaths.settings, size: 25, strokeWidth: 1.7),
          ),
        ),
      ),
    ),
  );
}

/// Il PC non risponde. Le parole restano, e si riprova da soli.
class _Lost extends ConsumerWidget {
  const _Lost();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hasWords = ref.watch(linkProvider.select((l) => l.live != null));
    final name = ref.watch(linkProvider.select((l) => l.pc?.label ?? 'il PC'));
    return Semantics(
      liveRegion: true,
      container: true,
      child: Panel(
        radius: Metrics.blockRadius,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
        child: Row(
          spacing: 12,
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
                        : 'Riprovo da solo. Per cambiare PC apri le '
                              'impostazioni.',
                    style: TextStyles.small.copyWith(
                      height: 1.35,
                      color: context.colors.muted,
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
        color: context.colors.accent,
        shape: BoxShape.circle,
      ),
      child: const SizedBox.square(dimension: 10),
    ),
  );
}
