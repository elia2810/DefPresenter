import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'src/rust/api/prova.dart';
import 'src/rust/frb_generated.dart';

Future<void> startControl({
  required bool lan,
  required String? report,
  required bool autoProjector,
  required String exe,
}) async {
  final t0 = DateTime.now();
  await RustLib.init();
  final initMs = DateTime.now().difference(t0).inMicroseconds / 1000;
  final port = await startServer(lan: lan);
  runApp(ControlApp(port: port, exe: exe, lan: lan, autoProjector: autoProjector));
  if (report != null) unawaited(_measure(report, initMs, port));
}

Future<void> _measure(String path, double initMs, int port) async {
  await Future<void>.delayed(const Duration(seconds: 2));
  const calls = 100000;
  var sum = 0;
  final sw = Stopwatch()..start();
  for (var i = 0; i < calls; i++) {
    sum = add(a: sum, b: 1);
  }
  sw.stop();
  final delays = <int>[];
  await for (final t in beats(count: 200, everyMs: BigInt.from(5))) {
    delays.add(DateTime.now().microsecondsSinceEpoch - t.toInt());
  }
  delays.sort();
  await File(path).writeAsString(const JsonEncoder.withIndent('  ').convert({
    'init_ms': initMs,
    'port': port,
    'sync_calls': calls,
    'sync_sum_ok': sum == calls,
    'sync_us_per_call': sw.elapsedMicroseconds / calls,
    'stream_events': delays.length,
    'stream_us_median': delays[delays.length ~/ 2],
    'stream_us_p95': delays[(delays.length * 95) ~/ 100],
    'stream_us_max': delays.last,
    'best_ip': bestIp(),
    'monitors': [
      for (final m in monitors())
        {'id': m.id, 'device': m.device, 'x': m.x, 'y': m.y, 'w': m.width, 'h': m.height, 'scale': m.scale, 'primary': m.primary},
    ],
  }));
}

class ControlApp extends StatefulWidget {
  const ControlApp({super.key, required this.port, required this.exe, required this.lan, required this.autoProjector});
  final int port;
  final String exe;
  final bool lan;
  final bool autoProjector;

  @override
  State<ControlApp> createState() => _ControlAppState();
}

class _ControlAppState extends State<ControlApp> {
  final _states = states();
  late final List<MonitorInfo> _monitors = monitors();
  String _projector = 'nessun proiettore';

  @override
  void initState() {
    super.initState();
    if (widget.autoProjector) {
      final m = _monitors.where((m) => !m.primary).firstOrNull;
      if (m != null) unawaited(_open(m));
    }
  }

  Future<void> _open(MonitorInfo m) async {
    final pid = await openProjector(exe: widget.exe, monitor: m.id, port: widget.port);
    if (mounted) setState(() => _projector = 'proiettore su ${m.device}, processo $pid');
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
        debugShowCheckedModeBanner: false,
        theme: ThemeData(colorSchemeSeed: const Color(0xFF1F5563), brightness: Brightness.dark),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(24),
            child: StreamBuilder<LiveState>(
              stream: _states,
              builder: (context, snap) {
                final s = snap.data;
                return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('Prova fase 1. ${widget.lan ? 'In rete: ${bestIp()}' : 'Solo questo PC'}, porta ${widget.port}. $_projector'),
                  const SizedBox(height: 16),
                  if (s != null) ...[
                    Text('${s.label}${s.black ? ' (nero)' : ''}   rev ${s.rev}, client ${s.clients}', style: Theme.of(context).textTheme.headlineSmall),
                    Text(s.text),
                  ],
                  const SizedBox(height: 16),
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    FilledButton(onPressed: () => command(action: 'prev'), child: const Text('Indietro')),
                    FilledButton(onPressed: () => command(action: 'next'), child: const Text('Avanti')),
                    FilledButton(onPressed: () => command(action: 'black'), child: const Text('Nero')),
                    for (final m in _monitors)
                      OutlinedButton(onPressed: () => _open(m), child: Text('Proietta su ${m.device} ${m.width}×${m.height} ${m.scale}%')),
                  ]),
                ]);
              },
            ),
          ),
        ),
      );
}
