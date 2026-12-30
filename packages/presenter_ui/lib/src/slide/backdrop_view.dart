import 'package:flutter/widgets.dart';

import '../theme/colors.dart';
import '../wallpaper/wallpaper.dart';
import 'slide_media.dart';
import 'backdrop.dart';

/// Lo sfondo di una slide o dello schermo d'attesa. Riempie lo spazio.
class BackdropView extends StatelessWidget {
  const BackdropView(this.backdrop, {super.key, this.still = false});

  final Backdrop backdrop;

  /// Fermo, per le anteprime piccole.
  final bool still;

  @override
  Widget build(BuildContext context) {
    final file = SlideMedia.file(context, backdrop.file);
    final dim = backdrop.dim / 100;
    return ColoredBox(
      color: backdrop.color,
      child: Stack(
        fit: StackFit.expand,
        children: [
          switch (backdrop.kind) {
            BackdropKind.none || BackdropKind.color => const SizedBox(),
            BackdropKind.drawing => LivingWallpaper(
              backdrop.drawing,
              // Sullo schermo i disegni sono sempre quelli scuri, qualunque sia
              // il tema della regia.
              colors: PresenterColors.of(
                Brightness.dark,
                backdrop.tint,
                Accent.peach,
              ),
              moving: backdrop.moving && !still,
            ),
            _ when file == null => const SizedBox(),
            BackdropKind.image => Image.file(
              file,
              fit: BoxFit.cover,
              excludeFromSemantics: true,
              gaplessPlayback: true,
              errorBuilder: (_, _, _) => const SizedBox(),
            ),
            BackdropKind.video => LoopingVideo(file: file, playing: !still),
          },
          if (dim > 0) ColoredBox(color: Color.fromRGBO(0, 0, 0, dim)),
        ],
      ),
    );
  }
}
