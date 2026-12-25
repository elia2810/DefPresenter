import 'dart:convert';

import 'package:meta/meta.dart';

/// Cresce quando un messaggio cambia in modo non compatibile.
const protocolVersion = 1;

/// Il primo messaggio di chi si collega.
@immutable
class Hello {
  const Hello({required this.deviceId, required this.name, required this.form});

  final String deviceId;
  final String name;

  /// `phone`, `tablet` o `projector`.
  final String form;

  String toJson() => jsonEncode({
    'type': 'hello',
    'v': protocolVersion,
    'device_id': deviceId,
    'name': name,
    'form': form,
  });
}

/// Un messaggio del PC.
sealed class ServerMessage {
  const ServerMessage();

  /// `null` se il messaggio è di una versione più nuova o non si capisce: chi
  /// riceve lo ignora.
  static ServerMessage? parse(String text) {
    try {
      final json = jsonDecode(text) as Map<String, dynamic>;
      return switch (json['type']) {
        'welcome' => Welcome(
          LiveState._(json['state'] as Map<String, dynamic>),
        ),
        'state' => StateChanged(LiveState._(json)),
        'result' => CommandResult(
          id: json['id'] as int,
          ok: json['ok'] as bool,
          error: json['error'] as String?,
        ),
        'error' => Refused(json['error'] as String),
        _ => null,
      };
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }
}

/// Risposta a [Hello], con lo stato attuale.
class Welcome extends ServerMessage {
  const Welcome(this.state);

  final LiveState state;
}

/// Lo stato è cambiato. È sempre completo.
class StateChanged extends ServerMessage {
  const StateChanged(this.state);

  final LiveState state;
}

/// Com'è andato un comando o una richiesta.
class CommandResult extends ServerMessage {
  const CommandResult({required this.id, required this.ok, this.error});

  final int id;
  final bool ok;
  final String? error;
}

/// Il PC non accetta il collegamento e lo chiude.
class Refused extends ServerMessage {
  const Refused(this.reason);

  final String reason;

  /// Una delle due app va aggiornata.
  bool get wrongVersion => reason == 'version';
}

/// Cosa è in proiezione.
@immutable
class LiveState {
  const LiveState({required this.rev, required this.black, this.live});

  factory LiveState._(Map<String, dynamic> json) => LiveState(
    rev: json['rev'] as int,
    black: json['black'] as bool,
    live: switch (json['live']) {
      final Map<String, dynamic> live => LiveItem._(live),
      _ => null,
    },
  );

  /// Cresce a ogni cambio.
  final int rev;
  final bool black;
  final LiveItem? live;

  /// La slide da mostrare: `null` se lo schermo deve restare nero.
  LiveSlide? get visible => black ? null : live?.slide;
}

enum LiveKind { song, chapter }

@immutable
class LiveItem {
  const LiveItem({
    this.kind,
    required this.title,
    required this.subtitle,
    required this.slides,
    required this.index,
  });

  factory LiveItem._(Map<String, dynamic> json) => LiveItem(
    kind: LiveKind.values.asNameMap()[json['kind']],
    title: json['title'] as String,
    subtitle: json['subtitle'] as String,
    slides: [
      for (final slide in json['slides'] as List<dynamic>)
        LiveSlide._(slide as Map<String, dynamic>),
    ],
    index: json['index'] as int,
  );

  /// `null` se nel frattempo è stato eliminato dalla libreria.
  final LiveKind? kind;
  final String title;
  final String subtitle;
  final List<LiveSlide> slides;
  final int index;

  LiveSlide get slide => slides[index];

  /// La slide "Dopo", se c'è.
  LiveSlide? get next => index + 1 < slides.length ? slides[index + 1] : null;
}

@immutable
class LiveSlide {
  const LiveSlide({required this.label, required this.text, this.reference});

  factory LiveSlide._(Map<String, dynamic> json) => LiveSlide(
    label: json['label'] as String,
    text: json['text'] as String,
    reference: json['reference'] as String?,
  );

  final String label;
  final String text;

  /// Per i versetti, per esempio "Giovanni 3:16".
  final String? reference;

  @override
  bool operator ==(Object other) =>
      other is LiveSlide &&
      other.label == label &&
      other.text == text &&
      other.reference == reference;

  @override
  int get hashCode => Object.hash(label, text, reference);
}
