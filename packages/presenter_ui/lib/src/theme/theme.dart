import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';
import 'colors.dart';
import 'shape.dart';

const _fontFamily = 'packages/presenter_ui/Figtree';

/// Il carattere di Windows: non va incluso nell'app.
const _deskFontFamily = 'Segoe UI';

/// Le scelte di aspetto dell'utente.
@immutable
class Appearance {
  const Appearance({
    this.look = AppLook.classic,
    this.brightness = Brightness.dark,
    this.tint = Tint.petrol,
    this.accent = Accent.peach,
    this.transparentPanels = false,
    this.speed = MotionSpeed.normal,
  });

  final AppLook look;
  final Brightness brightness;
  final Tint tint;
  final Accent accent;
  final bool transparentPanels;
  final MotionSpeed speed;

  Appearance copyWith({
    AppLook? look,
    Brightness? brightness,
    Tint? tint,
    Accent? accent,
    bool? transparentPanels,
    MotionSpeed? speed,
  }) => Appearance(
    look: look ?? this.look,
    brightness: brightness ?? this.brightness,
    tint: tint ?? this.tint,
    accent: accent ?? this.accent,
    transparentPanels: transparentPanels ?? this.transparentPanels,
    speed: speed ?? this.speed,
  );

  @override
  bool operator ==(Object other) =>
      other is Appearance &&
      other.look == look &&
      other.brightness == brightness &&
      other.tint == tint &&
      other.accent == accent &&
      other.transparentPanels == transparentPanels &&
      other.speed == speed;

  @override
  int get hashCode =>
      Object.hash(look, brightness, tint, accent, transparentPanels, speed);
}

/// Porta colori e scelte di aspetto dentro il tema di Material.
@immutable
class PresenterTheme extends ThemeExtension<PresenterTheme> {
  const PresenterTheme({
    this.shape = const Shape(AppLook.classic),
    required this.colors,
    required this.transparentPanels,
    required this.speed,
  });

  final Shape shape;
  final PresenterColors colors;
  final bool transparentPanels;
  final MotionSpeed speed;

  static PresenterTheme of(BuildContext context) =>
      Theme.of(context).extension<PresenterTheme>()!;

  @override
  PresenterTheme copyWith({
    Shape? shape,
    PresenterColors? colors,
    bool? transparentPanels,
    MotionSpeed? speed,
  }) => PresenterTheme(
    shape: shape ?? this.shape,
    colors: colors ?? this.colors,
    transparentPanels: transparentPanels ?? this.transparentPanels,
    speed: speed ?? this.speed,
  );

  @override
  PresenterTheme lerp(PresenterTheme? other, double t) => other == null
      ? this
      : PresenterTheme(
          shape: t < 0.5 ? shape : other.shape,
          colors: PresenterColors.lerp(colors, other.colors, t),
          transparentPanels: t < 0.5
              ? transparentPanels
              : other.transparentPanels,
          speed: t < 0.5 ? speed : other.speed,
        );
}

extension PresenterContext on BuildContext {
  PresenterColors get colors => PresenterTheme.of(this).colors;
  Shape get shape => PresenterTheme.of(this).shape;

  /// Durate già corrette per la velocità scelta e per "riduci animazioni". Da
  /// scrivania i riquadri non si muovono: tutto è subito al suo posto.
  MotionScale get motion => MotionScale(
    MediaQuery.disableAnimationsOf(this) || shape.isDesk
        ? 0
        : PresenterTheme.of(this).speed.factor,
  );
}

/// Il tema completo da passare a `MaterialApp`.
ThemeData presenterTheme(Appearance appearance) {
  _registerFontLicense();
  final shape = Shape(appearance.look);
  final colors = shape.isDesk
      ? PresenterColors.desk(appearance.brightness, appearance.tint)
      : PresenterColors.of(
          appearance.brightness,
          appearance.tint,
          appearance.accent,
        );
  return ThemeData(
    brightness: appearance.brightness,
    fontFamily: shape(_fontFamily, _deskFontFamily),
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
      cursorColor: colors.highlight,
      selectionColor: colors.highlight.withValues(alpha: 0.35),
      selectionHandleColor: colors.highlight,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(colors.line),
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(3),
    ),
    extensions: [
      PresenterTheme(
        shape: shape,
        colors: colors,
        // Da scrivania sotto ai riquadri non c'è nulla da far vedere.
        transparentPanels: appearance.transparentPanels && !shape.isDesk,
        speed: appearance.speed,
      ),
    ],
  );
}

/// Applica le scritte dell'aspetto scelto. Va nel `builder` di `MaterialApp`,
/// così vale anche per menu e finestre.
class LookScope extends StatelessWidget {
  const LookScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => context.shape.isDesk
      ? MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: DeskTextScaler(MediaQuery.textScalerOf(context)),
          ),
          child: child,
        )
      : child;
}

/// Stili di testo del mockup, senza colore né carattere: quello lo mette il
/// tema.
abstract final class TextStyles {
  static const body = TextStyle(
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
