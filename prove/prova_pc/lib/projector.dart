import 'dart:async';
import 'dart:convert';

import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

class ProjectorApp extends StatefulWidget {
  const ProjectorApp({super.key, required this.port});
  final int port;

  @override
  State<ProjectorApp> createState() => _ProjectorAppState();
}

class _ProjectorAppState extends State<ProjectorApp> {
  Map<String, dynamic>? _state;

  @override
  void initState() {
    super.initState();
    unawaited(_connect());
  }

  Future<void> _connect() async {
    while (mounted) {
      try {
        final ws = WebSocketChannel.connect(Uri.parse('ws://127.0.0.1:${widget.port}/ws'));
        await ws.ready;
        _hello(ws);
        await for (final raw in ws.stream) {
          final now = DateTime.now().microsecondsSinceEpoch;
          final m = jsonDecode(raw as String) as Map<String, dynamic>;
          final s = m['type'] == 'welcome' ? m['state'] : m['type'] == 'state' ? m : null;
          if (s == null) continue;
          setState(() => _state = s as Map<String, dynamic>);
          await SchedulerBinding.instance.endOfFrame;
          ws.sink.add(jsonEncode({
            'type': 'ack',
            'rev': _state!['rev'],
            'received': now,
            'drawn': DateTime.now().microsecondsSinceEpoch,
            'dpr': WidgetsBinding.instance.platformDispatcher.views.first.devicePixelRatio,
          }));
        }
      } on Object {
        // Riprova qui sotto.
      }
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
  }

  void _hello(WebSocketChannel ws) {
    final v = WidgetsBinding.instance.platformDispatcher.views.first;
    ws.sink.add(jsonEncode({
      'type': 'hello', 'v': 1, 'device_id': 'projector', 'form': 'projector',
      'dpr': v.devicePixelRatio, 'w': v.physicalSize.width, 'h': v.physicalSize.height,
    }));
  }

  @override
  Widget build(BuildContext context) {
    final s = _state;
    Widget child = const SizedBox.expand();
    if (s != null && s['black'] != true) {
      final slide = (s['slides'] as List<dynamic>)[s['index'] as int] as Map<String, dynamic>;
      child = SlideView(text: slide['text'] as String, key: ValueKey(s['index']));
    }
    return Directionality(
      textDirection: TextDirection.ltr,
      child: MediaQuery.fromView(
        view: View.of(context),
        child: MouseRegion(
          cursor: SystemMouseCursors.none,
          child: ColoredBox(color: const Color(0xFF000000), child: child),
        ),
      ),
    );
  }
}

class SlideView extends StatelessWidget {
  const SlideView({super.key, required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    if (text == '#pattern') {
      return CustomPaint(size: Size.infinite, painter: _Pattern(MediaQuery.devicePixelRatioOf(context)));
    }
    return FittedBox(
      child: SizedBox(
        width: 1920, height: 1080,
        child: Padding(
          padding: const EdgeInsets.all(80),
          child: FittedBox(
            child: Text(text, textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 100, height: 1.35, fontWeight: FontWeight.w600, color: Color(0xFFFFFFFF))),
          ),
        ),
      ),
    );
  }
}

/// Righe verticali larghe un pixel fisico: se la finestra viene scalata diventano grigie.
class _Pattern extends CustomPainter {
  _Pattern(this.dpr);
  final double dpr;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.scale(1 / dpr);
    final p = Paint()..color = const Color(0xFFFFFFFF)..isAntiAlias = false;
    for (var x = 0.0; x < size.width * dpr; x += 2) {
      canvas.drawRect(Rect.fromLTWH(x, 0, 1, size.height * dpr), p);
    }
  }

  @override
  bool shouldRepaint(_Pattern old) => old.dpr != dpr;
}
