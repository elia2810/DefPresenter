import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../motion/motion.dart';
import 'colors.dart';
import 'shape.dart';

const _fontFamily = 'packages/presenter_ui/Figtree';

/// Il carattere di Windows, per i riquadri a filo: non va incluso nell'app.
const _flatFontFamily = 'Segoe UI';

/// Le scelte di aspetto dell'utente.
@immutable
class Appearance {
  const Appearance({
    this.look = AppLook.simple,
    this.ground = Ground.gray,
    this.accent = Accent.peach,
    this.speed = MotionSpeed.normal,
  });

  final AppLook look;
  final Ground ground;
  final Accent accent;
  final MotionSpeed speed;

  Appearance copyWith({
    AppLook? look,
    Ground? ground,
    Accent? accent,
    MotionSpeed? speed,
  }) => Appearance(
    look: look ?? this.look,
    ground: ground ?? this.ground,
    accent: accent ?? this.accent,
    speed: speed ?? this.speed,
  );

  @override
  bool operator ==(Object other) =>
      other is Appearance &&
      other.look == look &&
      other.ground == ground &&
      other.accent == accent &&
      other.speed == speed;

  @override
  int get hashCode => Object.hash(look, ground, accent, speed);
}

/// Porta colori e scelte di aspetto dentro il tema di Material.
@immutable
class PresenterTheme extends ThemeExtension<PresenterTheme> {
  const PresenterTheme({
    this.shape = const Shape(AppLook.simple),
    required this.colors,
    required this.speed,
  });

  final Shape shape;
  final PresenterColors colors;
  final MotionSpeed speed;

  static PresenterTheme of(BuildContext context) =>
      Theme.of(context).extension<PresenterTheme>()!;

  @override
  PresenterTheme copyWith({
    Shape? shape,
    PresenterColors? colors,
    MotionSpeed? speed,
  }) => PresenterTheme(
    shape: shape ?? this.shape,
    colors: colors ?? this.colors,
    speed: speed ?? this.speed,
  );

  @override
  PresenterTheme lerp(PresenterTheme? other, double t) => other == null
      ? this
      : PresenterTheme(
          shape: t < 0.5 ? shape : other.shape,
          colors: PresenterColors.lerp(colors, other.colors, t),
          speed: t < 0.5 ? speed : other.speed,
        );
}

extension PresenterContext on BuildContext {
  PresenterColors get colors => PresenterTheme.of(this).colors;
  Shape get shape => PresenterTheme.of(this).shape;

  /// Durate già corrette per la velocità scelta e per "riduci animazioni". I
  /// riquadri a filo non si muovono: tutto è subito al suo posto.
  MotionScale get motion => MotionScale(
    MediaQuery.disableAnimationsOf(this) || shape.isFlat
        ? 0
        : PresenterTheme.of(this).speed.factor,
  );
}

/// Il tema completo da passare a `MaterialApp`.
ThemeData presenterTheme(Appearance appearance) {
  _registerFontLicense();
  final shape = Shape(appearance.look);
  final brightness = appearance.ground.brightness;
  final colors = PresenterColors.of(
    appearance.ground,
    appearance.accent,
    appearance.look,
  );
  return ThemeData(
    brightness: brightness,
    fontFamily: shape(_fontFamily, _fontFamily, _flatFontFamily),
    scaffoldBackgroundColor: colors.page,
    splashFactory: NoSplash.splashFactory,
    colorScheme: ColorScheme.fromSeed(
      seedColor: colors.live,
      brightness: brightness,
      primary: colors.live,
      onPrimary: colors.onLive,
      surface: colors.panel,
      onSurface: colors.ink,
      onSurfaceVariant: colors.muted,
      outline: colors.line,
    ),
    textTheme: TextTheme(
      bodyMedium: TextStyles.body.copyWith(color: colors.ink),
    ),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: colors.live,
      selectionColor: colors.live.withValues(alpha: 0.35),
      selectionHandleColor: colors.live,
    ),
    scrollbarTheme: ScrollbarThemeData(
      thumbColor: WidgetStatePropertyAll(colors.line),
      thickness: const WidgetStatePropertyAll(6),
      radius: const Radius.circular(3),
    ),
    extensions: [
      PresenterTheme(shape: shape, colors: colors, speed: appearance.speed),
    ],
  );
}

/// Applica le scritte dell'aspetto scelto. Va nel `builder` di `MaterialApp`,
/// così vale anche per menu e finestre.
class LookScope extends StatelessWidget {
  const LookScope({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => context.shape.isDense
      ? MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: DenseTextScaler(MediaQuery.textScalerOf(context)),
          ),
          child: child,
        )
      : child;
}

/// Ciò che sta direttamente sulla pagina, senza un riquadro sotto: le schede
/// prendono il colore giusto per staccarsi dal fondo.
class PageArea extends StatelessWidget {
  const PageArea({
    super.key,
    this.padding = EdgeInsets.zero,
    required this.child,
  });

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) => _Recolored(
    PresenterTheme.of(context).colors.onPage,
    child: Padding(
      padding: padding,
      // Serve ai campi di testo di Material.
      child: Material(
        type: MaterialType.transparency,
        textStyle: Theme.of(context).textTheme.bodyMedium,
        child: child,
      ),
    ),
  );
}

/// Ciò che sta dentro a un riquadro, anche se il riquadro è in una [PageArea].
class InPanel extends StatelessWidget {
  const InPanel({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _Recolored(PresenterTheme.of(context).colors.inPanel, child: child);
}

class _Recolored extends StatelessWidget {
  const _Recolored(this.colors, {required this.child});

  final PresenterColors colors;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final presenter = PresenterTheme.of(context);
    if (identical(presenter.colors, colors)) return child;
    return Theme(
      data: Theme.of(context)
          .copyWith(extensions: [presenter.copyWith(colors: colors)]),
      child: child,
    );
  }
}

/// Stili di testo, senza colore né carattere: quello lo mette il tema.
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

  /// Il nome di ciò che è aperto.
  static const drill = TextStyle(
    fontSize: 36,
    height: 44 / 36,
    fontWeight: FontWeight.w500,
    letterSpacing: -0.9,
    leadingDistribution: TextLeadingDistribution.even,
  );

  /// Una riga piccola sopra a un titolo, tutta maiuscola.
  static const eyebrow = TextStyle(
    fontSize: 12,
    height: 16 / 12,
    fontWeight: FontWeight.w600,
    letterSpacing: 1.4,
    leadingDistribution: TextLeadingDistribution.even,
  );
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
