import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'src/app.dart';
import 'src/state/link.dart';
import 'src/state/store.dart';

Future<void> main() async {
  final binding = WidgetsFlutterBinding.ensureInitialized();
  final store = await PreferencesStore.open();
  final view = binding.platformDispatcher.views.first;
  final tablet = view.physicalSize.shortestSide / view.devicePixelRatio >= 600;
  runApp(
    ProviderScope(
      // Se il PC non risponde riprova già il collegamento.
      retry: (_, _) => null,
      overrides: [
        storeProvider.overrideWithValue(store),
        formProvider.overrideWithValue(tablet ? 'tablet' : 'phone'),
      ],
      child: const RemoteApp(),
    ),
  );
}
