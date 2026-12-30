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
      for (final (suffix, appearance) in const [
        ('dark', Appearance()),
        ('light', Appearance(ground: Ground.light)),
        ('metro', Appearance(look: AppLook.metro)),
        ('desk', Appearance(look: AppLook.desk)),
      ]) {
        await tester.pumpWidget(
          themed(
            key: ValueKey(suffix),
            appearance: appearance,
            Builder(
              builder: (context) => ColoredBox(
                color: context.colors.page,
                child: Panel(
                  radius: 0,
                  padding: const EdgeInsets.all(16),
                  child: child,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('goldens/${name}_$suffix.png'),
        );
      }
    });
  }

  golden(
    'categories',
    const Size(420, 420),
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            CategoryChip(
              label: 'Natale',
              color: 2,
              selected: false,
              onTap: () {},
            ),
            CategoryChip(label: 'Lode', color: 0, selected: true, onTap: () {}),
            for (var i = 0; i < 8; i++) CategoryMark(i),
            const CategoryMark(null),
          ],
        ),
        ListRow(
          leading: const CheckMark(true),
          title: 'Canto scelto',
          subtitle: 'Tradizionale',
          marks: const [CategoryMark(0), CategoryMark(1)],
          onTap: () {},
        ),
        ListRow(
          leading: const CheckMark(false),
          title: 'Canto di esempio',
          action: RowAction(
            icon: IconPaths.add,
            semanticLabel: 'Aggiungi',
            onTap: () {},
          ),
          onTap: () {},
        ),
        ListRow(
          leading: const Text('1'),
          title: 'Canto in scaletta',
          selected: true,
          live: true,
          action: RowAction(
            icon: IconPaths.close,
            semanticLabel: 'Togli',
            onTap: () {},
          ),
          onTap: () {},
        ),
        NavItem(
          leading: const CategoryMark(3),
          label: 'Santa Cena',
          trailing: '12',
          selected: false,
          receiving: true,
          onTap: () {},
        ),
      ],
    ),
  );

  golden(
    'verse_tags',
    const Size(660, 150),
    Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        SizedBox(
          width: 180,
          child: VerseTag(
            label: 'Ritornello',
            kind: VerseKind.chorus,
            onKind: (_) {},
            onName: (_) {},
          ),
        ),
        Wrap(
          spacing: 6,
          runSpacing: 6,
          children: [
            for (final kind in [...VerseKind.values, null])
              VerseButton(
                label: kind?.label ?? 'Slide 1',
                kind: kind,
                onTap: () {},
              ),
            for (final kind in [...VerseKind.values, null]) VerseMark(kind),
          ],
        ),
      ],
    ),
  );

  golden(
    'slide_cards',
    const Size(560, 230),
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        for (final status in [BlockStatus.idle, BlockStatus.live])
          Expanded(
            child: SlideCard(
              label: 'Strofa 1',
              kind: VerseKind.verse,
              status: status,
              slide: const SlideView(
                SlideContent(text: 'Prima riga\nSeconda riga'),
              ),
              onTap: () {},
            ),
          ),
      ],
    ),
  );

  golden(
    'frame',
    const Size(560, 260),
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        DeskTabs(
          tabs: const {1: 'Canti', 2: 'Bibbia', 3: 'Impostazioni'},
          value: 1,
          onChanged: (_) {},
        ),
        DeskBar(
          title: 'Canto di esempio',
          actions: [AppButton(label: 'Modifica', onTap: () {})],
        ),
        const DeskStatus(
          main: 'In proiezione: Strofa 1',
          details: ['Proiettore acceso'],
        ),
        const Align(
          alignment: Alignment.centerLeft,
          child: LiveTag('In proiezione'),
        ),
      ],
    ),
  );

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
            AppButton(label: 'Nero', shortcut: 'N', active: true, onTap: () {}),
            const AppButton(label: 'Spento', onTap: null),
          ],
        ),
        Row(
          spacing: 10,
          children: [
            NumberButton(label: '1', selected: true, onTap: () {}),
            NumberButton(label: '2', onTap: () {}),
            SwatchButton(
              color: Accent.lime.dark,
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
    'library',
    const Size(720, 620),
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        const Row(
          spacing: 12,
          children: [
            Expanded(flex: 3, child: AppField(label: 'Titolo')),
            Expanded(
              flex: 2,
              child: AppField(label: 'Autore', hint: 'Facoltativo'),
            ),
          ],
        ),
        InfoRow(
          title: 'Bibbia di esempio',
          detail: 'ESE, italiano, 66 libri',
          trailing: [
            NumberButton(label: 'Usa', raised: true, onTap: () {}),
            NumberButton(
              icon: IconPaths.close,
              semanticLabel: 'Rimuovi',
              onTap: () {},
            ),
            NumberButton(
              icon: IconPaths.more,
              semanticLabel: 'Altro',
              onTap: () {},
            ),
          ],
        ),
        InfoRow(
          title: 'Canto di lode',
          detail: 'lode.txt, stesso titolo ma testo diverso',
          trailing: [
            SegmentedSelector(
              onCard: true,
              options: const {1: 'Tieni entrambi', 2: 'Sostituisci'},
              value: 1,
              onChanged: (_) {},
            ),
          ],
        ),
        Center(
          child: Toast(
            title: 'Importazione finita',
            detail: 'Tutto è già cercabile e pronto da proiettare.',
            action: 'Apri',
            onAction: () {},
            onClose: () {},
          ),
        ),
        Expanded(
          child: EmptyState(
            icon: IconPaths.music,
            title: 'Ancora nessun canto',
            text: 'Importa quelli che hai già.',
            actions: [AppButton(label: 'Importa', primary: true, onTap: () {})],
          ),
        ),
      ],
    ),
  );

  golden(
    'remote',
    const Size(560, 420),
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Notice(
          title: 'I telefoni non riescono a collegarsi',
          detail: 'Windows considera pubblica questa rete.',
          actions: [
            AppButton(label: 'Apri', primary: true, onTap: () {}),
            AppButton(label: 'Riprova', onTap: () {}),
          ],
        ),
        Row(
          children: [
            QrView(
              semanticLabel: 'QR',
              dark: [for (var i = 0; i < 25; i++) i.isEven],
            ),
          ],
        ),
        const InfoRow(
          leading: AppIcon(IconPaths.phone, strokeWidth: 1.8),
          title: 'Telefono regia',
          trailing: [AppIcon(IconPaths.tablet), AppIcon(IconPaths.devices)],
        ),
      ],
    ),
  );

  golden(
    'next',
    const Size(420, 260),
    Column(
      spacing: 12,
      children: [
        NextButton(title: 'Avanti', detail: 'Strofa 2', onTap: () {}),
        NextButton(
          title: 'Avanti',
          detail: 'Una slide con un nome davvero molto lungo',
          large: true,
          height: 68,
          onTap: () {},
        ),
        Row(
          spacing: 12,
          children: [
            SizedBox(
              width: 84,
              child: NextButton(
                title: 'Avanti',
                detail: 'Strofa 2',
                compact: true,
                onTap: () {},
              ),
            ),
            const Expanded(
              child: NextButton(
                title: 'Inizia',
                detail: 'Scegli un canto',
                onTap: null,
              ),
            ),
          ],
        ),
      ],
    ),
  );

  golden(
    'options',
    const Size(560, 330),
    Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 16,
      children: [
        SizedBox(
          width: 200,
          child: Column(
            spacing: 4,
            children: [
              NavItem(
                icon: IconPaths.appearance,
                label: 'Aspetto',
                selected: true,
                onTap: () {},
              ),
              NavItem(
                icon: IconPaths.picture,
                label: 'Sfondo',
                selected: false,
                onTap: () {},
              ),
              NavItem(
                icon: IconPaths.lines,
                label: 'Canti e Bibbia',
                selected: false,
                onTap: () {},
              ),
              MenuButton(
                label: 'Bibbia di esempio',
                value: 1,
                options: const [],
                onSelected: (_) {},
              ),
            ],
          ),
        ),
        for (final compact in [true, false])
          Expanded(
            child: OptionCard(
              title: 'Colline',
              subtitle: compact ? null : 'Con descrizione',
              compact: compact,
              selected: compact,
              onTap: () {},
              preview: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: const SizedBox(
                  height: 86,
                  child: BackdropView(
                    Backdrop.drawing(WallpaperKind.hills, Tint.graphite),
                    still: true,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );

  testWidgets('menu aperto', (tester) async {
    tester.setWindow(const Size(360, 280));
    for (final ground in Ground.values) {
      await tester.pumpWidget(
        themed(
          key: ValueKey(ground),
          appearance: Appearance(ground: ground),
          Builder(
            builder: (context) => ColoredBox(
              color: context.colors.panel,
              child: Align(
                alignment: const Alignment(-0.8, -0.9),
                child: MenuButton(
                  label: 'Bibbia di esempio',
                  value: 1,
                  onSelected: (_) {},
                  options: const [
                    MenuOption(
                      value: 1,
                      label: 'Bibbia di esempio',
                      detail: 'ESE, 66 libri',
                    ),
                    MenuOption(value: 2, label: 'Nuovo Testamento di prova'),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(MenuButton<int>));
      await tester.pumpAndSettle();
      await expectLater(
        find.byType(MaterialApp),
        matchesGoldenFile('goldens/menu_${ground.name}.png'),
      );
    }
  });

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

  golden(
    'bible_cells',
    const Size(640, 250),
    GridView.count(
      crossAxisCount: 9,
      mainAxisSpacing: 4,
      crossAxisSpacing: 4,
      childAspectRatio: 1.3,
      children: [
        for (final books in [true, false])
          for (final group in [...BookGroup.values, null])
            GridCell(
              label: books ? '1Sam' : '16',
              name: books ? '1 Samuele' : null,
              semanticLabel: '',
              group: books ? group : null,
              fontSize: 18,
              dimmed: books && group == BookGroup.paul,
              selected: group == BookGroup.poetry,
              live: !books && group == BookGroup.majorProphets,
              onTap: () {},
            ),
        ArrowCell(forward: false, semanticLabel: 'Prima', onTap: () {}),
        const ArrowCell(forward: true, semanticLabel: 'Dopo', onTap: null),
      ],
    ),
  );

  golden(
    'update',
    const Size(560, 620),
    const Column(
      spacing: 12,
      children: [
        Panel(
          child: UpdatePanel(
            title: 'C’è una versione nuova',
            detail: 'Hai la 0.3.0, è uscita la 0.3.1.',
            notes: '• Una novità\n• Un’altra novità',
            keeps: 'Canti, Bibbie e impostazioni restano come sono.',
            action: 'Riavvia e aggiorna',
            dismiss: 'Più tardi',
          ),
        ),
        Panel(
          child: UpdatePanel(
            title: 'Scarico la versione 0.3.1',
            detail: '42%',
            progress: 0.42,
          ),
        ),
      ],
    ),
  );

  golden(
    'slide_themes',
    const Size(680, 790),
    GridView.count(
      crossAxisCount: 2,
      mainAxisSpacing: 8,
      crossAxisSpacing: 8,
      childAspectRatio: 16 / 9,
      children: [
        for (final theme in SlideTheme.samples)
          SlideView(SlideContent.sample, theme: theme),
      ],
    ),
  );

  golden(
    'slider',
    const Size(300, 80),
    AppSlider(
      value: 40,
      min: 0,
      max: 80,
      semanticLabel: 'Prova',
      onChanged: (_) {},
    ),
  );

  golden(
    'bible_text',
    const Size(380, 330),
    Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 2,
      children: [
        SourceTabs(
          tabs: const [(1, 'UNO'), (2, 'DUE')],
          value: 1,
          onChanged: (_) {},
        ),
        const SizedBox(height: 6),
        SourceTabs(
          tabs: const [(1, 'UNO'), (2, 'DUE'), (3, 'TRE')],
          value: 2,
          options: const [MenuOption(value: 1, label: 'Uno')],
          onChanged: (_) {},
        ),
        const SizedBox(height: 6),
        VerseRow(number: '1-2', text: 'Un versetto di esempio.', onTap: () {}),
        VerseRow(
          number: '3',
          text: 'Un versetto scelto, abbastanza lungo da andare a capo.',
          selected: true,
          onTap: () {},
        ),
        VerseRow(
          number: '176',
          text: 'Un versetto in proiezione.',
          selected: true,
          live: true,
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
            color: context.colors.page,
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
        themed(SlideView(SlideContent(text: text, reference: reference))),
      );
      await expectLater(
        find.byType(SlideView),
        matchesGoldenFile('goldens/slide_$name.png'),
      );
    }
  });

  testWidgets('tutti gli elementi', (tester) async {
    tester.setWindow(const Size(960, 540));
    SlideClock.now = () => DateTime(2026, 12, 27, 10, 25, 1);
    addTearDown(() => SlideClock.now = DateTime.now);
    const peach = Color(0xFFFFC9AD);
    final theme = SlideTheme(
      id: 'x',
      name: 'Tutto',
      background: SlideBackground.drawing,
      elements: [
        for (final (i, shape) in ElementShape.values.indexed)
          SlideElement.fresh(ElementKind.shape, shape.name).copyWith(
            shape: shape,
            x: 4 + i * 8,
            y: 20,
            w: 6,
            h: shape == ElementShape.line ? 1 : 10,
            ink: peach,
            opacity: 60 + i * 10,
          ),
        SlideElement.fresh(
          ElementKind.words,
          'parole',
        ).copyWith(x: 10, y: 34, w: 60, h: 40, box: 50, shadow: true),
        for (final kind in [
          ElementKind.title,
          ElementKind.author,
          ElementKind.label,
          ElementKind.dots,
          ElementKind.clock,
          ElementKind.date,
        ])
          SlideElement.fresh(kind, kind.name),
        SlideElement.fresh(
          ElementKind.count,
          'conto',
        ).copyWith(x: 72, y: 20, w: 26, h: 18, text: '10:30'),
        SlideElement.fresh(ElementKind.free, 'testo').copyWith(
          x: 72,
          y: 45,
          w: 26,
          h: 12,
          text: 'Contorno',
          ink: const Color(0xFFFFE08A),
          outline: true,
          size: 5,
        ),
        SlideElement.fresh(ElementKind.qr, 'qr').copyWith(
          code: QrCode.pack(21, [
            for (var i = 0; i < 441; i++) (i * 7 + i ~/ 21 * 3) % 5 < 2,
          ]),
        ),
      ],
    );
    await tester.pumpWidget(
      themed(SlideView(SlideContent.sample, theme: theme)),
    );
    await expectLater(
      find.byType(SlideView),
      matchesGoldenFile('goldens/slide_elements.png'),
    );
  });

  testWidgets('disegni dietro alle slide', (tester) async {
    tester.setWindow(const Size(800, 450));
    final looks = [
      for (final kind in WallpaperKind.values) (kind, Tint.graphite),
      (WallpaperKind.hills, Tint.dusk),
      (WallpaperKind.stars, Tint.night),
      (WallpaperKind.arches, Tint.plum),
    ];
    for (final (kind, tint) in looks) {
      await tester.pumpWidget(
        themed(BackdropView(Backdrop.drawing(kind, tint), still: true)),
      );
      await expectLater(
        find.byType(BackdropView),
        matchesGoldenFile('goldens/drawing_${kind.name}_${tint.name}.png'),
      );
    }
  });

  testWidgets('nomi in alto', (tester) async {
    tester.setWindow(const Size(900, 330));
    await tester.pumpWidget(
      themed(
        Builder(
          builder: (context) => ColoredBox(
            color: context.colors.page,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 12,
                children: [
                  const Eyebrow('8 canti'),
                  for (final slides in [false, true])
                    TitleStrip<int>(
                      titles: const {0: 'Canti', 1: 'Bibbia', 2: 'Opzioni'},
                      value: 1,
                      slides: slides,
                      onChanged: (_) {},
                    ),
                  TitleStrip<int>(
                    second: true,
                    titles: const {0: 'Aspetto', 1: 'Schermo', 2: 'Temi'},
                    value: 0,
                    onChanged: (_) {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await expectLater(
      find.byType(MaterialApp),
      matchesGoldenFile('goldens/titles.png'),
    );
  });

  testWidgets('pagina di prova', (tester) async {
    tester.setWindow(const Size(1280, 764));
    for (final (name, appearance) in const [
      ('gray', Appearance()),
      ('light', Appearance(ground: Ground.light, accent: Accent.lilac)),
      ('metro', Appearance(look: AppLook.metro)),
      ('desk', Appearance(look: AppLook.desk)),
    ]) {
      for (final (section, title) in ['songs', 'bible', 'settings'].indexed) {
        await tester.pumpWidget(
          GalleryApp(
            key: ValueKey((name, section)),
            initial: appearance,
            section: section,
          ),
        );
        await tester.pumpAndSettle();
        await expectLater(
          find.byType(GalleryApp),
          matchesGoldenFile('goldens/gallery_${title}_$name.png'),
        );
      }
    }
  });
}
