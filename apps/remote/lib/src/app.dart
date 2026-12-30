import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:presenter_ui/presenter_ui.dart';

import 'shell.dart';
import 'state/settings.dart';

class RemoteApp extends ConsumerWidget {
  const RemoteApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final appearance = ref.watch(settingsProvider.select((s) => s.appearance));
    final dark = appearance.ground.brightness == Brightness.dark;
    return MaterialApp(
      title: 'DefPresenter',
      debugShowCheckedModeBanner: false,
      theme: presenterTheme(appearance),
      // Le scritte grandi scelte su Android valgono, ma senza rompere i
      // pulsanti. Per le parole dei canti c'è una misura a parte.
      builder: (context, child) => MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.4,
        child: AnnotatedRegion(
          value: SystemUiOverlayStyle(
            statusBarColor: const Color(0x00000000),
            systemNavigationBarColor: const Color(0x00000000),
            statusBarIconBrightness: dark ? Brightness.light : Brightness.dark,
            systemNavigationBarIconBrightness: dark
                ? Brightness.light
                : Brightness.dark,
          ),
          child: child!,
        ),
      ),
      home: const Shell(),
    );
  }
}
