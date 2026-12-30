import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Dove si vedono le slide.
enum OutputKind {
  /// Uno schermo collegato al PC.
  screen('Schermo'),

  /// Una pagina web, per esempio per la diretta con OBS.
  web('Pagina web'),

  /// In rete con NDI, per OBS e i mixer video.
  ndi('NDI®'),

  /// Un telefono o un tablet che fa da specchio.
  mirror('Specchio');

  const OutputKind(this.label);

  final String label;

  /// Le immagini le disegna la regia, e possono essere trasparenti.
  bool get isDrawn => this == web || this == ndi;
}

/// Cosa si vede quando non si presenta nulla.
enum OutputRest {
  idle('Schermo d’attesa'),

  /// Si vede Windows.
  free('Schermo libero'),
  black('Nero'),
  transparent('Trasparente');

  const OutputRest(this.label);

  final String label;

  static List<OutputRest> of(OutputKind kind) => switch (kind) {
    OutputKind.screen => const [idle, free, black],
    OutputKind.web || OutputKind.ndi => const [transparent, idle, black],
    OutputKind.mirror => const [idle, black],
  };
}

/// Un posto dove si vedono le slide, con i suoi temi.
///
/// Quello [main] c'è sempre: è ciò che mostrano l'anteprima della regia e i
/// telefoni per cui non si è scelto altro.
@immutable
class Output {
  const Output({
    required this.id,
    required this.name,
    required this.kind,
    this.on = true,
    this.screen,
    this.screenName = '',
    this.key = '',
    this.device,
    this.follow,
    required this.songs,
    required this.bible,
    this.own = true,
    this.rest = OutputRest.idle,
  });

  /// Lo stesso id sta in `rust/server`.
  static const main = 'principale';

  /// Un output che non si capisce, per esempio di una versione più nuova, si
  /// salta.
  static Output? parse(
    Object? json, {
    required String songs,
    required String bible,
  }) {
    if (json is! Map<String, dynamic>) return null;
    String? text(String key) => switch (json[key]) {
      final String text when text.isNotEmpty => text,
      _ => null,
    };
    final id = text('id');
    final kind = OutputKind.values.asNameMap()[json['kind']];
    if (id == null || kind == null || id == main) return null;
    final rest = OutputRest.values.asNameMap()[json['rest']];
    final known = OutputRest.of(kind);
    return Output(
      id: id,
      name: text('name') ?? kind.label,
      kind: kind,
      on: json['on'] != false,
      screen: text('screen'),
      screenName: text('screen_name') ?? '',
      key: text('key') ?? '',
      device: text('device'),
      follow: text('follow'),
      songs: text('songs') ?? songs,
      bible: text('bible') ?? bible,
      own: json['own'] != false,
      rest: known.contains(rest) ? rest! : known.first,
    );
  }

  /// Una chiave che non si può indovinare, per l'indirizzo di una pagina web.
  static String newKey() {
    final random = Random.secure();
    return [for (var i = 0; i < 20; i++) random.nextInt(16).toRadixString(16)]
        .join();
  }

  final String id;
  final String name;
  final OutputKind kind;
  final bool on;

  /// Lo schermo scelto, anche se ora non è collegato.
  final String? screen;
  final String screenName;

  /// Fa parte dell'indirizzo della pagina web.
  final String key;

  /// Il telefono o tablet, e l'output di cui fa vedere le stesse cose. Senza
  /// [follow] ha dei temi scelti per lui.
  final String? device;
  final String? follow;

  /// Gli id dei temi dei canti e della Bibbia.
  final String songs;
  final String bible;

  /// Se un canto o la sua categoria ha un aspetto suo, vale quello.
  final bool own;
  final OutputRest rest;

  bool get isMain => id == main;

  Output copyWith({
    String? name,
    OutputKind? kind,
    bool? on,
    String? screen,
    String? screenName,
    String? key,
    String? Function()? follow,
    String? songs,
    String? bible,
    bool? own,
    OutputRest? rest,
  }) => Output(
    id: id,
    name: name ?? this.name,
    kind: kind ?? this.kind,
    on: on ?? this.on,
    screen: screen ?? this.screen,
    screenName: screenName ?? this.screenName,
    key: key ?? this.key,
    device: device,
    follow: follow != null ? follow() : this.follow,
    songs: songs ?? this.songs,
    bible: bible ?? this.bible,
    own: own ?? this.own,
    rest: rest ?? this.rest,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'kind': kind.name,
    if (!on) 'on': false,
    'screen': ?screen,
    if (screenName.isNotEmpty) 'screen_name': screenName,
    if (key.isNotEmpty) 'key': key,
    'device': ?device,
    'follow': ?follow,
    'songs': songs,
    'bible': bible,
    if (!own) 'own': false,
    'rest': rest.name,
  };

  /// Cosa si vede lì quando non si presenta nulla.
  IdleScreen idleOf(IdleScreen idle) => switch (rest) {
    OutputRest.idle => idle.copyWith(free: false),
    OutputRest.free => idle.copyWith(free: true),
    OutputRest.black => const IdleScreen(kind: IdleKind.black),
    OutputRest.transparent => const IdleScreen(kind: IdleKind.transparent),
  };

  @override
  bool operator ==(Object other) =>
      other is Output && mapEquals(other.toJson(), toJson());

  @override
  int get hashCode => Object.hash(id, name, kind, on, songs, bible, rest);
}
