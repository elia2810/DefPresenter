import 'dart:io';

import 'package:defpresenter_desktop/src/app.dart';
import 'package:defpresenter_desktop/src/engine/engine.dart';
import 'package:defpresenter_desktop/src/state/file_picker.dart';
import 'package:defpresenter_desktop/src/state/remote.dart';
import 'package:defpresenter_desktop/src/state/settings.dart';
import 'package:defpresenter_desktop/src/state/update.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';
import 'package:presenter_update/presenter_update.dart';

import 'fake_engine.dart';

extension DesktopTester on WidgetTester {
  /// Apre l'app con un motore finto. Le misure sono in pixel logici.
  Future<FakeEngine> openApp({
    FakeEngine? engine,
    AppSettings settings = const AppSettings(),
    Size size = const Size(1280, 764),
    String folder = '',
    Future<String?> Function()? pickImage,
    FakePicker? picker,
    Future<void> Function(SystemPage page)? openSystemPage,
    Updates? updates,
    Future<void> Function(File file)? install,
    bool still = false,
  }) async {
    engine ??= FakeEngine();
    view
      ..physicalSize = size
      ..devicePixelRatio = 1;
    addTearDown(view.reset);
    // Gli sfondi animati non finiscono mai: così si può aspettare che tutto sia
    // fermo.
    if (still) {
      platformDispatcher.accessibilityFeaturesTestValue =
          const FakeAccessibilityFeatures(disableAnimations: true);
      addTearDown(platformDispatcher.clearAccessibilityFeaturesTestValue);
    }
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
          filePickerProvider.overrideWithValue(picker ?? FakePicker()),
          openSystemPageProvider.overrideWithValue(
            openSystemPage ?? (_) async {},
          ),
          updatesProvider.overrideWithValue(updates),
          installProvider.overrideWithValue(install ?? (_) async {}),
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

  /// Un nome in alto, una scheda o una voce dell'elenco delle pagine.
  Finder named(String name) => find.descendant(
    of: find.byWidgetPredicate(
      (w) => w is TitleStrip || w is DeskTabs || w is NavItem,
    ),
    matching: find.text(name),
  );

  /// Apre un canto dall'elenco, scorrendo se serve.
  Future<void> openSong(String title) async {
    final row = find.byWidgetPredicate((w) => w is ListRow && w.title == title);
    if (row.evaluate().isEmpty) {
      await scrollUntilVisible(
        row,
        120,
        scrollable: find.descendant(
          of: find.byType(GridView),
          matching: find.byType(Scrollable),
        ),
      );
      await pumpAndSettle();
    }
    await click(row.first);
  }

  /// Va a una sezione, e poi a una sua pagina.
  Future<void> goTo(String section, [String? page]) async {
    await click(named(section));
    if (page != null) await click(named(page));
  }

  ProviderContainer get container =>
      ProviderScope.containerOf(element(find.byType(Scaffold)));

  Finder field(String label) => find.descendant(
    of: find.byWidgetPredicate((w) => w is AppField && w.label == label),
    matching: find.byType(TextField),
  );

  Finder button(String label) => find.bySemanticsLabel(label);

  /// Una strofa o un versetto da proiettare, non il suo nome nella barra.
  Finder block(String label) =>
      find.descendant(of: find.byType(TextBlock), matching: find.text(label));
}

/// Sceglie sempre gli stessi file, senza aprire le finestre di Windows.
class FakePicker implements FilePicker {
  @override
  Future<List<String>> songs() async => [r'C:\canti\uno.txt'];

  @override
  Future<String?> folder() async => r'C:\canti';

  @override
  Future<String?> bible() async => r'C:\bibbia.xml';

  @override
  Future<String?> openCopy() async => r'C:\copia.defpresenter';

  @override
  Future<String?> saveCopy(String day) async => 'C:\\$day.defpresenter';
}
