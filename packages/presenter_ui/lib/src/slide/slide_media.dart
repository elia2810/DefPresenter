import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:video_player/video_player.dart';

/// Dice dove stanno le immagini e i video delle slide. Senza, quegli sfondi
/// restano neri.
class SlideMedia extends InheritedWidget {
  const SlideMedia({
    super.key,
    required this.folder,
    this.ready,
    required super.child,
  });

  final String folder;

  /// I file già arrivati, se vengono da un altro dispositivo. `null` se ci sono
  /// tutti.
  final Set<String>? ready;

  static File? file(BuildContext context, String? name) {
    final media = context.dependOnInheritedWidgetOfExactType<SlideMedia>();
    if (media == null || name == null) return null;
    if (!(media.ready?.contains(name) ?? true)) return null;
    return File('${media.folder}${Platform.pathSeparator}$name');
  }

  @override
  bool updateShouldNotify(SlideMedia old) =>
      old.folder != folder || !setEquals(old.ready, ready);
}

/// Un video senza audio, che ricomincia da solo.
class LoopingVideo extends StatefulWidget {
  const LoopingVideo({
    super.key,
    required this.file,
    this.fit = BoxFit.cover,
    this.playing = true,
  });

  final File file;
  final BoxFit fit;

  /// Con `false` resta fermo al primo fotogramma, per le anteprime.
  final bool playing;

  @override
  State<LoopingVideo> createState() => _LoopingVideoState();
}

class _LoopingVideoState extends State<LoopingVideo> {
  VideoPlayerController? _controller;

  @override
  void initState() {
    super.initState();
    unawaited(_open());
  }

  @override
  void didUpdateWidget(LoopingVideo old) {
    super.didUpdateWidget(old);
    if (old.file.path != widget.file.path) {
      unawaited(_open());
    } else if (old.playing != widget.playing) {
      unawaited(widget.playing ? _controller?.play() : _controller?.pause());
    }
  }

  /// Un file rovinato, o di un formato che qui non si legge, lascia lo sfondo
  /// nero: il testo si vede lo stesso.
  Future<void> _open() async {
    final before = _controller;
    final controller = VideoPlayerController.file(
      widget.file,
      videoPlayerOptions: VideoPlayerOptions(mixWithOthers: true),
    );
    _controller = controller;
    try {
      await controller.initialize();
      await controller.setVolume(0);
      await controller.setLooping(true);
      if (widget.playing) await controller.play();
    } on Object catch (error) {
      debugPrint('Video non leggibile: $error');
    }
    if (mounted) setState(() {});
    await before?.dispose();
  }

  @override
  void dispose() {
    unawaited(_controller?.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    if (controller == null || !controller.value.isInitialized) {
      return const SizedBox.expand();
    }
    return ClipRect(
      child: FittedBox(
        fit: widget.fit,
        child: SizedBox.fromSize(
          size: controller.value.size,
          child: VideoPlayer(controller),
        ),
      ),
    );
  }
}
