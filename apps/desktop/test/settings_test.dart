import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

void main() {
  test('le impostazioni tornano uguali dopo un riavvio', () {
    const settings = AppSettings(
      appearance: Appearance(
        look: AppLook.desk,
        ground: Ground.light,
        accent: Accent.lilac,
        speed: MotionSpeed.slow,
      ),
      fullLook: AppLook.desk,
      blocksInGrid: true,
      songsAsSlides: true,
      bibleAsList: true,
      deskColumns: DeskColumns(280, 400),
    );
    final read = AppSettings.fromMap(settings.toMap());
    expect(read.toMap(), settings.toMap());
    expect(read.appearance, settings.appearance);
  });

  test('valori mancanti o sconosciuti valgono come quelli iniziali', () {
    // L'aspetto dell'app non si dà per scontato: lo si chiede.
    final usual = const AppSettings(asksLook: true).toMap();
    expect(AppSettings.fromMap({}).toMap(), usual);
    expect(
      AppSettings.fromMap({
        'look': 'futuro',
        'desk_columns': 'larghe',
        'theme': 'viola',
        'altro': 'x',
      }).toMap(),
      usual,
    );
  });

  testWidgets('ogni scelta si vede subito e si salva', (tester) async {
    final engine = await tester.openApp();
    PresenterTheme theme() =>
        PresenterTheme.of(tester.element(find.byType(Scaffold)));

    await tester.goTo('Impostazioni');
    await tester.click(find.text('Chiaro'));
    expect(theme().colors.ground, Ground.light);
    await tester.click(find.text('Rapide'));
    await tester.click(tester.button('Lime'));
    expect(theme().colors.accent, Accent.lime.light);

    await tester.click(find.text('Canti e Bibbia'));
    await tester.ensureVisible(find.text('Affiancati'));
    await tester.pumpAndSettle();
    await tester.click(find.text('Affiancati'));
    await tester.click(find.text('Elenco'));
    expect(engine.saved..remove('app_version'), {
      'theme': 'light',
      'motion': 'fast',
      'accent': 'lime',
      'blocks': 'grid',
      'bible_view': 'list',
    });
  });

  test('chi aggiorna ritrova il suo aspetto', () {
    Appearance read(Map<String, String> map) =>
        AppSettings.fromMap(map).appearance;
    // Fino alla 0.3 il fondo scuro era uno solo, color petrolio.
    expect(read({'theme': 'dark', 'tint': 'petrol'}).ground, Ground.gray);
    expect(read({'theme': 'light'}).ground, Ground.light);
    expect(read({'accent': 'sky'}).accent, Accent.peach);
    // La Completa della prima beta diventa Metro, finché non si sceglie altro.
    expect(read({'look': 'desk'}).look, AppLook.metro);
    expect(read({'look': 'desk', 'full_look': 'desk'}).look, AppLook.desk);
    expect(read({'look': 'classic'}).look, AppLook.simple);
  });
}
