import 'package:flutter/animation.dart';

/// Velocità delle animazioni scelta dall'utente.
enum MotionSpeed {
  slow('Lente', 1.8),
  normal('Normali', 1),
  fast('Rapide', 0.55);

  const MotionSpeed(this.label, this.factor);

  final String label;
  final double factor;
}

/// Curve e durate del mockup.
abstract final class Motion {
  /// Curva principale, con un leggero rimbalzo finale.
  static const standard = Cubic(0.05, 0.9, 0.1, 1.04);

  /// Rimbalzo più marcato, per ciò che si ingrandisce al passaggio.
  static const pop = Cubic(0.05, 0.9, 0.1, 1.4);
  static const knob = Cubic(0.05, 0.9, 0.1, 1.3);
  static const verseCurve = Cubic(0.05, 0.9, 0.1, 1.02);

  /// Ciò che entra sulla pagina: arriva da destra, veloce, e si posa.
  static const enter = Cubic(0.12, 0.86, 0.22, 1);
  static const enterFrom = 60.0;

  /// I nomi in alto, quando si cambia sezione.
  static const names = Duration(milliseconds: 600);
  static const glide = Cubic(0.32, 0.72, 0, 1);

  /// Pannelli che si spostano.
  static const panel = Duration(milliseconds: 420);

  /// Cambio strofa in modalità Canto.
  static const verse = Duration(milliseconds: 700);

  /// Pannelli e finestre che si aprono.
  static const open = Duration(milliseconds: 420);

  /// Righe e blocchi che entrano uno dopo l'altro.
  static const rise = Duration(milliseconds: 420);
  static const riseStep = Duration(milliseconds: 22);

  /// Dopo questo elemento, tutti entrano insieme.
  static const riseMaxSteps = 5;

  /// Menu e riquadri accanto a un pulsante.
  static const popover = Duration(milliseconds: 400);

  /// Finestre al centro.
  static const dialog = Duration(milliseconds: 500);

  /// L'elenco che raggiunge ciò che è a schermo.
  static const follow = Duration(milliseconds: 400);

  /// La riga che scorre sul QR, avanti o indietro.
  static const scan = Duration(milliseconds: 1400);

  /// Il puntino mentre si cerca il PC.
  static const pulse = Duration(milliseconds: 700);

  /// Dissolvenza tra due slide sul proiettore: breve, non fa aspettare.
  static const slide = Duration(milliseconds: 180);

  /// Dissolvenza tra due sfondi sul proiettore.
  static const backdrop = Duration(milliseconds: 600);

  /// Colori al passaggio e alla selezione.
  static const color = Duration(milliseconds: 300);
  static const hover = Duration(milliseconds: 350);

  /// Quanto possono distare due clic perché valgano come uno doppio: lo stesso
  /// tempo che usa Windows.
  static const doubleClick = Duration(milliseconds: 500);
}

/// Applica la velocità scelta. Con fattore 0 si va subito allo stato finale.
class MotionScale {
  const MotionScale(this.factor);

  final double factor;

  bool get reduced => factor == 0;

  Duration call(Duration duration) => duration * factor;

  /// Per i ritocchi brevi, che non seguono la velocità ma rispettano
  /// "riduci animazioni".
  Duration fixed(Duration duration) => reduced ? Duration.zero : duration;
}
