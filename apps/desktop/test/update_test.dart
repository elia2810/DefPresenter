import 'dart:async';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:presenter_ui/presenter_ui.dart';
import 'package:presenter_update/presenter_update.dart';

import 'fake_engine.dart';
import 'support.dart';

final release = Release(
  version: '9.1.0',
  notes: '• Una novità\n• Un’altra novità',
  file: 'DefPresenter-9.1.0.exe',
  url: Uri.parse('https://example.com/x'),
  size: 10,
  sha256: '0' * 64,
);

/// Una pagina delle versioni senza rete.
class FakeUpdates extends Updates {
  FakeUpdates(this.found) : super(installer: Installer.windows);

  final FutureOr<Release?> found;
  int downloads = 0;

  /// Lo scaricamento in corso, da finire o far fallire.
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
    downloads++;
    progress = onProgress;
    unawaited(cancelled?.then((_) => this.cancelled = true));
    return (file = Completer<File>()).future;
  }
}

void main() {
  const title = 'C’è una versione nuova';

  testWidgets('all\'avvio lo chiede, scarica e installa', (tester) async {
    final updates = FakeUpdates(release);
    final installed = <String>[];
    await tester.openApp(
      updates: updates,
      install: (file) async => installed.add(file.path),
    );
    expect(find.text(title), findsOneWidget);
    expect(find.textContaining('è uscita la 9.1.0'), findsOneWidget);
    expect(find.textContaining('Un’altra novità'), findsOneWidget);
    expect(find.textContaining('restano come sono'), findsOneWidget);

    await tester.click(find.text('Riavvia e aggiorna'));
    updates.progress(0.42);
    await tester.pumpAndSettle();
    expect(find.text('42%'), findsOneWidget);
    updates.file.complete(File('nuovo.exe'));
    await tester.pumpAndSettle();
    expect(installed, ['nuovo.exe']);
    expect(find.text('Riavvio DefPresenter'), findsOneWidget);
  });

  testWidgets('più tardi, con il pulsante o con Esc', (tester) async {
    await tester.openApp(updates: FakeUpdates(release));
    await tester.click(find.text('Più tardi'));
    expect(find.byType(UpdatePanel), findsNothing);

    final engine = await tester.openApp(updates: FakeUpdates(release));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.byType(UpdatePanel), findsNothing);
    // La tastiera torna alla regia.
    await tester.click(find.text('Canto di esempio'));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(engine.commands, ['song 5 0']);
  });

  testWidgets('lo scaricamento si annulla', (tester) async {
    final updates = FakeUpdates(release);
    await tester.openApp(updates: updates);
    await tester.click(find.text('Riavvia e aggiorna'));
    await tester.click(find.text('Annulla'));
    expect(updates.cancelled, isTrue);
    updates.file.completeError(const UpdateFailed('Annullato.'));
    await tester.pumpAndSettle();
    expect(find.byType(UpdatePanel), findsNothing);
  });

  testWidgets('se qualcosa va storto si può riprovare', (tester) async {
    final updates = FakeUpdates(release);
    var refused = true;
    var installed = 0;
    await tester.openApp(
      updates: updates,
      install: (_) async {
        if (refused) {
          throw const UpdateFailed('Windows non ha avuto la conferma.');
        }
        installed++;
      },
    );
    await tester.click(find.text('Riavvia e aggiorna'));
    updates.file.completeError(const UpdateFailed('Niente rete.'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Niente rete.'), findsOneWidget);

    await tester.click(find.text('Riprova'));
    updates.file.complete(File('nuovo.exe'));
    await tester.pumpAndSettle();
    expect(find.textContaining('non ha avuto la conferma'), findsOneWidget);

    // Il file c'è già: non si scarica di nuovo.
    refused = false;
    await tester.click(find.text('Riprova'));
    expect((updates.downloads, installed), (2, 1));
  });

  testWidgets('mentre si proietta non disturba', (tester) async {
    final answer = Completer<Release?>();
    final engine = await tester.openApp(updates: FakeUpdates(answer.future));
    await tester.click(find.text('Canto di esempio'));
    await tester.click(tester.block('Strofa 1'));
    answer.complete(release);
    await tester.pumpAndSettle();
    expect(find.byType(UpdatePanel), findsNothing);
    expect(engine.state.live, isNotNull);
  });

  testWidgets('dopo un aggiornamento lo dice, una volta sola', (tester) async {
    final engine = FakeEngine();
    const message = 'DefPresenter è alla versione $appVersion';
    await tester.openApp(engine: engine);
    expect(find.text(message), findsNothing, reason: 'app appena installata');
    expect(engine.saved['app_version'], appVersion);

    engine.saved['app_version'] = '0.0.1';
    await tester.openApp(engine: engine);
    expect(find.text(message), findsOneWidget);
    await tester.openApp(engine: engine);
    expect(find.text(message), findsNothing);
  });
}
