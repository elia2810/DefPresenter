import 'dart:io';

import 'package:flutter/widgets.dart';

import 'projector.dart';
import 'control.dart';

String? option(List<String> args, String name) {
  for (final a in args) {
    if (a.startsWith('--$name=')) return a.substring(name.length + 3);
  }
  return null;
}

Future<void> main(List<String> args) async {
  WidgetsFlutterBinding.ensureInitialized();
  if (args.contains('--projector')) {
    // Il proiettore non carica Rust: è solo un client.
    runApp(ProjectorApp(port: int.parse(option(args, 'port') ?? '47470')));
  } else {
    await startControl(
      lan: args.contains('--lan'),
      report: option(args, 'report'),
      autoProjector: args.contains('--auto'),
      exe: Platform.resolvedExecutable,
    );
  }
}
