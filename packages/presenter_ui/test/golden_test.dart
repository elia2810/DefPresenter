@Tags(['golden'])
library;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/gallery.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'support.dart';

/// Per aggiornare le immagini, su Windows:
/// `flutter test --update-goldens --tags golden`
void main() {
  void golden(String name, Size size, Widget child) {
    testWidgets(name, (tester) async {
      tester.setWindow(size);
      for (final brightness in Brightness.values) {
        final appearance = Appearance(brightness: brightness);
        await tester.pumpWidget(
          themed(
            key: ValueKey(brightness),
            appearance: appearance,
            Builder(
              builder: (context) => ColoredBox(
                color: context.colors.panel,
                child: Padding(padding: const EdgeInsets.all(16), child: child),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${name}_${brightness.name}.png'),
        );
      }
    });
  }

  golden(
    'blocks',
    const Size(640, 520),
    Column(
      spacing: 12,
      children: [
        TextBlock(
          label: 'Strofa 1',
          text: 'Prima riga\nSeconda riga',
          onTap: () {},
        ),
        TextBlock(
          label: 'Ritornello',
          text: 'Prima riga\nSeconda riga',
          status: BlockStatus.live,
          onTap: () {},
        ),
        TextBlock(
          label: 'Strofa 2',
          text: 'Prima riga\nSeconda riga',
          status: BlockStatus.black,
          onTap: () {},
        ),
        SizedBox(
          width: 300,
          child: TextBlock(
            label: 'Strofa 3',
            text: 'In griglia\nSeconda riga',
            wide: false,
            status: BlockStatus.live,
            onTap: () {},
          ),
        ),
      ],
    ),
  );

  golden(
    'list',
    const Size(360, 340),
    Column(
      spacing: 4,
      children: [
        const SearchField(hint: 'Titolo o parole'),
        const SizedBox(height: 8),
        ListRow(
          title: 'Canto di esempio',
          subtitle: 'Tradizionale',
          onTap: () {},
        ),
        ListRow(
          title: 'Canto di apertura',
          subtitle: 'Tradizionale',
          selected: true,
          live: true,
          onTap: () {},
        ),
        ListRow(title: 'Giovanni', trailing: '21 capitoli', onTap: () {}),
      ],
    ),
  );

  golden(
    'controls',
    const Size(560, 250),
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 14,
      children: [
        Row(
          spacing: 14,
          children: [
            SegmentedSelector(
              options: const {1: 'Lente', 2: 'Normali', 3: 'Rapide'},
              value: 2,
              onChanged: (_) {},
            ),
            AppSwitch(value: true, semanticLabel: 'Acceso', onChanged: (_) {}),
            AppSwitch(value: false, semanticLabel: 'Spento', onChanged: (_) {}),
          ],
        ),
        Row(
          spacing: 10,
          children: [
            AppButton(label: 'Importa', primary: true, onTap: () {}),
            AppButton(label: 'Annulla', onTap: () {}),
            AppButton(label: 'Nero', active: true, onTap: () {}),
            const AppButton(label: 'Spento', onTap: null),
          ],
        ),
        Row(
          spacing: 10,
          children: [
            SideButton(
              icon: IconPaths.bible,
              semanticLabel: 'Bibbia',
              onTap: () {},
            ),
            SideButton(
              icon: IconPaths.music,
              semanticLabel: 'Canti',
              onTap: () {},
            ),
            SideButton(
              icon: IconPaths.settings,
              semanticLabel: 'Impostazioni',
              onTap: () {},
            ),
            NumberButton(label: '1', selected: true, onTap: () {}),
            NumberButton(label: '2', onTap: () {}),
            SwatchButton(
              color: Accent.mint.dark,
              semanticLabel: 'Menta',
              selected: true,
              onTap: () {},
            ),
          ],
        ),
      ],
    ),
  );

  golden(
    'books',
    const Size(640, 200),
    GridView.count(
      crossAxisCount: 8,
      mainAxisSpacing: 6,
      crossAxisSpacing: 6,
      children: [
        for (final (i, group) in BookGroup.values.indexed)
          BookCell(
            number: i + 1,
            abbreviation: '1Sam',
            name: group.label,
            group: group,
            selected: i == 2,
            dimmed: i == 5,
            onTap: () {},
          ),
        for (final group in BookGroup.values)
          BookCell(
            abbreviation: 'Gv',
            name: group.label,
            group: group,
            onTap: () {},
          ),
      ],
    ),
  );

  testWidgets('cambio strofa', (tester) async {
    const verses = [
      Verse(
        label: 'Strofa 1',
        lines: [
          'Qui va la prima riga della strofa,',
          'poi una seconda riga un poco più lunga,',
          'una terza riga breve,',
          'e la quarta chiude il pensiero.',
        ],
      ),
      Verse(label: 'Ritornello', lines: ['Il ritornello', 'è più corto.']),
    ];
    for (final (name, size, sideBySide) in const [
      ('phone', Size(366, 632), false),
      ('tablet', Size(1154, 500), true),
    ]) {
      tester.setWindow(size);
      Widget stage(int index) => themed(
        key: ValueKey(name),
        Builder(
          builder: (context) => ColoredBox(
            color: context.colors.sky,
            child: VerseStage(
              verses: verses,
              index: index,
              sideBySide: sideBySide,
              fontSize: sideBySide ? 33 : 21,
              padding: sideBySide
                  ? const EdgeInsets.symmetric(horizontal: 32, vertical: 28)
                  : const EdgeInsets.symmetric(horizontal: 22, vertical: 20),
            ),
          ),
        ),
      );
      await tester.pumpWidget(stage(0));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(VerseStage),
        matchesGoldenFile('goldens/verse_${name}_start.png'),
      );
      await tester.pumpWidget(stage(1));
      await tester.pump(const Duration(milliseconds: 60));
      await expectLater(
        find.byType(VerseStage),
        matchesGoldenFile('goldens/verse_${name}_moving.png'),
      );
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(VerseStage),
        matchesGoldenFile('goldens/verse_${name}_end.png'),
      );
    }
  });

  testWidgets('slide', (tester) async {
    tester.setWindow(const Size(960, 540));
    const texts = [
      ('short', 'Due righe\nben leggibili', null),
      (
        'verse',
        'Qui comparirà il testo di un versetto lungo, che va a capo da solo '
            'quando serve, perché chi lo ha scritto non ha messo nessun a capo.',
        'Giovanni 1:1',
      ),
    ];
    for (final (name, text, reference) in texts) {
      await tester.pumpWidget(
        themed(SlideView(text: text, reference: reference)),
      );
      await expectLater(
        find.byType(SlideView),
        matchesGoldenFile('goldens/slide_$name.png'),
      );
    }
  });

  testWidgets('sfondi', (tester) async {
    tester.setWindow(const Size(800, 382));
    for (final kind in WallpaperKind.values) {
      await tester.pumpWidget(themed(Wallpaper(kind, key: ValueKey(kind))));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(Wallpaper),
        matchesGoldenFile('goldens/wallpaper_${kind.name}.png'),
      );
    }
  });

  testWidgets('pagina di prova', (tester) async {
    tester.setWindow(const Size(1280, 764));
    for (final brightness in Brightness.values) {
      for (final (section, name) in ['bible', 'songs', 'settings'].indexed) {
        await tester.pumpWidget(
          GalleryApp(
            key: ValueKey((brightness, section)),
            initial: Appearance(brightness: brightness),
            section: section,
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(GalleryApp),
          matchesGoldenFile('goldens/gallery_${name}_${brightness.name}.png'),
        );
      }
    }
  });

  testWidgets('pannelli trasparenti', (tester) async {
    tester.setWindow(const Size(1280, 764));
    await tester.pumpWidget(
      const GalleryApp(
        initial: Appearance(transparentPanels: true, tint: Tint.plum),
        wallpaper: WallpaperKind.arches,
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(GalleryApp),
      matchesGoldenFile('goldens/gallery_transparent.png'),
    );
  });
}
