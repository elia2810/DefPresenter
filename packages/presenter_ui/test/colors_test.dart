import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';

String hex(Color c) =>
    '#${(c.toARGB32() & 0xFFFFFF).toRadixString(16).padLeft(6, '0')}';

/// Ogni canale può differire di 1 per l'arrotondamento.
Matcher closeToHex(String expected) => predicate<Color>((c) {
  final e = int.parse(expected.substring(1), radix: 16);
  final a = c.toARGB32();
  return [
    16,
    8,
    0,
  ].every((s) => (((a >> s) & 0xFF) - ((e >> s) & 0xFF)).abs() <= 1);
}, 'vicino a $expected');

void main() {
  group('oklch', () {
    test('bianco, nero e grigio', () {
      expect(hex(oklch(1, 0, 0)), '#ffffff');
      expect(hex(oklch(0, 0, 0)), '#000000');
      expect(oklch(0.5, 0, 0), closeToHex('#636363'));
    });

    test('primari di sRGB', () {
      expect(oklch(0.62796, 0.25768, 29.234), closeToHex('#ff0000'));
      expect(oklch(0.86644, 0.29483, 142.495), closeToHex('#00ff00'));
      expect(oklch(0.45201, 0.31321, 264.052), closeToHex('#0000ff'));
    });

    test('fuori da sRGB resta entro i limiti', () {
      final c = oklch(0.7, 0.4, 150);
      for (final v in [c.r, c.g, c.b]) {
        expect(v, inInclusiveRange(0, 1));
      }
    });
  });

  /// Quanto si distinguono due colori, da 1 a 21.
  double contrast(Color a, Color b) {
    final [x, y] = [a.computeLuminance(), b.computeLuminance()]..sort();
    return (y + 0.05) / (x + 0.05);
  }

  test('testo leggibile in ogni combinazione', () {
    for (final ground in Ground.values) {
      for (final accent in Accent.values) {
        for (final look in AppLook.values) {
          final page = PresenterColors.of(ground, accent, look);
          for (final c in [page, page.onPage]) {
            final name = '$ground $accent $look';
            for (final under in [c.page, c.panel, c.card, c.cardHover]) {
              expect(contrast(c.ink, under), greaterThan(7), reason: name);
              expect(contrast(c.muted, under), greaterThan(4.5), reason: name);
            }
            // I nomi in alto sono grandi: basta meno.
            expect(contrast(c.faint, c.page), greaterThan(4.5), reason: name);
            for (final (on, under) in [
              (c.onAccent, c.accent),
              (c.onLive, c.live),
              (look == AppLook.desk ? c.ink : c.onLive, c.liveCard),
              for (final g in BookGroup.values) (c.ink, c.book(g)),
            ]) {
              expect(contrast(on, under), greaterThan(4.5), reason: name);
            }
            for (final kind in VerseKind.values) {
              expect(
                contrast(c.verseMark(kind), c.card),
                greaterThan(4.5),
                reason: '$name $kind',
              );
            }
          }
        }
      }
    }
  });

  test('niente petrolio', () {
    bool isPetrol(Color color) {
      final hsl = HSLColor.fromColor(color);
      return hsl.saturation > 0.12 && hsl.hue > 165 && hsl.hue < 208;
    }

    expect(isPetrol(const Color(0xFF0F3A4A)), isTrue);
    for (final ground in Ground.values) {
      for (final accent in Accent.values) {
        for (final look in AppLook.values) {
          final c = PresenterColors.of(ground, accent, look);
          for (final color in [
            c.page,
            c.panel,
            c.card,
            c.cardHover,
            c.line,
            c.muted,
            c.accent,
            c.live,
            c.liveCard,
            for (final g in BookGroup.values) c.book(g),
            for (final kind in VerseKind.values) c.verseMark(kind),
            for (var i = 0; i < 8; i++) c.category(i),
          ]) {
            expect(isPetrol(color), isFalse, reason: hex(color));
          }
        }
      }
    }
    for (final tint in Tint.values) {
      final c = DrawingColors.of(tint);
      for (final color in [tint.sample, c.sky, c.far, c.middle, c.near]) {
        expect(isPetrol(color), isFalse, reason: '$tint ${hex(color)}');
      }
    }
    for (final theme in SlideTheme.samples) {
      expect(isPetrol(theme.color), isFalse, reason: theme.name);
    }
  });
}
