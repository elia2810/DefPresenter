import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:presenter_protocol/presenter_protocol.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// La finestra del proiettore. È un processo a parte: non apre la libreria e
/// sa solo ciò che le manda la regia.
class ProjectorApp extends StatefulWidget {
  const ProjectorApp({
    super.key,
    required this.states,
    this.media = '',
    this.cover = _cover,
  });

  /// Quella vera, aperta dalla regia con
  /// `--projector --output=<id> --port=<porta> --media=<cartella>`.
  factory ProjectorApp.fromArguments(List<String> arguments) {
    String value(String flag) => arguments
        .firstWhere((a) => a.startsWith(flag), orElse: () => flag)
        .substring(flag.length);
    final port = value('--port=');
    final output = value('--output=');
    final client = PresenterClient(
      Uri.parse('ws://127.0.0.1:$port/ws'),
      hello: Hello(
        deviceId: 'proiettore',
        name: 'Proiettore',
        form: 'projector',
        output: output.isEmpty ? null : output,
      ),
      // È sullo stesso PC: non serve aspettare a lungo.
      firstWait: const Duration(milliseconds: 100),
      longestWait: const Duration(milliseconds: 500),
    );
    return ProjectorApp(states: client.states, media: value('--media='));
  }

  static const _window = MethodChannel('defpresenter/projector');

  static Future<void> _cover(bool covering) =>
      _window.invokeMethod('cover', covering);

  static bool handles(List<String> arguments) =>
      arguments.contains('--projector');

  final Stream<LiveState> states;

  /// La cartella della libreria, dove stanno le immagini e i video degli sfondi.
  final String media;

  /// Fa coprire lo schermo alla finestra, o la rende invisibile.
  final Future<void> Function(bool covering) cover;

  @override
  State<ProjectorApp> createState() => _ProjectorAppState();
}

class _ProjectorAppState extends State<ProjectorApp> {
  late final StreamSubscription<LiveState> _subscription;
  LiveState? _state;

  /// Vero se la finestra copre lo schermo, o sta per farlo.
  bool _covering = false;

  @override
  void initState() {
    super.initState();
    // Se il collegamento cade resta a schermo l'ultima slide.
    _subscription = widget.states.listen(
      _receive,
      onError: (Object error) => debugPrint('$error'),
    );
  }

  void _receive(LiveState state) {
    final idle = IdleScreen.parse(state.idle);
    final covering = !idle.free || state.black || state.visible != null;
    final appears = covering && !_covering;
    final leaves = !covering && _covering;
    setState(() {
      _state = state;
      _covering = covering;
    });
    if (leaves) unawaited(widget.cover(false));
    if (appears) unawaited(_appear());
  }

  /// Prima si disegna la slide, poi si fa vedere la finestra.
  Future<void> _appear() async {
    final binding = WidgetsBinding.instance;
    for (var i = 0; i < 2; i++) {
      binding.scheduleFrame();
      await binding.endOfFrame;
    }
    if (mounted && _covering) await widget.cover(true);
  }

  static SlideContent _content(LiveState state) {
    final live = state.live;
    if (live == null) return SlideContent.empty;
    return SlideContent(
      text: live.slide.text,
      label: live.slide.label,
      reference: live.slide.reference,
      title: live.title,
      author: live.subtitle,
      index: live.index,
      total: live.slides.length,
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
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery.fromView(
        view: View.of(context),
        child: MouseRegion(
          cursor: SystemMouseCursors.none,
          child: state == null || !_covering
              // Non si vede: così la prossima slide compare e basta, senza
              // sfumare da quella di prima.
              ? const ColoredBox(color: Color(0xFF000000))
              : SlideMedia(
                  folder: widget.media,
                  child: SlideStage(
                    _content(state),
                    black: state.black,
                    theme: SlideTheme.parse(state.style) ?? SlideTheme.classic,
                    idle: IdleScreen.parse(state.idle),
                  ),
                ),
        ),
      ),
    );
  }
}
