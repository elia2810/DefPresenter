part of '../../gallery.dart';

/// Aspetto, pulsanti, slide e cambio strofa.
class _SettingsGallery extends StatefulWidget {
  const _SettingsGallery({
    required this.appearance,
    required this.onAppearance,
    required this.wallpaper,
    required this.onWallpaper,
    required this.parallax,
    required this.onParallax,
    required this.onSongs,
  });

  final Appearance appearance;
  final ValueChanged<Appearance> onAppearance;
  final WallpaperKind wallpaper;
  final ValueChanged<WallpaperKind> onWallpaper;
  final bool parallax;
  final ValueChanged<bool> onParallax;
  final VoidCallback onSongs;

  @override
  State<_SettingsGallery> createState() => _SettingsGalleryState();
}

class _SettingsGalleryState extends State<_SettingsGallery> {
  int _verse = 0;
  int _choice = 0;
  bool _sideBySide = false;
  double _column = 150;
  VerseKind _part = VerseKind.chorus;
  bool _inCategory = true;

  static final _verses = [
    for (final (label, count, from) in _songs.first.blocks)
      Verse(label: label, lines: _sample(count, from).split('\n')),
  ];

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) =>
        _content(_fullPanel(constraints.biggest)),
  );

  Widget _content(Rect panel) {
    final appearance = widget.appearance;
    final change = widget.onAppearance;
    final narrow = panel.width < 700;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fromRect(
          rect: panel,
          child: Panel(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(narrow ? 18 : 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 20,
                children: [
                  Text('Aspetto', style: TextStyles.heading),
                  _Setting(
                    'App sul PC',
                    SegmentedSelector(
                      options: {
                        for (final l in AppLook.values) l: l.mode.label,
                      },
                      value: appearance.look,
                      onChanged: (v) => change(appearance.copyWith(look: v)),
                    ),
                  ),
                  _Setting(
                    'Tema',
                    SegmentedSelector(
                      options: const {
                        Brightness.dark: 'Scuro',
                        Brightness.light: 'Chiaro',
                      },
                      value: appearance.brightness,
                      onChanged: (v) =>
                          change(appearance.copyWith(brightness: v)),
                    ),
                  ),
                  _Setting(
                    'Animazioni',
                    SegmentedSelector(
                      options: {for (final s in MotionSpeed.values) s: s.label},
                      value: appearance.speed,
                      onChanged: (v) => change(appearance.copyWith(speed: v)),
                    ),
                  ),
                  _Setting(
                    'Colore in evidenza',
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        for (final a in Accent.values)
                          SwatchButton(
                            color: a.of(appearance.brightness),
                            semanticLabel: a.label,
                            selected: a == appearance.accent,
                            onTap: () => change(appearance.copyWith(accent: a)),
                          ),
                      ],
                    ),
                  ),
                  _Setting(
                    'Tinta',
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 4,
                      children: [
                        for (final t in Tint.values)
                          SwatchButton(
                            color: t.sample(appearance.brightness),
                            semanticLabel: t.label,
                            selected: t == appearance.tint,
                            onTap: () => change(appearance.copyWith(tint: t)),
                          ),
                      ],
                    ),
                  ),
                  _Setting(
                    'Pannelli',
                    SegmentedSelector(
                      options: const {false: 'Pieni', true: 'Trasparenti'},
                      value: appearance.transparentPanels,
                      onChanged: (v) =>
                          change(appearance.copyWith(transparentPanels: v)),
                    ),
                  ),
                  _Setting(
                    'Sfondo',
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: SegmentedSelector(
                        options: {
                          for (final w in WallpaperKind.values) w: w.label,
                        },
                        value: widget.wallpaper,
                        onChanged: widget.onWallpaper,
                      ),
                    ),
                  ),
                  _Setting(
                    'Lo sfondo segue lo scorrimento',
                    AppSwitch(
                      value: widget.parallax,
                      semanticLabel: 'Lo sfondo segue lo scorrimento',
                      onChanged: widget.onParallax,
                    ),
                  ),
                  _Setting(
                    'Menu a tendina',
                    MenuButton(
                      label: ['Prima scelta', 'Seconda scelta'][_choice],
                      value: _choice,
                      onSelected: (v) => setState(() => _choice = v),
                      options: const [
                        MenuOption(
                          value: 0,
                          label: 'Prima scelta',
                          detail: 'Con una descrizione',
                        ),
                        MenuOption(value: 1, label: 'Seconda scelta'),
                      ],
                    ),
                  ),
                  Row(
                    spacing: 12,
                    children: [
                      for (final kind in WallpaperKind.values.take(2))
                        SizedBox(
                          width: narrow ? 140 : 180,
                          child: OptionCard(
                            compact: true,
                            title: kind.label,
                            selected: kind == widget.wallpaper,
                            onTap: () => widget.onWallpaper(kind),
                            preview: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                Metrics.smallRadius,
                              ),
                              child: SizedBox(
                                height: 86,
                                child: Wallpaper(kind),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                  Text('Pulsanti', style: TextStyles.heading),
                  Wrap(
                    spacing: 10,
                    runSpacing: 10,
                    children: [
                      AppButton(label: 'Importa', primary: true, onTap: () {}),
                      AppButton(label: 'Annulla', onTap: () {}),
                      AppButton(label: 'Nero', active: true, onTap: () {}),
                      const AppButton(label: 'Disattivato', onTap: null),
                      AppButton(
                        icon: IconPaths.next,
                        semanticLabel: 'Avanti',
                        primary: true,
                        onTap: () {},
                      ),
                    ],
                  ),
                  Text('Slide', style: TextStyles.heading),
                  Row(
                    spacing: 12,
                    children: [
                      for (final slide in [
                        SlideView(SlideContent(text: _sample(4))),
                        for (final theme in SlideTheme.samples.skip(1))
                          SlideView(SlideContent.sample, theme: theme),
                        const SlideView(SlideContent.empty, idle: IdleScreen()),
                        const SlideView(
                          SlideContent(
                            text:
                                'Qui comparirà il testo di un versetto lungo, '
                                'che va a capo da solo quando serve, perché chi '
                                'lo ha scritto non ha messo nessun a capo.',
                            reference: 'Giovanni 1:1',
                          ),
                        ),
                        SlideView(SlideContent(text: _sample(12))),
                        const SlideView(SlideContent.empty, black: true),
                      ])
                        Expanded(
                          child: AspectRatio(
                            aspectRatio: 16 / 9,
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(
                                Metrics.smallRadius,
                              ),
                              child: slide,
                            ),
                          ),
                        ),
                    ],
                  ),
                  Text('Parti di un canto', style: TextStyles.heading),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: SizedBox(
                      width: 200,
                      child: VerseTag(
                        label: _part.label,
                        kind: _part,
                        onKind: (kind) => setState(() => _part = kind),
                        onName: (_) {},
                      ),
                    ),
                  ),
                  Text('Categorie e scaletta', style: TextStyles.heading),
                  Align(
                    alignment: Alignment.centerLeft,
                    child: CategoryChip(
                      label: 'Natale',
                      color: 2,
                      selected: _inCategory,
                      onTap: () => setState(() => _inCategory = !_inCategory),
                    ),
                  ),
                  ListRow(
                    leading: CheckMark(_inCategory),
                    title: 'Canto di esempio',
                    marks: const [CategoryMark(0), CategoryMark(1)],
                    action: RowAction(
                      icon: _inCategory ? IconPaths.check : IconPaths.add,
                      active: _inCategory,
                      semanticLabel: 'In scaletta',
                      onTap: () => setState(() => _inCategory = !_inCategory),
                    ),
                    onTap: () => setState(() => _inCategory = !_inCategory),
                  ),
                  const SizedBox(
                    height: 120,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: FreeScreen(),
                      ),
                    ),
                  ),
                  Text('Da scrivania', style: TextStyles.heading),
                  DeskTabs(
                    tabs: const {0: 'Canti', 1: 'Bibbia', 2: 'Impostazioni'},
                    value: _choice,
                    onChanged: (v) => setState(() => _choice = v),
                  ),
                  DeskBar(
                    title: 'Canto di esempio',
                    actions: [AppButton(label: 'Modifica', onTap: () {})],
                  ),
                  SizedBox(
                    height: 170,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          width: _column,
                          child: const Center(child: LiveTag('In proiezione')),
                        ),
                        SizedBox(
                          width: Splitter.thickness,
                          child: Splitter(
                            semanticLabel: 'Larghezza',
                            onDrag: (dx) => setState(
                              () =>
                                  _column = (_column + dx).clamp(130.0, 260.0),
                            ),
                            onEnd: () {},
                          ),
                        ),
                        for (final status in [
                          BlockStatus.idle,
                          BlockStatus.live,
                        ])
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.only(left: 10),
                              child: FittedBox(
                                alignment: Alignment.topLeft,
                                child: SizedBox(
                                  width: 240,
                                  child: SlideCard(
                                    label: 'Strofa 1',
                                    status: status,
                                    slide: SlideView(
                                      SlideContent(text: _sample(2, 0)),
                                    ),
                                    onTap: () {},
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const DeskStatus(
                    main: 'In proiezione: Strofa 1',
                    details: ['Proiettore acceso'],
                  ),
                  Text('Libreria', style: TextStyles.heading),
                  const _LibrarySamples(),
                  _Setting(
                    'Cambio strofa',
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        SegmentedSelector(
                          options: const {
                            false: 'Una sopra l’altra',
                            true: 'Affiancate',
                          },
                          value: _sideBySide,
                          onChanged: (v) => setState(() => _sideBySide = v),
                        ),
                        AppButton(
                          icon: IconPaths.previous,
                          semanticLabel: 'Strofa precedente',
                          onTap: _verse == 0
                              ? null
                              : () => setState(() => _verse--),
                        ),
                        AppButton(
                          icon: IconPaths.next,
                          semanticLabel: 'Strofa successiva',
                          primary: true,
                          onTap: _verse == _verses.length - 1
                              ? null
                              : () => setState(() => _verse++),
                        ),
                      ],
                    ),
                  ),
                  Center(
                    child: SizedBox(
                      width: _sideBySide ? 860 : (narrow ? null : 366),
                      height: _sideBySide ? 420 : 632,
                      child: VerseStage(
                        verses: _verses,
                        index: _verse,
                        sideBySide: _sideBySide,
                        fontSize: _sideBySide ? 33 : 21,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        _Side(
          left: true,
          icon: IconPaths.music,
          label: 'Torna ai canti',
          onTap: widget.onSongs,
        ),
      ],
    );
  }
}

class _Setting extends StatelessWidget {
  const _Setting(this.label, this.control);

  final String label;
  final Widget control;

  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.spaceBetween,
    crossAxisAlignment: WrapCrossAlignment.center,
    spacing: 12,
    runSpacing: 12,
    children: [
      Text(label, style: TextStyles.medium),
      control,
    ],
  );
}

/// Righe, campi, menu con azioni, conferme e avvisi.
class _LibrarySamples extends StatefulWidget {
  const _LibrarySamples();

  @override
  State<_LibrarySamples> createState() => _LibrarySamplesState();
}

class _LibrarySamplesState extends State<_LibrarySamples> {
  int _slider = 40;
  int _choice = 0;
  int _page = 0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 12,
    children: [
      const Row(
        spacing: 12,
        children: [
          Expanded(
            flex: 3,
            child: AppField(label: 'Titolo', hint: 'Canto nuovo'),
          ),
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
          NumberButton(
            label: 'In uso',
            raised: true,
            selected: true,
            onTap: () {},
          ),
          ConfirmButton(
            confirmation: const Confirmation(
              title: 'Rimuovere questa Bibbia?',
              action: 'Rimuovi',
            ),
            onConfirmed: () {},
            anchor: (context, open) => NumberButton(
              icon: IconPaths.close,
              semanticLabel: 'Rimuovi',
              onTap: open,
            ),
          ),
        ],
      ),
      SizedBox(
        height: 60,
        child: PageSlide(
          index: _page,
          pages: [
            for (final (i, detail) in const ['Strofa 2', 'Ritornello'].indexed)
              NextButton(
                title: 'Avanti',
                detail: detail,
                onTap: () => setState(() => _page = 1 - i),
              ),
          ],
        ),
      ),
      AppSlider(
        value: _slider,
        min: 0,
        max: 100,
        semanticLabel: 'Quantità',
        onChanged: (v) => setState(() => _slider = v),
      ),
      Notice(
        title: 'I telefoni non riescono a collegarsi',
        detail: 'Windows considera pubblica questa rete.',
        actions: [AppButton(label: 'Riprova', onTap: () {})],
      ),
      const UpdatePanel(
        title: 'Scarico la versione 0.3.1',
        detail: '42%',
        notes: '• Una novità\n• Un’altra novità',
        progress: 0.42,
        action: 'Riavvia e aggiorna',
        dismiss: 'Più tardi',
      ),
      Row(
        spacing: 12,
        children: [
          QrView(
            semanticLabel: 'QR di esempio',
            dark: [
              for (var i = 0; i < 29 * 29; i++) (i * 7 + i ~/ 29 * 3) % 5 < 2,
            ],
          ),
          for (final icon in [IconPaths.phone, IconPaths.tablet])
            AppIcon(icon, strokeWidth: 1.8),
        ],
      ),
      InfoRow(
        title: 'Canto di lode',
        detail: 'lode.txt, stesso titolo ma testo diverso',
        stackBelow: 520,
        trailing: [
          SegmentedSelector(
            onCard: true,
            options: const {0: 'Tieni entrambi', 1: 'Sostituisci', 2: 'Salta'},
            value: _choice,
            onChanged: (v) => setState(() => _choice = v),
          ),
        ],
      ),
      Row(
        spacing: 12,
        children: [
          ActionMenu(
            alignEnd: false,
            anchor: (context, open) =>
                AppButton(label: 'Altre azioni', onTap: open),
            actions: [
              MenuAction(
                label: 'Importa file',
                detail: 'Anche molti insieme',
                onSelected: () {},
              ),
              MenuAction(
                label: 'Elimina…',
                confirmation: const Confirmation(
                  title: 'Eliminare questo canto?',
                  action: 'Elimina',
                ),
                onSelected: () {},
              ),
            ],
          ),
          Flexible(
            child: Toast(
              title: 'Importazione finita',
              detail: 'Tutto è già cercabile e pronto da proiettare.',
              onClose: () {},
            ),
          ),
        ],
      ),
    ],
  );
}
