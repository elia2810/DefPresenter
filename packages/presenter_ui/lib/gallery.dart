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
    this.section = 1,
    this.wallpaper = WallpaperKind.hills,
  });

  final Appearance initial;

  /// 0 Bibbia, 1 canti, 2 impostazioni e il resto.
  final int section;
  final WallpaperKind wallpaper;

  @override
  State<GalleryApp> createState() => _GalleryAppState();
}

class _GalleryAppState extends State<GalleryApp> {
  late Appearance _appearance = widget.initial;
  late WallpaperKind _wallpaper = widget.wallpaper;
  late int _section = widget.section;
  bool _parallax = true;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DefPresenter, pagina di prova',
    debugShowCheckedModeBanner: false,
    theme: presenterTheme(_appearance),
    builder: (context, child) => LookScope(child: child!),
    home: Scaffold(
      body: SectionSlider(
        index: _section,
        center: 1,
        parallax: _parallax,
        wallpaper: Wallpaper(_wallpaper),
        sections: <Widget>[
          _BibleGallery(onSongs: () => setState(() => _section = 1)),
          _SongsGallery(
            onBible: () => setState(() => _section = 0),
            onSettings: () => setState(() => _section = 2),
          ),
          _SettingsGallery(
            appearance: _appearance,
            onAppearance: (value) => setState(() => _appearance = value),
            wallpaper: _wallpaper,
            onWallpaper: (value) => setState(() => _wallpaper = value),
            parallax: _parallax,
            onParallax: (value) => setState(() => _parallax = value),
            onSongs: () => setState(() => _section = 1),
          ),
        ].map((section) => SafeArea(child: section)).toList(),
      ),
    ),
  );
}

/// Sotto questa larghezza i pannelli riempiono la finestra, uno alla volta, e i
/// pulsanti laterali scendono in basso.
const _narrowWidth = 900.0;

/// Lo spazio di un pannello a tutta finestra.
Rect _fullPanel(Size size) => size.width < _narrowWidth
    ? Rect.fromLTRB(14, 14, size.width - 14, size.height - 92)
    : Rect.fromLTRB(92, 28, size.width - 92, size.height - 28);

/// Un pulsante laterale, a metà altezza o in basso.
class _Side extends StatelessWidget {
  const _Side({
    required this.left,
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final bool left;
  final String icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < _narrowWidth;
    return Positioned(
      left: left ? 16 : null,
      right: left ? null : 16,
      top: narrow ? null : 0,
      bottom: narrow ? 16 : 0,
      child: Center(
        child: SideButton(icon: icon, semanticLabel: label, onTap: onTap),
      ),
    );
  }
}
