/// Pagina di prova con tutti i componenti. Serve solo durante lo sviluppo:
/// le app la aprono da `lib/main_gallery.dart` e non finisce nelle versioni
/// distribuite.
library;

import 'package:material_ui/material_ui.dart';

import 'presenter_ui.dart';

part 'src/gallery/gallery_bible.dart';
part 'src/gallery/gallery_songs.dart';
part 'src/gallery/gallery_settings.dart';
part 'src/gallery/samples.dart';

class GalleryApp extends StatefulWidget {
  const GalleryApp({
    super.key,
    this.initial = const Appearance(),
    this.section = 0,
  });

  final Appearance initial;

  /// 0 canti, 1 Bibbia, 2 impostazioni e il resto.
  final int section;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  late Appearance _appearance = widget.initial;
  late int _section = widget.section;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DefPresenter, pagina di prova',
    debugShowCheckedModeBanner: false,
    theme: presenterTheme(_appearance),
    builder: (context, child) => LookScope(child: child!),
    home: Scaffold(
      body: SafeArea(
        child: Builder(
          builder: (context) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 14, 20, 12),
                child: TitleStrip<int>(
                  titles: const {0: 'Canti', 1: 'Bibbia', 2: 'Impostazioni'},
                  value: _section,
                  // Come sul telefono, dove non ci stanno tutti.
                  slides: MediaQuery.sizeOf(context).width < 560,
                  onChanged: (section) => setState(() => _section = section),
                ),
              ),
              Expanded(
                child: SectionStack(
                  index: _section,
                  sections: [
                    const _SongsGallery(),
                    const _BibleGallery(),
                    _SettingsGallery(
                      appearance: _appearance,
                      onAppearance: (value) =>
                          setState(() => _appearance = value),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// Sotto questa larghezza i pannelli riempiono la finestra, uno alla volta.
const _narrowWidth = 900.0;

/// Lo spazio di un pannello a tutta finestra.
Rect _fullPanel(Size size) =>
    Rect.fromLTRB(14, 0, size.width - 14, size.height - 14);
