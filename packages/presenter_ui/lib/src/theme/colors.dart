import 'dart:ui';

import 'package:flutter/foundation.dart';

import 'oklch.dart';
import 'shape.dart';
import 'verse_kind.dart';

/// Tinta da cui derivano tutti i colori neutri.
enum Tint {
  petrol('Petrolio', 218, 1),
  night('Blu notte', 268, 1.25),
  plum('Prugna', 345, 1),
  graphite('Grafite', 218, 0.12);

  const Tint(this.label, this.hue, this.saturation);

  final String label;
  final double hue;
  final double saturation;

  /// Il campione mostrato nelle impostazioni.
  Color sample(Brightness brightness) => oklch(
    brightness == Brightness.dark ? 0.5 : 0.72,
    0.075 * saturation,
    hue,
  );
}

/// Colore in evidenza.
enum Accent {
  peach('Pesca', Color(0xFFFFC9AD), Color(0xFFA8431A)),
  sky('Cielo', Color(0xFFA9D4FF), Color(0xFF1B5FA8)),
  mint('Menta', Color(0xFFA8E0C8), Color(0xFF0F6B4C)),
  lilac('Lilla', Color(0xFFD6C6FF), Color(0xFF5B3FB0));

  const Accent(this.label, this.dark, this.light);

  final String label;
  final Color dark;
  final Color light;

  Color of(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// Gruppi di libri della Bibbia, ognuno con la sua tinta.
enum BookGroup {
  pentateuch('Pentateuco', 200),
  history('Storici', 245),
  poetry('Poetici', 290),
  majorProphets('Profeti maggiori', 335),
  minorProphets('Profeti minori', 15),
  gospelsAndActs('Vangeli e Atti', 60),
  paul('Lettere di Paolo', 105),
  otherLetters('Altre lettere e Apocalisse', 160);

  const BookGroup(this.label, this.hue);

  final String label;
  final double hue;
}

/// Le caselle della tavola sul PC. Capitoli e versetti hanno la tinta del libro.
enum CellShade { book, chapter, verse, selected }

/// Tutti i colori dell'interfaccia per una combinazione di tema, tinta e accento.
@immutable
class PresenterColors {
  const PresenterColors({
    this.look = AppLook.classic,
    required this.brightness,
    required this.sky,
    required this.far,
    required this.middle,
    required this.near,
    required this.moon,
    required this.panel,
    required this.card,
    required this.cardHover,
    Color? field,
    required this.ink,
    required this.muted,
    required this.line,
    required this.accent,
    required this.onAccent,
    Color? highlight,
    Color? live,
    Color? onLive,
    Color? liveCard,
    required this.bookInk,
    required this.shadow,
  }) : field = field ?? card,
       highlight = highlight ?? accent,
       live = live ?? accent,
       onLive = onLive ?? onAccent,
       liveCard = liveCard ?? live ?? accent;

  factory PresenterColors.of(Brightness brightness, Tint tint, Accent accent) {
    final dark = brightness == Brightness.dark;
    Color tone(double l, double c) => oklch(l, c * tint.saturation, tint.hue);
    if (dark) {
      return PresenterColors(
        brightness: brightness,
        sky: tone(0.40, 0.060),
        far: tone(0.36, 0.052),
        middle: tone(0.315, 0.043),
        near: tone(0.265, 0.036),
        moon: const Color(0xFFF6DCCB),
        panel: tone(0.245, 0.030),
        card: tone(0.31, 0.036),
        cardHover: tone(0.375, 0.044),
        ink: oklch(0.965, 0.006, tint.hue),
        muted: tone(0.78, 0.026),
        line: tone(0.38, 0.040),
        accent: accent.dark,
        onAccent: const Color(0xFF16252B),
        bookInk: const Color(0xFFF3F8F8),
        shadow: const Color(0x73030A0E),
      );
    }
    return PresenterColors(
      brightness: brightness,
      sky: tone(0.87, 0.042),
      far: tone(0.79, 0.050),
      middle: tone(0.70, 0.060),
      near: tone(0.60, 0.066),
      moon: const Color(0xFFFFF6EC),
      panel: const Color(0xFFFFFFFF),
      card: tone(0.96, 0.008),
      cardHover: tone(0.925, 0.014),
      ink: tone(0.25, 0.030),
      muted: tone(0.47, 0.030),
      line: tone(0.89, 0.014),
      accent: accent.light,
      onAccent: const Color(0xFFFFFFFF),
      bookInk: const Color(0xFF10252C),
      shadow: const Color(0x40102837),
    );
  }

  /// Da scrivania: grigi neutri, la tinta per ciò che è scelto e la ruggine
  /// dell'icona solo per ciò che è in proiezione.
  factory PresenterColors.desk(Brightness brightness, Tint tint) {
    final dark = brightness == Brightness.dark;
    Color tone(double l, double c) => oklch(l, c * tint.saturation, tint.hue);
    final background = Color(dark ? 0xFF0C0E0F : 0xFFC3CACE);
    return PresenterColors(
      look: AppLook.desk,
      brightness: brightness,
      sky: background,
      far: Color(dark ? 0xFF15181A : 0xFFB6BEC3),
      middle: Color(dark ? 0xFF121517 : 0xFFA9B2B8),
      near: Color(dark ? 0xFF0F1113 : 0xFF9CA6AD),
      moon: Color(dark ? 0xFF343B3F : 0xFFF0F3F4),
      panel: Color(dark ? 0xFF1A1D1F : 0xFFFFFFFF),
      card: Color(dark ? 0xFF22272A : 0xFFF0F3F4),
      cardHover: Color(dark ? 0xFF2C3336 : 0xFFE4E9EB),
      field: Color(dark ? 0xFF111314 : 0xFFFFFFFF),
      ink: Color(dark ? 0xFFE8EBEC : 0xFF192024),
      muted: Color(dark ? 0xFFA0AAAE : 0xFF55626A),
      line: Color(dark ? 0xFF3A4246 : 0xFFC9D1D5),
      accent: dark ? tone(0.40, 0.062) : tone(0.46, 0.070),
      onAccent: Color(dark ? 0xFFF2F7F8 : 0xFFFFFFFF),
      highlight: dark ? tone(0.72, 0.080) : tone(0.46, 0.070),
      live: Color(dark ? 0xFFE2703A : 0xFFBD4A18),
      onLive: Color(dark ? 0xFF1A0C05 : 0xFFFFFFFF),
      liveCard: Color(dark ? 0xFF3A2219 : 0xFFFBE5DB),
      bookInk: Color(dark ? 0xFFE8EBEC : 0xFF192024),
      shadow: Color(dark ? 0x80000000 : 0x40102837),
    );
  }

  /// Copre l'app dietro a una finestra, uguale con ogni tema.
  static const veil = Color(0x8C030A0E);

  final AppLook look;
  final Brightness brightness;

  /// Il fondo, dietro alle forme dello sfondo.
  final Color sky;

  /// Le tre profondità dello sfondo, dalla più lontana alla più vicina.
  final Color far;
  final Color middle;
  final Color near;
  final Color moon;

  final Color panel;
  final Color card;
  final Color cardHover;

  /// Il fondo dei campi da compilare.
  final Color field;
  final Color ink;
  final Color muted;
  final Color line;

  /// Ciò che è scelto, e il pulsante principale.
  final Color accent;
  final Color onAccent;

  /// Come [accent], per contorni e scritte sopra a un pannello.
  final Color highlight;

  /// Ciò che è in proiezione, e il fondo del blocco a schermo.
  final Color live;
  final Color onLive;
  final Color liveCard;

  /// Testo sopra il colore di un gruppo di libri.
  final Color bookInk;
  final Color shadow;

  Color book(BookGroup group) =>
      oklch(brightness == Brightness.dark ? 0.41 : 0.88, 0.055, group.hue);

  /// Una casella della tavola sul PC. Senza [group] è neutra.
  Color cell(BookGroup? group, CellShade shade, {bool hovered = false}) {
    final dark = brightness == Brightness.dark;
    if (look == AppLook.desk) {
      if (shade == CellShade.selected) return accent;
      // Solo i libri hanno la tinta del gruppo, appena accennata.
      if (shade != CellShade.book || group == null) {
        return hovered ? line : cardHover;
      }
      final shift = !hovered
          ? 0.0
          : dark
          ? 0.07
          : -0.05;
      return oklch((dark ? 0.315 : 0.905) + shift, 0.04, group.hue);
    }
    final (lightness, chroma) = switch (shade) {
      CellShade.book => dark ? (0.45, 0.085) : (0.85, 0.075),
      CellShade.chapter => dark ? (0.37, 0.085) : (0.79, 0.085),
      CellShade.verse => dark ? (0.52, 0.085) : (0.91, 0.055),
      CellShade.selected => dark ? (0.20, 0.040) : (0.99, 0.010),
    };
    final shift = !hovered
        ? 0.0
        : dark
        ? 0.07
        : -0.05;
    return oklch(
      lightness + shift,
      group == null ? 0.012 : chroma,
      group?.hue ?? 218,
    );
  }

  /// Il fondo dell'etichetta di una parte del canto. Senza [kind] è neutro.
  Color verse(VerseKind? kind, {bool hovered = false}) {
    if (kind == null) return hovered ? line : cardHover;
    final dark = brightness == Brightness.dark;
    final shift = !hovered
        ? 0.0
        : dark
        ? 0.07
        : -0.05;
    return oklch((dark ? 0.45 : 0.86) + shift, dark ? 0.085 : 0.07, kind.hue);
  }

  /// Lo stesso colore, per un segno piccolo o una scritta su un pannello.
  Color verseMark(VerseKind? kind) => switch ((kind, brightness)) {
    (null, _) => muted,
    (final kind?, Brightness.dark) => oklch(0.78, 0.095, kind.hue),
    (final kind?, Brightness.light) => oklch(0.48, 0.11, kind.hue),
  };

  /// Le tinte delle categorie dei canti, abbastanza diverse tra vicine.
  static const _categories = [
    60.0,
    300.0,
    20.0,
    160.0,
    245.0,
    105.0,
    200.0,
    340.0,
  ];

  /// Il segno di una categoria, dato il numero del suo colore.
  Color category(int? number) {
    if (number == null) return muted;
    final hue = _categories[number % _categories.length];
    return brightness == Brightness.dark
        ? oklch(0.76, 0.115, hue)
        : oklch(0.58, 0.13, hue);
  }

  static PresenterColors lerp(PresenterColors a, PresenterColors b, double t) {
    Color mix(Color Function(PresenterColors) of) =>
        Color.lerp(of(a), of(b), t)!;
    return PresenterColors(
      look: t < 0.5 ? a.look : b.look,
      brightness: t < 0.5 ? a.brightness : b.brightness,
      sky: mix((c) => c.sky),
      far: mix((c) => c.far),
      middle: mix((c) => c.middle),
      near: mix((c) => c.near),
      moon: mix((c) => c.moon),
      panel: mix((c) => c.panel),
      card: mix((c) => c.card),
      cardHover: mix((c) => c.cardHover),
      field: mix((c) => c.field),
      ink: mix((c) => c.ink),
      muted: mix((c) => c.muted),
      line: mix((c) => c.line),
      accent: mix((c) => c.accent),
      onAccent: mix((c) => c.onAccent),
      highlight: mix((c) => c.highlight),
      live: mix((c) => c.live),
      onLive: mix((c) => c.onLive),
      liveCard: mix((c) => c.liveCard),
      bookInk: mix((c) => c.bookInk),
      shadow: mix((c) => c.shadow),
    );
  }
}
