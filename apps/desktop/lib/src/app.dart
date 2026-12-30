import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'shell.dart';
import 'state/settings.dart';
import 'window_frame.dart';

class DesktopApp extends ConsumerWidget {
  const DesktopApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => MaterialApp(
    title: 'DefPresenter',
    debugShowCheckedModeBanner: false,
    theme: presenterTheme(
      ref.watch(settingsProvider.select((s) => s.appearance)),
    ),
    builder: (context, child) => WindowFrame(child: LookScope(child: child!)),
    home: SlideMedia(
      folder: ref.watch(libraryFolderProvider),
      child: const Shell(),
    ),
  );
}

/// Compare se la libreria non si apre: senza, l'app sarebbe una finestra vuota.
class StartupError extends StatelessWidget {
  const StartupError({super.key, required this.message, required this.path});

  final String message;
  final String path;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'DefPresenter',
    debugShowCheckedModeBanner: false,
    theme: presenterTheme(const Appearance()),
    home: Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Panel(
            padding: const EdgeInsets.all(28),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 12,
              children: [
                Text(
                  'Non riesco ad aprire la libreria',
                  style: TextStyles.title,
                ),
                Text(message),
                SelectableText(path, style: TextStyles.small),
              ],
            ),
          ),
        ),
      ),
    ),
  );
}
