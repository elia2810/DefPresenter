import 'dart:async';
import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nsd/nsd.dart' as nsd;
import 'package:web_socket_channel/web_socket_channel.dart';

const _net = MethodChannel('prova/rete');

void main() => runApp(MaterialApp(
      debugShowCheckedModeBanner: false,
      theme: ThemeData(colorSchemeSeed: const Color(0xFF1F5563), brightness: Brightness.dark),
      home: const Home(),
    ));

class Home extends StatefulWidget {
  const Home({super.key});

  @override
  State<Home> createState() => _HomeState();
}

class _HomeState extends State<Home> {
  final _ip = TextEditingController(text: const String.fromEnvironment('IP', defaultValue: '192.168.0.16'));
  final _log = <String>[];
  final _found = <String, nsd.Service>{};
  nsd.Discovery? _discovery;
  WebSocketChannel? _ws;
  Map<String, dynamic>? _state;
  final _pings = <int>[];

  void _say(String s) {
    // Finisce in logcat e a schermo.
    // ignore: avoid_print
    print('PROVA $s');
    if (mounted) setState(() => _log.insert(0, s));
  }

  @override
  void initState() {
    super.initState();
    unawaited(() async {
      _say('Android API ${await _net.invokeMethod<int>('sdk')}, permesso rete locale: ${await _net.invokeMethod<bool>('has')}');
    }());
  }

  Future<void> _ask() async => _say('richiesta permesso: ${await _net.invokeMethod<bool>('ask')}');

  Future<void> _search() async {
    if (_discovery != null) await nsd.stopDiscovery(_discovery!);
    _found.clear();
    final sw = Stopwatch()..start();
    try {
      final d = await nsd.startDiscovery('_defpresenter._tcp', ipLookupType: nsd.IpLookupType.any);
      _discovery = d;
      _say('ricerca mDNS avviata');
      d.addServiceListener((s, status) {
        final ips = s.addresses?.map((a) => a.address).join(' ') ?? '?';
        _say('mDNS ${status.name}: ${s.name} $ips:${s.port} dopo ${sw.elapsedMilliseconds} ms');
        setState(() => status == nsd.ServiceStatus.found ? _found[s.name!] = s : _found.remove(s.name));
      });
    } on Object catch (e) {
      _say('ricerca mDNS fallita: $e');
    }
  }

  Future<void> _connect(String host, int port) async {
    await _ws?.sink.close();
    final sw = Stopwatch()..start();
    try {
      final ws = WebSocketChannel.connect(Uri.parse('ws://$host:$port/ws'));
      await ws.ready.timeout(const Duration(seconds: 6));
      _ws = ws;
      ws.sink.add(jsonEncode({'type': 'hello', 'v': 1, 'device_id': 'telefono', 'form': 'phone'}));
      _say('collegato a $host:$port in ${sw.elapsedMilliseconds} ms');
      ws.stream.listen((raw) {
        final m = jsonDecode(raw as String) as Map<String, dynamic>;
        switch (m['type']) {
          case 'welcome':
            setState(() => _state = m['state'] as Map<String, dynamic>);
          case 'state':
            setState(() => _state = m);
          case 'pong':
            _pings.add(DateTime.now().microsecondsSinceEpoch - (m['t'] as int));
            if (_pings.length == 100) {
              _pings.sort();
              _say('andata e ritorno: mediana ${_pings[50] / 1000} ms, p95 ${_pings[95] / 1000} ms, max ${_pings.last / 1000} ms');
            }
          case 'result':
            _say('risposta: ${m['ok']} ${m['error'] ?? ''}');
        }
      }, onDone: () => _say('connessione chiusa'));
    } on Object catch (e) {
      _say('collegamento a $host fallito dopo ${sw.elapsedMilliseconds} ms: $e');
    }
  }

  Future<void> _ping() async {
    _pings.clear();
    for (var i = 0; i < 100; i++) {
      _ws?.sink.add(jsonEncode({'type': 'ping', 't': DateTime.now().microsecondsSinceEpoch}));
      await Future<void>.delayed(const Duration(milliseconds: 30));
    }
  }

  void _send(String action) => _ws?.sink.add(jsonEncode({'type': 'command', 'id': 1, 'action': action, 'rev': _state?['rev']}));

  @override
  Widget build(BuildContext context) {
    final s = _state;
    final slide = s == null ? null : (s['slides'] as List<dynamic>)[s['index'] as int] as Map<String, dynamic>;
    Widget b(String t, VoidCallback f) => Expanded(child: Padding(padding: const EdgeInsets.all(4), child: SizedBox(height: 56, child: FilledButton(onPressed: f, child: Text(t)))));
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Row(children: [b('Permesso', _ask), b('Cerca PC', _search), b('Ping', _ping)]),
            Row(children: [
              Expanded(child: TextField(controller: _ip, keyboardType: TextInputType.number)),
              b('Collega con IP', () => _connect(_ip.text.trim(), 47470)),
            ]),
            for (final f in _found.values)
              Row(children: [b('${f.name} (${f.addresses?.first.address})', () => _connect(f.addresses!.first.address, f.port!))]),
            Row(children: [b('Indietro', () => _send('prev')), b('Nero', () => _send('black')), b('Avanti', () => _send('next'))]),
            if (slide != null) Padding(padding: const EdgeInsets.all(8), child: Text('${slide['label']}\n${slide['text']}', style: Theme.of(context).textTheme.titleLarge)),
            const Divider(),
            Expanded(child: ListView(children: [for (final l in _log) Text(l)])),
          ]),
        ),
      ),
    );
  }
}
