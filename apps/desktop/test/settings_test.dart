import 'dart:io';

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
        brightness: Brightness.light,
        tint: Tint.plum,
        accent: Accent.lilac,
        transparentPanels: true,
        speed: MotionSpeed.slow,
      ),
      wallpaper: WallpaperKind.stars,
      wallpaperMoves: false,
      blocksInGrid: true,
      songsAsSlides: true,
      bibleAsList: true,
      deskColumns: DeskColumns(280, 400),
    );
    final read = AppSettings.fromMap(settings.toMap());
    expect(read.toMap(), settings.toMap());
    expect(read.appearance, settings.appearance);

    final image = settings.copyWith(imageName: 'a.png', useImage: true);
    expect(AppSettings.fromMap(image.toMap()).toMap(), image.toMap());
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
        'tint': '',
        'wallpaper': 'mare',
        'altro': 'x',
      }).toMap(),
      usual,
    );
  });

  testWidgets('ogni scelta si vede subito e si salva', (tester) async {
    final engine = await tester.openApp();
    PresenterTheme theme() =>
        PresenterTheme.of(tester.element(find.byType(Scaffold)));

    await tester.click(tester.button('Apri le impostazioni'));
    await tester.click(find.text('Chiaro'));
    expect(theme().colors.brightness, Brightness.light);
    await tester.click(find.text('Rapide'));
    await tester.click(tester.button('Menta'));
    expect(theme().colors.accent, Accent.mint.light);

    await tester.click(find.text('Sfondo'));
    await tester.click(find.text('Arcate'));
    await tester.click(tester.button('Prugna'));
    await tester.click(find.text('Trasparenti'));
    await tester.click(find.text('No'));

    await tester.click(find.text('Canti e Bibbia'));
    await tester.ensureVisible(find.text('Affiancati'));
    await tester.pumpAndSettle();
    await tester.click(find.text('Affiancati'));
    await tester.click(find.text('Elenco'));
    expect(engine.saved..remove('app_version'), {
      'theme': 'light',
      'motion': 'fast',
      'accent': 'mint',
      'wallpaper': 'arches',
      'tint': 'plum',
      'panels': 'transparent',
      'wallpaper_moves': 'no',
      'blocks': 'grid',
      'bible_view': 'list',
    });
  });

  testWidgets('la tua immagine viene copiata accanto alla libreria', (
    tester,
  ) async {
    final folder = Directory.systemTemp.createTempSync('defpresenter');
    addTearDown(() => folder.deleteSync(recursive: true));
    final photo = File('${folder.path}/Foto.PNG')
      ..writeAsBytesSync(
        File('test/goldens/songs_dark.png').existsSync()
            ? File('test/goldens/songs_dark.png').readAsBytesSync()
            : [1, 2, 3],
      );
    String? answer;
    final engine = await tester.openApp(
      folder: folder.path,
      pickImage: () async => answer,
    );
    await tester.click(tester.button('Apri le impostazioni'));
    await tester.click(find.text('Sfondo'));

    Future<void> pick() async {
      final before = engine.saved['wallpaper_image'];
      await tester.runAsync(() async {
        await tester.tap(find.text('La tua immagine'));
        await Future<void>.delayed(const Duration(milliseconds: 100));
        // La copia dura quanto vuole il disco: si aspetta che sia finita e che
        // quella di prima non ci sia più.
        for (var i = 0; i < 100 && answer != null; i++) {
          final old = before == null ? null : File('${folder.path}/$before');
          if (engine.saved['wallpaper_image'] != before &&
              !(old?.existsSync() ?? false)) {
            break;
          }
          await Future<void>.delayed(const Duration(milliseconds: 50));
        }
      });
      await tester.pumpAndSettle();
    }

    await pick();
    expect(
      engine.saved..remove('app_version'),
      isEmpty,
      reason: 'scelta annullata',
    );

    answer = photo.path;
    await pick();
    expect(engine.saved['wallpaper'], 'image');
    final first = engine.saved['wallpaper_image']!;
    expect(first, matches(r'^sfondo-\d+\.png$'));
    expect(File('${folder.path}/$first').existsSync(), isTrue);

    // Cambiandola, la copia di prima sparisce.
    await pick();
    final second = engine.saved['wallpaper_image']!;
    expect(second, isNot(first));
    expect(File('${folder.path}/$first').existsSync(), isFalse);
    expect(File('${folder.path}/$second').existsSync(), isTrue);

    await tester.click(find.text('Raggi'));
    expect(engine.saved['wallpaper'], 'rays');
    expect(engine.saved['wallpaper_image'], second, reason: 'resta pronta');
  });
}
