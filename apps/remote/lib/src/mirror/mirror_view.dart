import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../state/link.dart';
import '../state/media.dart';
import '../state/navigation.dart';

/// Lo stesso schermo del proiettore, a tutto schermo. Non comanda nulla.
///
/// Un tocco fa comparire per poco il nome del PC e il pulsante per uscire.
class MirrorView extends ConsumerStatefulWidget {
  const MirrorView({super.key});

  @override
  ConsumerState<MirrorView> createState() => _MirrorViewState();
}

class _MirrorViewState extends ConsumerState<MirrorView> {
  bool _bar = false;
  Timer? _hide;

  static const _shownFor = Duration(seconds: 6);

  @override
  void initState() {
    super.initState();
    // Niente barre di Android sopra le parole.
    unawaited(
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky),
    );
  }

  @override
  void dispose() {
    _hide?.cancel();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    super.dispose();
  }

  void _toggle() {
    _hide?.cancel();
    setState(() => _bar = !_bar);
    if (_bar) _hide = Timer(_shownFor, () => setState(() => _bar = false));
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(linkProvider.select((l) => l.live));
    final lost = ref.watch(linkProvider.select((l) => !l.connected));
    final media = ref.watch(mediaProvider);
    final slide = state?.visible;
    return ColoredBox(
      color: const Color(0xFF000000),
      child: Stack(
        fit: StackFit.expand,
        children: [
          Semantics(
            button: true,
            label: 'Mostra i comandi dello specchio',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: _toggle,
              child: Center(
                child: AspectRatio(
                  aspectRatio: SlideLayout.canvas.aspectRatio,
                  child: state == null
                      ? const SizedBox()
                      : SlideMedia(
                          folder: media.folder,
                          ready: media.ready,
                          child: SlideStage(
                            text: slide?.text ?? '',
                            reference: slide?.reference,
                            black: state.black,
                            style:
                                SlideStyle.parse(state.style) ??
                                SlideStyle.classic,
                            idle: IdleScreen.parse(state.idle),
                          ),
                        ),
                ),
              ),
            ),
          ),
          SafeArea(
            minimum: const EdgeInsets.all(16),
            child: Align(
              alignment: Alignment.bottomCenter,
              child: _bar
                  ? RiseIn(child: _Bar(lost: lost))
                  : lost
                  ? const RiseIn(child: _Lost())
                  : const SizedBox(),
            ),
          ),
        ],
      ),
    );
  }
}

class _Bar extends ConsumerWidget {
  const _Bar({required this.lost});

  final bool lost;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final name = ref.watch(linkProvider.select((l) => l.pc?.label ?? 'PC'));
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 520),
      child: Panel(
        radius: Metrics.panelRadius,
        padding: const EdgeInsets.fromLTRB(20, 10, 10, 10),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Specchio di $name',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyles.strong.copyWith(height: 1.3),
                  ),
                  Text(
                    lost
                        ? 'Connessione persa, riprovo'
                        : 'Lo schermo resta acceso',
                    style: TextStyles.small.copyWith(
                      height: 1.3,
                      color: context.colors.muted,
                    ),
                  ),
                ],
              ),
            ),
            AppButton(
              label: 'Cambia modalità',
              onTap: ref.read(modeProvider.notifier).choose,
            ),
          ],
        ),
      ),
    );
  }
}

/// Piccolo, perché può vederlo anche chi guarda da lontano.
class _Lost extends StatelessWidget {
  const _Lost();

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: true,
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: PresenterColors.veil,
        borderRadius: BorderRadius.circular(Metrics.smallRadius),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
        child: Text(
          'Connessione persa, riprovo',
          style: TextStyles.small.copyWith(color: const Color(0xCCFFFFFF)),
        ),
      ),
    ),
  );
}
