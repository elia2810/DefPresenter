import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';
import 'colors.dart';

const _fontFamily = 'packages/presenter_ui/Figtree';

/// Le scelte di aspetto dell'utente.
@immutable
class Appearance {
  const Appearance({
    this.brightness = Brightness.dark,
    this.tint = Tint.petrol,
    this.accent = Accent.peach,
    this.transparentPanels = false,
    this.speed = MotionSpeed.normal,
  });

  final Brightness brightness;
  final Tint tint;
  final Accent accent;
  final bool transparentPanels;
  final MotionSpeed speed;

  Appearance copyWith({
    Brightness? brightness,
    Tint? tint,
    Accent? accent,
    bool? transparentPanels,
    MotionSpeed? speed,
  }) => Appearance(
    brightness: brightness ?? this.brightness,
    tint: tint ?? this.tint,
    accent: accent ?? this.accent,
    transparentPanels: transparentPanels ?? this.transparentPanels,
    speed: speed ?? this.speed,
  );

  @override
  bool operator ==(Object other) =>
      other is Appearance &&
      other.brightness == brightness &&
      other.tint == tint &&
      other.accent == accent &&
      other.transparentPanels == transparentPanels &&
      other.speed == speed;

  @override
  int get hashCode =>
      Object.hash(brightness, tint, accent, transparentPanels, speed);
}

/// Porta colori e scelte di aspetto dentro il tema di Material.
@immutable
class PresenterTheme extends ThemeExtension<PresenterTheme> {
  const PresenterTheme({
    required this.colors,
    required this.transparentPanels,
    required this.speed,
  });

  final PresenterColors colors;
  final bool transparentPanels;
  final MotionSpeed speed;

  static PresenterTheme of(BuildContext context) =>
      Theme.of(context).extension<PresenterTheme>()!;

  @override
  PresenterTheme copyWith({
    PresenterColors? colors,
    bool? transparentPanels,
    MotionSpeed? speed,
  }) => PresenterTheme(
    colors: colors ?? this.colors,
    transparentPanels: transparentPanels ?? this.transparentPanels,
    speed: speed ?? this.speed,
  );

  @override
  PresenterTheme lerp(PresenterTheme? other, double t) => other == null
      ? this
      : PresenterTheme(
          colors: PresenterColors.lerp(colors, other.colors, t),
          transparentPanels: t < 0.5
              ? transparentPanels
              : other.transparentPanels,
          speed: t < 0.5 ? speed : other.speed,
        );
}

extension PresenterContext on BuildContext {
  PresenterColors get colors => PresenterTheme.of(this).colors;

  /// Durate già corrette per la velocità scelta e per "riduci animazioni".
  MotionScale get motion => MotionScale(
    MediaQuery.disableAnimationsOf(this)
        ? 0
        : PresenterTheme.of(this).speed.factor,
  );
}

/// Il tema completo da passare a `MaterialApp`.
ThemeData presenterTheme(Appearance appearance) {
  _registerFontLicense();
  final colors = PresenterColors.of(
    appearance.brightness,
    appearance.tint,
    appearance.accent,
  );
  return ThemeData(
    brightness: appearance.brightness,
    fontFamily: _fontFamily,
    scaffoldBackgroundColor: colors.sky,
    splashFactory: NoSplash.splashFactory,
    colorScheme: ColorScheme.fromSeed(
      seedColor: colors.accent,
      brightness: appearance.brightness,
      primary: colors.accent,
      onPrimary: colors.onAccent,
      surface: colors.panel,
      onSurface: colors.ink,
      onSurfaceVariant: colors.muted,
      outline: colors.line,
    ),
    textTheme: TextTheme(
      bodyMedium: TextStyles.body.copyWith(color: colors.ink),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.accent,
      selectionColor: colors.accent.withValues(alpha: 0.35),
      selectionHandleColor: colors.accent,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(colors.line),
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(3),
    ),
    extensions: [
      PresenterTheme(
        colors: colors,
        transparentPanels: appearance.transparentPanels,
        speed: appearance.speed,
      ),
    ],
  );
}

/// Stili di testo del mockup, senza colore.
abstract final class TextStyles {
  static const body = TextStyle(
    fontFamily: _fontFamily,
    fontSize: 16,
    height: 1.5,
    fontWeight: FontWeight.w400,
    leadingDistribution: TextLeadingDistribution.even,
    letterSpacing: 0,
  );
  static final medium = body.copyWith(fontWeight: FontWeight.w500);
  static final strong = body.copyWith(fontWeight: FontWeight.w600);
  static final rowTitle = strong.copyWith(height: 1.3);
  static final small = body.copyWith(fontSize: 14);
  static final label = small.copyWith(fontWeight: FontWeight.w600);
  static final title = strong.copyWith(fontSize: 28, height: 1.15);
  static final heading = strong.copyWith(fontSize: 22, height: 1.2);
}

bool _licenseRegistered = false;

void _registerFontLicense() {
  if (_licenseRegistered) return;
  _licenseRegistered = true;
  LicenseRegistry.addLicense(() async* {
    const fonts = {
      'Figtree': 'Figtree-OFL',
      'Noto Serif': 'NotoSerif-OFL',
      'Roboto Condensed': 'RobotoCondensed-LICENSE',
    };
    for (final MapEntry(key: name, value: file) in fonts.entries) {
      final text = await rootBundle.loadString(
        'packages/presenter_ui/fonts/$file.txt',
      );
      yield LicenseEntryWithLineBreaks([name], text);
    }
  });
}
