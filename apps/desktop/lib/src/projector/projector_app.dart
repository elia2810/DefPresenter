import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// La finestra del proiettore. È un processo a parte: non apre la libreria e
/// sa solo ciò che le manda la regia.
class ProjectorApp extends StatefulWidget {
  const ProjectorApp({super.key, required this.states});

  /// Quella vera, aperta dalla regia con `--projector --port=<porta>`.
  factory ProjectorApp.fromArguments(List<String> arguments) {
    const flag = '--port=';
    final port = arguments
        .firstWhere((a) => a.startsWith(flag))
        .substring(flag.length);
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
    return ProjectorApp(states: client.states);
  }

  static bool handles(List<String> arguments) =>
      arguments.contains('--projector');

  final Stream<LiveState> states;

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
          child: ColoredBox(
            color: const Color(0xFF000000),
            child: Builder(
              builder: (context) => AnimatedSwitcher(
                duration: MediaQuery.disableAnimationsOf(context)
                    ? Duration.zero
                    : Motion.slide,
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [...previous, ?current],
                ),
                child: slide == null
                    ? const SizedBox.expand(key: ValueKey('nero'))
                    : SlideView(
                        // Due slide uguali di seguito non lampeggiano.
                        key: ValueKey((slide.text, slide.reference)),
                        text: slide.text,
                        reference: slide.reference,
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
