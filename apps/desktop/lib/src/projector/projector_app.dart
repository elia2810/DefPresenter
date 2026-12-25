import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// La finestra del proiettore. È un processo a parte: non apre la libreria e
/// sa solo ciò che le manda la regia.
class ProjectorApp extends StatefulWidget {
  const ProjectorApp({super.key, required this.states, this.media = ''});

  /// Quella vera, aperta dalla regia con
  /// `--projector --port=<porta> --media=<cartella>`.
  factory ProjectorApp.fromArguments(List<String> arguments) {
    String value(String flag) => arguments
        .firstWhere((a) => a.startsWith(flag), orElse: () => flag)
        .substring(flag.length);
    final port = value('--port=');
    final client = PresenterClient(
      Uri.parse('ws://127.0.0.1:$port/ws'),
      hello: const Hello(
        deviceId: 'proiettore',
        name: 'Proiettore',
        form: 'projector',
      ),
      // È sullo stesso PC: non serve aspettare a lungo.
      firstWait: const Duration(milliseconds: 100),
      longestWait: const Duration(milliseconds: 500),
    );
    return ProjectorApp(states: client.states, media: value('--media='));
  }

  static bool handles(List<String> arguments) =>
      arguments.contains('--projector');

  final Stream<LiveState> states;

  /// La cartella della libreria, dove stanno le immagini e i video degli sfondi.
  final String media;

  @override
  State<ProjectorApp> createState() => _ProjectorAppState();
}

class _ProjectorAppState extends State<ProjectorApp> {
  late final StreamSubscription<LiveState> _subscription;
  LiveState? _state;

  @override
  void initState() {
    super.initState();
    // Se il collegamento cade resta a schermo l'ultima slide.
    _subscription = widget.states.listen(
      (state) => setState(() => _state = state),
      onError: (Object error) => debugPrint('$error'),
    );
  }

  @override
  void dispose() {
    unawaited(_subscription.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = _state;
    final slide = state?.visible;
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery.fromView(
        view: View.of(context),
        child: MouseRegion(
          cursor: SystemMouseCursors.none,
          child: state == null
              // La regia non ha ancora detto cosa mostrare.
              ? const ColoredBox(color: Color(0xFF000000))
              : SlideMedia(
                  folder: widget.media,
                  child: SlideStage(
                    text: slide?.text ?? '',
                    reference: slide?.reference,
                    black: state.black,
                    style: SlideStyle.parse(state.style) ?? SlideStyle.classic,
                    idle: IdleScreen.parse(state.idle),
                  ),
                ),
        ),
      ),
    );
  }
}
