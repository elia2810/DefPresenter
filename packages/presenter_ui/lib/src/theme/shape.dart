import 'package:flutter/widgets.dart';

import 'metrics.dart';

/// Quante cose si possono fare. Cambia ciò che si può modificare, mai ciò che è a
/// schermo.
enum AppMode {
  /// Per chi vuole cercare, aprire e proiettare.
  simple('Semplice', AppLook.simple),

  /// Con l'editor dei temi, l'aspetto del singolo canto e più schermi.
  full('Completa', AppLook.desk);

  const AppMode(this.label, this.look);

  final String label;

  /// L'aspetto con cui si comincia.
  final AppLook look;
}

/// L'aspetto dell'app sul PC. Telefoni e tablet usano sempre [simple].
enum AppLook {
  simple,
  desk;

  AppMode get mode => this == simple ? AppMode.simple : AppMode.full;
}

/// Raggi e misure dei componenti, secondo l'aspetto.
///
/// Dove serve una misura che riguarda un solo componente la si chiede sul posto
/// con [call]: prima quella di [AppLook.simple], poi quella di [AppLook.desk].
@immutable
class Shape {
  const Shape(this.look);

  final AppLook look;

  /// Righe basse e bordi al posto delle ombre.
  bool get isDesk => look == AppLook.desk;

  T call<T>(T classic, T desk) => isDesk ? desk : classic;

  double get panel => this(Metrics.panelRadius, 0);
  double get block => this(Metrics.blockRadius, 0);
  double get card => this(Metrics.blockRadius, _small);
  double get input => this(Metrics.rowRadius, _small);
  double get field => this(Metrics.fieldRadius, _small);
  double get row => this(Metrics.rowRadius, 0);
  double get small => this(Metrics.smallRadius, _small);
  double get cell => this(Metrics.cellRadius, 0);

  /// I riquadri che si aprono sopra al resto.
  double get popover => this(20, 5);
  double get dialog => this(Metrics.panelRadius, 7);

  /// Altezza di pulsanti, selettori e campi.
  double get control => this(Metrics.touch, 28);

  static const _small = 3.0;
}

/// Le scritte dell'aspetto da scrivania: più piccole, con meno differenza tra
/// una misura e l'altra. Si somma alla scala scelta in Windows.
@immutable
class DeskTextScaler extends TextScaler {
  const DeskTextScaler(this.system);

  final TextScaler system;

  @override
  double scale(double fontSize) => system.scale(
    fontSize <= 12 ? fontSize : 12 + (fontSize - 14).clamp(0, 200) * 0.45,
  );

  @override
  // Da implementare finché esiste in TextScaler.
  // ignore: deprecated_member_use
  double get textScaleFactor => scale(16) / 16;

  @override
  bool operator ==(Object other) =>
      other is DeskTextScaler && other.system == system;

  @override
  int get hashCode => Object.hash(DeskTextScaler, system);
}
