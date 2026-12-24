import 'package:defpresenter_desktop/src/app.dart';
import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_engine.dart';

extension DesktopTester on WidgetTester {
  /// Apre l'app con un motore finto. Le misure sono in pixel logici.
  Future<FakeEngine> openApp({
    FakeEngine? engine,
    AppSettings settings = const AppSettings(),
    Size size = const Size(1280, 764),
    String folder = '',
    Future<String?> Function()? pickImage,
  }) async {
    engine ??= FakeEngine();
    view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
    await pumpWidget(
      ProviderScope(
        key: UniqueKey(),
        retry: (_, _) => null,
        overrides: [
          engineProvider.overrideWithValue(engine),
          initialSettingsProvider.overrideWithValue(settings),
          libraryFolderProvider.overrideWithValue(folder),
          if (pickImage != null)
            imagePickerProvider.overrideWithValue(pickImage),
        ],
        child: const DesktopApp(),
      ),
    );
    await pumpAndSettle();
    return engine;
  }

  Future<void> click(Finder finder) async {
    await tap(finder);
    await pumpAndSettle();
  }

  Finder button(String label) => find.bySemanticsLabel(label);
}
