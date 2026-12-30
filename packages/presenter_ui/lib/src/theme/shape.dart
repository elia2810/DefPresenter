import 'package:flutter/widgets.dart';

import 'metrics.dart';

/// Quante cose si possono fare. Cambia ciò che si può modificare, mai ciò che è a
/// schermo.
enum AppMode {
  /// Per chi vuole cercare, aprire e proiettare.
  simple('Semplice'),

  /// Con l'editor dei temi, l'aspetto del singolo canto e più schermi.
  full('Completa');

  const AppMode(this.label);

  final String label;
}

/// L'aspetto dell'app sul PC. Telefoni e tablet usano sempre [simple].
enum AppLook {
  /// La Semplice: nomi grandi, schede tonde e tanto spazio.
  simple('Metro', AppMode.simple),

  /// La Completa: le stesse forme, più fitte.
  metro('Metro', AppMode.full),

  /// La Completa con i riquadri a filo e le schede in alto.
  desk('Da scrivania', AppMode.full);

  const AppLook(this.label, this.mode);

  final String label;
  final AppMode mode;
}

/// Raggi e misure dei componenti, secondo l'aspetto.
///
/// Dove serve una misura che riguarda un solo componente la si chiede sul posto
/// con [call].
@immutable
class Shape {
  const Shape(this.look);

  final AppLook look;

  /// Righe basse e scritte piccole, per vedere tante cose insieme.
  bool get isDense => look != AppLook.simple;

  /// Riquadri a filo, con i bordi al posto degli angoli tondi.
  bool get isFlat => look == AppLook.desk;

  /// La misura della Semplice, quella della Completa e, se è diversa, quella dei
  /// riquadri a filo.
  T call<T>(T simple, T dense, [T? flat]) => switch (look) {
    AppLook.simple => simple,
    AppLook.metro => dense,
    AppLook.desk => flat ?? dense,
  };

  double get panel => this(Metrics.panelRadius, 20, 0);
  double get block => this(Metrics.panelRadius, 16, 0);
  double get card => this(Metrics.cardRadius, 16, _flat);
  double get input => this(Metrics.cardRadius, 15, _flat);

  /// Pulsanti e campi: tondi del tutto.
  double get field => this(Metrics.buttonRadius, 15, _flat);
  double get row => this(Metrics.cardRadius, 12, 0);
  double get small => this(Metrics.smallRadius, 15, _flat);
  double get cell => this(Metrics.cellRadius, 9, 0);

  /// Le slide piccole e i disegni dentro a una scheda.
  double get picture => this(Metrics.pictureRadius, 12, 0);

  /// I riquadri che si aprono sopra al resto.
  double get popover => this(28, 18, 5);
  double get dialog => this(40, 28, 7);

  /// Altezza di pulsanti, selettori e campi.
  double get control => this(Metrics.touch, 30, 28);

  static const _flat = 3.0;
}

/// Le scritte della Completa: più piccole, con meno differenza tra una misura e
/// l'altra. Si somma alla scala scelta in Windows.
@immutable
class DenseTextScaler extends TextScaler {
  const DenseTextScaler(this.system);

  final TextScaler system;

  @override
  double scale(double fontSize) => system.scale(
    fontSize <= 12 ? fontSize : 12 + (fontSize - 12).clamp(0, 200) * 0.5,
  );

  @override
  // Da implementare finché esiste in TextScaler.
  // ignore: deprecated_member_use
  double get textScaleFactor => scale(16) / 16;

  @override
  bool operator ==(Object other) =>
      other is DenseTextScaler && other.system == system;

  @override
  int get hashCode => Object.hash(DenseTextScaler, system);
}
