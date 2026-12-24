import 'dart:convert';
import 'dart:io';
import 'dart:ui';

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

  // I valori attesi sono quelli calcolati da Chrome sul CSS del mockup.
  group('colori uguali al mockup', () {
    final expected = jsonDecode(
      File('test/fixtures/mockup_colors.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    const brightness = {'scuro': Brightness.dark, 'chiaro': Brightness.light};
    const tints = {
      'petrolio': Tint.petrol,
      'notte': Tint.night,
      'prugna': Tint.plum,
      'grafite': Tint.graphite,
    };
    const accents = {
      'pesca': Accent.peach,
      'cielo': Accent.sky,
      'menta': Accent.mint,
      'lilla': Accent.lilac,
    };

    for (final MapEntry(:key, :value) in expected.entries) {
      test(key, () {
        final [theme, tint, accent] = key.split(' ');
        final colors = PresenterColors.of(
          brightness[theme]!,
          tints[tint]!,
          accents[accent]!,
        );
        final actual = {
          'sky': colors.sky,
          'h1': colors.far,
          'h2': colors.middle,
          'h3': colors.near,
          'moon': colors.moon,
          'tile': colors.panel,
          'card': colors.card,
          'cardh': colors.cardHover,
          'ink': colors.ink,
          'mut': colors.muted,
          'line': colors.line,
          'acc': colors.accent,
          'on': colors.onAccent,
          'ci': colors.bookInk,
          for (final g in BookGroup.values)
            'cell${g.hue.toInt()}': colors.book(g),
        };
        final want = (value as Map<String, dynamic>).cast<String, String>();
        expect(actual.keys, unorderedEquals(want.keys));
        for (final name in want.keys) {
          expect(actual[name], closeToHex(want[name]!), reason: name);
        }
      });
    }
  });

  test('testo leggibile in ogni combinazione', () {
    double contrast(Color a, Color b) {
      final [x, y] = [a.computeLuminance(), b.computeLuminance()]..sort();
      return (y + 0.05) / (x + 0.05);
    }

    for (final brightness in Brightness.values) {
      for (final tint in Tint.values) {
        for (final accent in Accent.values) {
          final c = PresenterColors.of(brightness, tint, accent);
          final name = '$brightness $tint $accent';
          expect(contrast(c.ink, c.panel), greaterThan(7), reason: name);
          expect(contrast(c.muted, c.panel), greaterThan(4.5), reason: name);
          expect(contrast(c.muted, c.card), greaterThan(4.5), reason: name);
          expect(
            contrast(c.onAccent, c.accent),
            greaterThan(4.5),
            reason: name,
          );
          for (final g in BookGroup.values) {
            expect(
              contrast(c.bookInk, c.book(g)),
              greaterThan(4.5),
              reason: name,
            );
          }
        }
      }
    }
  });
}
