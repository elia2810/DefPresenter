import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Si imposta in `main`, prima di aprire l'app.
final storeProvider = Provider<Store>(
  (ref) => throw UnimplementedError('storeProvider'),
);

/// Ciò che il telefono ricorda. Si legge tutto all'inizio: dopo non si aspetta
/// mai.
class Store {
  Store([Map<String, String> values = const {}]) : _values = {...values};

  final Map<String, String> _values;

  String? read(String key) => _values[key];

  /// Con `null` dimentica.
  void write(String key, String? value) {
    if (value == null) {
      _values.remove(key);
    } else {
      _values[key] = value;
    }
  }

  /// L'id di questo telefono: serve al PC per riconoscerlo, non autorizza
  /// nulla.
  String get deviceId {
    final known = read('device_id');
    if (known != null) return known;
    final random = Random.secure();
    final id = [
      for (var i = 0; i < 16; i++)
        random.nextInt(256).toRadixString(16).padLeft(2, '0'),
    ].join();
    write('device_id', id);
    return id;
  }

  /// L'ultimo PC a cui ci si è collegati.
  KnownPc? get pc => KnownPc._parse(read('pc'));

  set pc(KnownPc? pc) => write('pc', pc?._toJson());

  /// Il permesso di comandare avuto da ogni PC.
  String? token(String serverId) => read('token_$serverId');

  void setToken(String serverId, String? token) =>
      write('token_$serverId', token);
}

/// La memoria vera, nello spazio privato dell'app.
class PreferencesStore extends Store {
  PreferencesStore._(this._preferences, super.values);

  static Future<PreferencesStore> open() async {
    final preferences = SharedPreferencesAsync();
    final values = await preferences.getAll();
    return PreferencesStore._(preferences, {
      for (final MapEntry(:key, :value) in values.entries)
        if (value is String) key: value,
    });
  }

  final SharedPreferencesAsync _preferences;

  @override
  void write(String key, String? value) {
    super.write(key, value);
    unawaited(
      value == null
          ? _preferences.remove(key)
          : _preferences.setString(key, value),
    );
  }
}

@immutable
class KnownPc {
  const KnownPc({
    required this.host,
    required this.port,
    this.name = '',
    this.serverId = '',
  });

  static KnownPc? _parse(String? text) {
    if (text == null) return null;
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      return KnownPc(
        host: json['host'] as String,
        port: json['port'] as int,
        name: json['name'] as String,
        serverId: json['server_id'] as String,
      );
    } on Object {
      return null;
    }
  }

  final String host;
  final int port;

  /// Vuoti finché non ci si è collegati la prima volta.
  final String name;
  final String serverId;

  String get label => name.isEmpty ? host : name;

  KnownPc at(String host, int port) =>
      KnownPc(host: host, port: port, name: name, serverId: serverId);

  String _toJson() => jsonEncode({
    'host': host,
    'port': port,
    'name': name,
    'server_id': serverId,
  });
}
