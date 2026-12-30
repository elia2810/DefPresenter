import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:presenter_ui/presenter_ui.dart';

import '../layout.dart';
import '../slide.dart';
import '../state/link.dart';
import '../state/media.dart';
import '../state/navigation.dart';
import '../widgets/page.dart';

/// Con lo schermo in orizzontale lo Specchio lo prende tutto da solo.
bool isMirrorFull(BuildContext context, WidgetRef ref) =>
    MediaQuery.orientationOf(context) == Orientation.landscape ||
    ref.watch(mirrorFullProvider);

/// Esce dal tutto schermo. In orizzontale non c'è una pagina a cui tornare: si
/// sceglie di nuovo cosa fare.
void leaveMirror(BuildContext context, WidgetRef ref) {
  ref.read(mirrorFullProvider.notifier).set(false);
  if (MediaQuery.orientationOf(context) == Orientation.landscape) {
    ref.read(modeProvider.notifier).choose();
  }
}

/// La sezione dello Specchio, con il telefono in verticale.
class MirrorPage extends ConsumerWidget {
  const MirrorPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Le sezioni nascoste restano vive, ma questa disegna di continuo.
    if (ref.watch(sectionProvider) != Section.mirror) return const SizedBox();
    final form = FormFactor.of(context);
    void open() => ref.read(mirrorFullProvider.notifier).set(true);
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: form.side),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: form.gap,
        children: [
          Expanded(
            child: Center(
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Pressable(
                      onTap: open,
                      radius: Metrics.pictureRadius,
                      semanticLabel: 'Apri a tutto schermo',
                      builder: (context, state) => ClipRRect(
                        borderRadius: BorderRadius.circular(
                          Metrics.pictureRadius,
                        ),
                        child: const _Screen(),
                      ),
                    ),
                    const SizedBox(height: 18),
                    Text(
                      form.isPhone ? 'Gira il telefono' : 'Gira il tablet',
                      style: TextStyles.drill.copyWith(
                        fontSize: 26,
                        height: 32 / 26,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Vedrai a tutto schermo quello che c’è sulla TV. Da qui si '
                      'può solo guardare.',
                      style: TextStyles.body.copyWith(
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          WideButton(label: 'A tutto schermo', onTap: open),
        ],
      ),
    );
  }
}

/// Lo schermo del proiettore, com'è adesso.
class _Screen extends ConsumerWidget {
  const _Screen();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(linkProvider.select((l) => l.live));
    final media = ref.watch(mediaProvider);
    return AspectRatio(
      aspectRatio: SlideLayout.canvas.aspectRatio,
      child: state == null
          ? const ColoredBox(color: Color(0xFF000000))
          : SlideMedia(
              folder: media.folder,
              ready: media.ready,
              child: SlideStage(
                contentOf(state.live),
                black: state.black,
                theme: themeOf(state),
                idle: IdleScreen.parse(state.idle),
              ),
            ),
    );
  }
}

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
    final lost = ref.watch(linkProvider.select((l) => !l.connected));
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
              child: const Center(child: _Screen()),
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
              label: 'Esci',
              semanticLabel: 'Esci dallo Specchio',
              onTap: () => leaveMirror(context, ref),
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
        color: context.colors.veil,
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
