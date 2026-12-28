import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

/// Mette [child] dentro il tema dell'app.
Widget themed(
  Widget child, {
  Key? key,
  Appearance appearance = const Appearance(),
  bool reduceMotion = false,
}) => MaterialApp(
  key: key,
  debugShowCheckedModeBanner: false,
  theme: presenterTheme(appearance),
  builder: (context, child) => LookScope(child: child!),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reduceMotion),
      child: Material(type: MaterialType.transparency, child: child),
    ),
  ),
);

extension SurfaceSize on WidgetTester {
  /// Fissa la finestra di prova, in pixel logici e fisici uguali.
  void setWindow(Size size) {
    view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
  }
}
