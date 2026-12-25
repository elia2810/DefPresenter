import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';
import 'package:presenter_update/presenter_update.dart';

import 'support.dart';

final release = Release(
  version: '9.1.0',
  notes: '• Una novità\n• Un’altra novità',
  file: 'DefPresenter-9.1.0.apk',
  url: Uri.parse('https://example.com/x'),
  size: 67929888,
  sha256: '0' * 64,
);

/// Una pagina delle versioni senza rete.
class FakeUpdates extends Updates {
  FakeUpdates(this.found) : super(installer: Installer.android);

  final FutureOr<Release?> found;
  late Completer<File> file;
  late void Function(double done) progress;
  bool cancelled = false;

  @override
  Future<Release?> find() async => found;

  @override
  Future<File> download(
    Release release,
    Directory folder, {
    required void Function(double done) onProgress,
    Future<void>? cancelled,
  }) {
    progress = onProgress;
    unawaited(cancelled?.then((_) => this.cancelled = true));
    return (file = Completer<File>()).future;
  }
}

void main() {
  testWidgets('scarica e passa il file ad Android', (tester) async {
    final updates = FakeUpdates(release);
    final app = await tester.openApp(updates: updates);
    expect(find.text('C’è una versione nuova'), findsOneWidget);
    expect(find.textContaining('68 MB'), findsOneWidget);

    await tester.click(find.text('Riavvia e aggiorna'));
    updates.progress(0.5);
    await tester.settle();
    expect(find.text('50%'), findsOneWidget);
    updates.file.complete(File('nuovo.apk'));
    await tester.settle();
    expect(app.phone.installed, ['nuovo.apk']);

    // Chi ha chiuso la domanda di Android può riaprirla.
    await tester.click(find.text('Riprova'));
    expect(app.phone.installed, hasLength(2));
  });

  testWidgets('il tasto Indietro vale "Più tardi"', (tester) async {
    final updates = FakeUpdates(release);
    await tester.openApp(updates: updates);
    await tester.click(find.text('Riavvia e aggiorna'));
    expect(await tester.back(), isTrue);
    expect(updates.cancelled, isTrue);
    expect(find.byType(UpdatePanel), findsNothing);
  });

  testWidgets('non copre le parole mentre si canta', (tester) async {
    final answer = Completer<Release?>();
    final app = await tester.openApp(
      memory: known(),
      updates: FakeUpdates(answer.future),
    );
    app.pc.showSong(1, 0);
    await tester.settle();
    answer.complete(release);
    await tester.settle();
    expect(find.byType(UpdatePanel), findsNothing);
  });
}
