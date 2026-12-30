import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Dà alla barra del titolo di Windows il colore della pagina. Da sola prende la
/// tinta dello sfondo del desktop.
class WindowFrame extends StatefulWidget {
  const WindowFrame({super.key, required this.child});

  final Widget child;

  @override
  State<WindowFrame> createState() => _WindowFrameState();
}

class _WindowFrameState extends State<WindowFrame> {
  static const _channel = MethodChannel('defpresenter/frame');

  Color? _color;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final color = context.colors.page;
    if (color == _color) return;
    _color = color;
    unawaited(_paint(color));
  }

  static Future<void> _paint(Color color) async {
    int part(double value) => (value * 255).round();
    try {
      await _channel.invokeMethod<void>(
        'color',
        Int32List.fromList([part(color.r), part(color.g), part(color.b)]),
      );
    } on MissingPluginException {
      // Nei test non c'è una finestra.
    } on PlatformException catch (error) {
      debugPrint('Barra del titolo: $error');
    }
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
