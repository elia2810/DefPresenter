import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:nsd/nsd.dart' as nsd;

/// Un PC con DefPresenter trovato in rete.
@immutable
class FoundPc {
  const FoundPc({
    required this.name,
    required this.host,
    required this.port,
    required this.serverId,
  });

  final String name;
  final String host;
  final int port;
  final String serverId;

  @override
  bool operator ==(Object other) =>
      other is FoundPc &&
      other.name == name &&
      other.host == host &&
      other.port == port &&
      other.serverId == serverId;

  @override
  int get hashCode => Object.hash(name, host, port, serverId);
}

final finderProvider = Provider((ref) => const PcFinder());

/// Cerca i PC con mDNS, usando la ricerca di Android.
class PcFinder {
  const PcFinder();

  /// I PC trovati finora, a ogni cambio. Si ferma quando non si ascolta più.
  Stream<List<FoundPc>> find() {
    nsd.Discovery? discovery;
    late final StreamController<List<FoundPc>> found;
    var closed = false;

    void update() =>
        found.add([for (final service in discovery!.services) ?_read(service)]);

    found = StreamController(
      onListen: () async {
        try {
          final started = await nsd.startDiscovery(
            '_defpresenter._tcp',
            ipLookupType: nsd.IpLookupType.v4,
          );
          if (closed) {
            await nsd.stopDiscovery(started);
            return;
          }
          discovery = started..addListener(update);
          update();
        } on nsd.NsdError catch (error) {
          // Restano il QR e l'indirizzo scritto a mano.
          debugPrint('Ricerca in rete non riuscita: $error');
        }
      },
      onCancel: () async {
        closed = true;
        final started = discovery;
        if (started != null) {
          started.removeListener(update);
          await nsd.stopDiscovery(started);
        }
      },
    );
    return found.stream;
  }

  static FoundPc? _read(nsd.Service service) {
    final host = service.addresses?.firstOrNull?.address;
    final port = service.port;
    if (host == null || port == null) return null;
    return FoundPc(
      name: service.name ?? host,
      host: host,
      port: port,
      serverId: utf8.decode(
        service.txt?['id'] ?? Uint8List(0),
        allowMalformed: true,
      ),
    );
  }
}
