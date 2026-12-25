import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

/// Carica Figtree: senza, i test disegnano riquadri al posto delle lettere.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  TestWidgetsFlutterBinding.ensureInitialized();
  final font = File('../../packages/presenter_ui/fonts/Figtree.ttf')
      .readAsBytesSync();
  final loader = FontLoader('packages/presenter_ui/Figtree')
    ..addFont(Future.value(ByteData.sublistView(font)));
  await loader.load();
  await testMain();
}
