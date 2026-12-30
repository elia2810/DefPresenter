import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'oklch.dart';
import 'shape.dart';
import 'verse_kind.dart';

/// Il fondo dell'app.
enum Ground {
  gray('Grigio scuro', Brightness.dark),
  black('Nero', Brightness.dark),
  light('Chiaro', Brightness.light);

  const Ground(this.label, this.brightness);

  final String label;
  final Brightness brightness;
}

/// Colore in evidenza.
enum Accent {
  peach('Pesca', Color(0xFFFFC9AD), Color(0xFFA8431A)),
  white('Bianco', Color(0xFFF5F5F7), Color(0xFF0B0B10)),
  lime('Lime', Color(0xFFC5E86C), Color(0xFF4F6B00)),
  lilac('Lilla', Color(0xFFD6C6FF), Color(0xFF5B3FB0)),
  pink('Rosa', Color(0xFFFFB3C7), Color(0xFFA82850));

  const Accent(this.label, this.dark, this.light);

  final String label;
  final Color dark;
  final Color light;

  Color of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// La tinta dei disegni dietro alle slide.
enum Tint {
  graphite('Grafite', 268, 0.06),
  night('Blu notte', 268, 1.25),
  plum('Prugna', 345, 1),
  dusk('Tramonto', 45, 1.1);

  const Tint(this.label, this.hue, this.saturation);

  final String label;
  final double hue;
  final double saturation;

  Color _tone(double l, double c) => oklch(l, c * saturation, hue);

  /// Il campione mostrato nelle impostazioni.
  Color get sample => _tone(0.5, 0.075);
}

/// I colori di un disegno, dal più lontano al più vicino. Non seguono il tema
/// dell'app: sullo schermo devono essere sempre gli stessi.
@immutable
class DrawingColors {
  const DrawingColors._({
    required this.sky,
    required this.far,
    required this.middle,
    required this.near,
  });

  factory DrawingColors.of(Tint tint) => DrawingColors._(
    sky: tint._tone(0.40, 0.060),
    far: tint._tone(0.36, 0.052),
    middle: tint._tone(0.315, 0.043),
    near: tint._tone(0.265, 0.036),
  );

  final Color sky;
  final Color far;
  final Color middle;
  final Color near;

  /// La luna e le stelle.
  static const moon = Color(0xFFF6DCCB);

  @override
  bool operator ==(Object other) =>
      other is DrawingColors && other.sky == sky && other.near == near;

  @override
  int get hashCode => Object.hash(sky, near);
}

/// Gruppi di libri della Bibbia, ognuno con la sua tinta.
enum BookGroup {
  pentateuch('Pentateuco', 85),
  history('Storici', 262),
  poetry('Poetici', 300),
  majorProphets('Profeti maggiori', 335),
  minorProphets('Profeti minori', 15),
  gospelsAndActs('Vangeli e Atti', 50),
  paul('Lettere di Paolo', 115),
  otherLetters('Altre lettere e Apocalisse', 145);

  const BookGroup(this.label, this.hue);

  final String label;
  final double hue;
}

/// Tutti i colori dell'interfaccia, per un fondo e un colore in evidenza.
@immutable
class PresenterColors {
  const PresenterColors._({
    required this.look,
    required this.ground,
    required this.page,
    required this.panel,
    required this.card,
    required this.cardHover,
    required this.field,
    required this.ink,
    required this.muted,
    required this.faint,
    required this.line,
    required this.accent,
    required this.onAccent,
    required this.live,
    required this.onLive,
    required this.liveCard,
    required this.shadow,
    required this.veil,
    this._inPanel,
  });

  factory PresenterColors.of(Ground ground, Accent accent, AppLook look) {
    final light = ground == Ground.light;
    final color = accent.of(ground.brightness);
    final onColor = Color(light ? 0xFFFFFFFF : 0xFF0B0B10);
    final ink = Color(light ? 0xFF0B0B10 : 0xFFF5F5F7);
    // Dal fondo a ciò che sta più in alto.
    final tones = look == AppLook.simple
        ? switch (ground) {
            Ground.gray => const (
              page: 0xFF1A1A1C,
              panel: 0xFF252528,
              card: 0xFF303034,
              hover: 0xFF3E3E43,
              line: 0xFF3E3E43,
              muted: 0xFFADADB6,
              faint: 0xFF85858D,
            ),
            Ground.black => const (
              page: 0xFF000000,
              panel: 0xFF141416,
              card: 0xFF1C1C1F,
              hover: 0xFF2A2A2E,
              line: 0xFF2A2A2E,
              muted: 0xFFA1A1AB,
              faint: 0xFF77777F,
            ),
            Ground.light => const (
              page: 0xFFFFFFFF,
              panel: 0xFFF2F2F4,
              card: 0xFFE6E6EA,
              hover: 0xFFD9D9DE,
              line: 0xFFD9D9DE,
              muted: 0xFF5C5C68,
              faint: 0xFF72727B,
            ),
          }
        : switch (ground) {
            Ground.gray => const (
              page: 0xFF1A1A1C,
              panel: 0xFF252528,
              card: 0xFF2C2C30,
              hover: 0xFF333338,
              line: 0xFF3E3E43,
              muted: 0xFFADADB6,
              faint: 0xFF85858D,
            ),
            Ground.black => const (
              page: 0xFF000000,
              panel: 0xFF141416,
              card: 0xFF1C1C1F,
              hover: 0xFF232327,
              line: 0xFF2F2F34,
              muted: 0xFFA1A1AB,
              faint: 0xFF77777F,
            ),
            Ground.light => const (
              page: 0xFFFFFFFF,
              panel: 0xFFF2F2F4,
              card: 0xFFE8E8EC,
              hover: 0xFFDFDFE4,
              line: 0xFFD0D0D6,
              muted: 0xFF5C5C68,
              faint: 0xFF72727B,
            ),
          };
    // Nella Completa il colore è solo di ciò che è in proiezione: ciò che è
    // scelto resta grigio.
    final chosen = switch (ground) {
      Ground.gray => const Color(0xFF4A4A51),
      Ground.black => const Color(0xFF3A3A40),
      Ground.light => const Color(0xFFFFFFFF),
    };
    final simple = look == AppLook.simple;
    final panel = Color(tones.panel);
    return PresenterColors._(
      look: look,
      ground: ground,
      page: Color(tones.page),
      panel: panel,
      card: Color(tones.card),
      cardHover: Color(tones.hover),
      field: Color(simple ? tones.card : tones.hover),
      ink: ink,
      muted: Color(tones.muted),
      faint: Color(tones.faint),
      line: Color(tones.line),
      accent: simple ? color : chosen,
      onAccent: simple
          ? onColor
          : light
          ? ink
          : const Color(0xFFFFFFFF),
      live: color,
      onLive: onColor,
      // Nei riquadri a filo il testo in proiezione resta leggibile come prima.
      liveCard: look == AppLook.desk
          ? Color.alphaBlend(color.withValues(alpha: 0.16), panel)
          : color,
      shadow: Color(light ? 0x33101018 : 0x73000000),
      veil: Color(light ? 0x66000000 : 0xC2000000),
    );
  }

  final AppLook look;
  final Ground ground;

  Brightness get brightness => ground.brightness;

  /// Il fondo della finestra, sotto ai riquadri.
  final Color page;
  final Color panel;
  final Color card;
  final Color cardHover;

  /// Il fondo dei campi da compilare.
  final Color field;
  final Color ink;
  final Color muted;

  /// I nomi delle sezioni che non si stanno guardando. Solo per scritte grandi.
  final Color faint;
  final Color line;

  /// Ciò che è scelto.
  final Color accent;
  final Color onAccent;

  /// Il colore in evidenza: ciò che è in proiezione, il pulsante principale, le
  /// scritte da notare.
  final Color live;
  final Color onLive;

  /// Il fondo del blocco a schermo.
  final Color liveCard;
  final Color shadow;

  /// Copre l'app dietro a una finestra.
  final Color veil;

  /// Gli stessi colori per ciò che sta direttamente sulla pagina, senza un
  /// riquadro sotto: le schede sono scure quanto un riquadro.
  PresenterColors get onPage => _inPanel != null
      ? this
      : PresenterColors._(
          inPanel: this,
          look: look,
          ground: ground,
          page: page,
          panel: panel,
          card: panel,
          cardHover: card,
          field: panel,
          ink: ink,
          muted: muted,
          faint: faint,
          line: line,
          accent: accent,
          onAccent: onAccent,
          live: live,
          onLive: onLive,
          liveCard: liveCard,
          shadow: shadow,
          veil: veil,
        );

  /// Il PC non risponde.
  Color get lost => _dark ? const Color(0xFFFF453A) : const Color(0xFFD70015);

  final PresenterColors? _inPanel;

  /// Al contrario di [onPage]: ciò che sta dentro a un riquadro.
  PresenterColors get inPanel => _inPanel ?? this;

  bool get _dark => brightness == Brightness.dark;

  /// Quanto cambia un colore passandoci sopra.
  double _lift(bool hovered) => !hovered
      ? 0
      : _dark
      ? 0.07
      : -0.05;

  /// La casella di un libro. Senza [group] è neutra.
  Color book(BookGroup? group, {bool hovered = false}) => group == null
      ? (hovered ? cardHover : card)
      : _dark
      ? oklch(0.3 + _lift(hovered), 0.07, group.hue)
      : oklch(0.88 + _lift(hovered), 0.06, group.hue);

  /// Il fondo dell'etichetta di una parte del canto. Senza [kind] è neutro.
  Color verse(VerseKind? kind, {bool hovered = false}) =>
      hovered ? cardHover : card;

  /// Il colore di una parte del canto, per un segno piccolo o una scritta.
  Color verseMark(VerseKind? kind) => switch (kind) {
    null => muted,
    _ => _dark ? oklch(0.79, 0.105, kind.hue) : oklch(0.48, 0.14, kind.hue),
  };

  /// Le tinte delle categorie dei canti, abbastanza diverse tra vicine.
  static const _categories = [
    60.0,
    300.0,
    20.0,
    150.0,
    262.0,
    105.0,
    340.0,
    85.0,
  ];

  /// Il segno di una categoria, dato il numero del suo colore.
  Color category(int? number) {
    if (number == null) return muted;
    final hue = _categories[number % _categories.length];
    return _dark ? oklch(0.76, 0.115, hue) : oklch(0.58, 0.13, hue);
  }

  static PresenterColors lerp(PresenterColors a, PresenterColors b, double t) {
    Color mix(Color Function(PresenterColors) of) =>
        Color.lerp(of(a), of(b), t)!;
    return PresenterColors._(
      look: t < 0.5 ? a.look : b.look,
      ground: t < 0.5 ? a.ground : b.ground,
      page: mix((c) => c.page),
      panel: mix((c) => c.panel),
      card: mix((c) => c.card),
      cardHover: mix((c) => c.cardHover),
      field: mix((c) => c.field),
      ink: mix((c) => c.ink),
      muted: mix((c) => c.muted),
      faint: mix((c) => c.faint),
      line: mix((c) => c.line),
      accent: mix((c) => c.accent),
      onAccent: mix((c) => c.onAccent),
      live: mix((c) => c.live),
      onLive: mix((c) => c.onLive),
      liveCard: mix((c) => c.liveCard),
      shadow: mix((c) => c.shadow),
      veil: mix((c) => c.veil),
    );
  }
}
