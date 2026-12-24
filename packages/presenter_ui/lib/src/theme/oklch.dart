import 'dart:math' as math;
import 'dart:ui';

/// Converte un colore OKLCH in sRGB, come fa il browser con `oklch()`.
///
/// [lightness] va da 0 a 1, [hue] è in gradi. I colori fuori da sRGB vengono
/// tagliati canale per canale.
Color oklch(double lightness, double chroma, double hue) {
  final angle = hue * math.pi / 180;
  final a = chroma * math.cos(angle);
  final b = chroma * math.sin(angle);

  final l = _cube(lightness + 0.3963377774 * a + 0.2158037573 * b);
  final m = _cube(lightness - 0.1055613458 * a - 0.0638541728 * b);
  final s = _cube(lightness - 0.0894841775 * a - 1.2914855480 * b);

  return Color.from(
    alpha: 1,
    red: _encode(4.0767416621 * l - 3.3077115913 * m + 0.2309699292 * s),
    green: _encode(-1.2684380046 * l + 2.6097574011 * m - 0.3413193965 * s),
    blue: _encode(-0.0041960863 * l - 0.7034186147 * m + 1.7076147010 * s),
  );
}

double _cube(double x) => x * x * x;

double _encode(double linear) {
  final value = linear <= 0.0031308
      ? 12.92 * linear
      : 1.055 * math.pow(linear, 1 / 2.4) - 0.055;
  return value.clamp(0.0, 1.0);
}
