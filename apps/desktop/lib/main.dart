import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/engine/engine.dart';
import 'src/engine/rust_engine.dart';
import 'src/projector/projector_app.dart';
import 'src/state/settings.dart';

/// Solo per lo sviluppo: una libreria di prova al posto di quella dell'utente.
/// Si sceglie quando si compila, quindi nella versione distribuita non c'è.
const _developmentLibrary = String.fromEnvironment('LIBRARY');

Future<void> main(List<String> arguments) async {
  if (ProjectorApp.handles(arguments)) {
    runApp(ProjectorApp.fromArguments(arguments));
    return;
  }
  await openLibrary(
    _developmentLibrary.isNotEmpty
        ? _developmentLibrary
        : '${Platform.environment['APPDATA']}\\DefPresenter\\libreria.db',
  );
}

/// Apre l'app con la libreria in [path], creandola vuota se non c'è.
Future<void> openLibrary(String path) async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    final engine = await RustEngine.open(path);
    final settings = AppSettings.fromMap(await engine.settings());
    runApp(
      ProviderScope(
        // Le letture sono locali: se una fallisce, riprovare non serve.
        retry: (_, _) => null,
        overrides: [
          engineProvider.overrideWithValue(engine),
          libraryFolderProvider.overrideWithValue(File(path).parent.path),
          initialSettingsProvider.overrideWithValue(settings),
        ],
        child: const DesktopApp(),
      ),
    );
  } on Object catch (error, stack) {
    debugPrintStack(label: '$error', stackTrace: stack);
    runApp(StartupError(message: '$error', path: path));
  }
}
