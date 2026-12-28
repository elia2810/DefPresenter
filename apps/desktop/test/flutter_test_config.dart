import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Carica i caratteri: senza, i test disegnano riquadri al posto delle lettere.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  const fonts = {
    'Figtree': 'Figtree',
    'NotoSerif': 'NotoSerif-Bold',
    'RobotoCondensed': 'RobotoCondensed-Bold',
  };
  for (final MapEntry(key: family, value: file) in fonts.entries) {
    final font = File('../../packages/presenter_ui/fonts/$file.ttf')
        .readAsBytesSync();
    final loader = FontLoader('packages/presenter_ui/$family')
      ..addFont(Future.value(ByteData.sublistView(font)));
    await loader.load();
  }
  // Quello di Windows, per l'aspetto da scrivania. Altrove le immagini di
  // riferimento non si controllano, quindi può mancare.
  final windows = FontLoader('Segoe UI');
  for (final name in const ['segoeui', 'seguisb', 'segoeuib']) {
    final file = File('C:/Windows/Fonts/$name.ttf');
    if (!file.existsSync()) continue;
    windows.addFont(Future.value(ByteData.sublistView(file.readAsBytesSync())));
  }
  await windows.load();
  await testMain();
}
