import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:presenter_update/presenter_update.dart';
import 'package:test/test.dart';

/// Una pagina delle versioni finta, solo su questo computer.
class FakeSite {
  FakeSite(this._server) {
    _server.listen((request) async {
      final response = request.response;
      if (request.uri.path == '/latest') {
        response
          ..statusCode = status
          ..write(answer ?? jsonEncode(release));
      } else {
        response.contentLength = hangs ? content.length : served.length;
        response.add(served);
        if (hangs) return response.flush();
      }
      await response.close();
    });
  }

  static Future<FakeSite> start() async =>
      FakeSite(await HttpServer.bind(InternetAddress.loopbackIPv4, 0));

  final HttpServer _server;
  final content = Uint8List.fromList([
    for (var i = 0; i < 200000; i++) i * 7 % 256,
  ]);
  late List<int> served = content;
  bool hangs = false;
  int status = 200;
  String? answer;
  String version = '0.4.0';

  Uri uri(String path) => Uri.parse('http://127.0.0.1:${_server.port}/$path');

  Map<String, Object?> get release => {
    'tag_name': 'v$version',
    'body':
        '- **Tavola** nuova\r\n- Usa `Esc`\r\n\r\n$notesEnd\r\nCome installare',
    'assets': [
      for (final type in ['exe', 'apk'])
        {
          'name': 'DefPresenter-$version.$type',
          'browser_download_url': '${uri('file.$type')}',
          'size': content.length,
          'digest': 'sha256:${sha256.convert(content)}',
        },
    ],
  };

  Future<void> close() => _server.close(force: true);
}

void main() {
  late FakeSite site;
  late Directory folder;
  Updates updates({String current = '0.3.0'}) => Updates(
    installer: Installer.windows,
    current: current,
    latest: site.uri('latest'),
    patience: const Duration(milliseconds: 400),
  );

  setUp(() async {
    site = await FakeSite.start();
    folder = Directory.systemTemp.createTempSync('aggiornamento');
  });
  tearDown(() async {
    await site.close();
    if (folder.existsSync()) folder.deleteSync(recursive: true);
  });

  test('la versione è quella delle due app', () {
    for (final app in ['desktop', 'remote']) {
      final pubspec = File('../../apps/$app/pubspec.yaml').readAsStringSync();
      final version = RegExp(
        r'^version: ([^+\s]+)',
        multiLine: true,
      ).firstMatch(pubspec)![1];
      expect(version, appVersion, reason: app);
    }
  });

  test('confronto tra versioni', () {
    expect(isNewer('0.3.1', than: '0.3.0'), isTrue);
    expect(isNewer('0.10.0', than: '0.9.9'), isTrue);
    expect(isNewer('1.0.0', than: '0.99.99'), isTrue);
    expect(isNewer('0.3.0', than: '0.3.0'), isFalse);
    expect(isNewer('0.2.9', than: '0.3.0'), isFalse);
    expect(isNewer('0.4.0-prova', than: '0.3.0'), isFalse);
    expect(isNewer('', than: '0.3.0'), isFalse);
    // Le beta vengono prima della definitiva.
    expect(isNewer('0.4.0', than: '0.4.0-beta.1'), isTrue);
    expect(isNewer('0.4.0-beta.10', than: '0.4.0-beta.9'), isTrue);
    expect(isNewer('0.4.0-beta.1', than: '0.3.0'), isTrue);
    expect(isNewer('0.4.0-beta.1', than: '0.4.0'), isFalse);
    expect(isNewer('0.3.9', than: '0.4.0-beta.1'), isFalse);
  });

  test('trova la versione nuova e le sue novità', () async {
    final release = (await updates().find())!;
    expect(release.version, '0.4.0');
    expect(release.file, 'DefPresenter-0.4.0.exe');
    expect(release.notes, '• Tavola nuova\n• Usa Esc');
  });

  test('chi prova una beta passa alla definitiva, mai il contrario', () async {
    expect((await updates(current: '0.4.0-beta.1').find())!.version, '0.4.0');
    site.version = '0.4.0-beta.2';
    for (final current in ['0.3.0', '0.4.0-beta.1', '0.4.0']) {
      expect(await updates(current: current).find(), isNull, reason: current);
    }
  });

  test('niente se è la stessa o più vecchia', () async {
    expect(await updates(current: '0.4.0').find(), isNull);
    expect(await updates(current: '0.5.0').find(), isNull);
  });

  test(
    'senza internet, o con una risposta strana, non succede nulla',
    () async {
      for (final answer in [
        '',
        '[]',
        '{}',
        '{"tag_name":"v9.0.0"}',
        '<html>',
      ]) {
        site.answer = answer;
        expect(await updates().find(), isNull, reason: answer);
      }
      site
        ..answer = null
        ..status = 403;
      expect(await updates().find(), isNull);
      final offline = updates();
      await site.close();
      expect(await offline.find(), isNull);
    },
  );

  test('senza impronta non si aggiorna', () async {
    final json = site.release;
    (json['assets']! as List).cast<Map<String, Object?>>().first.remove(
      'digest',
    );
    site.answer = jsonEncode(json);
    expect(await updates().find(), isNull);
  });

  test('scarica, dice a che punto è e svuota la cartella', () async {
    File('${folder.path}/vecchio.exe').writeAsStringSync('x');
    final release = (await updates().find())!;
    final steps = <double>[];
    final file = await updates().download(
      release,
      folder,
      onProgress: steps.add,
    );
    expect(file.readAsBytesSync(), site.content);
    expect(steps.last, 1);
    expect(folder.listSync(), hasLength(1));
  });

  test('un file diverso non si tiene', () async {
    final release = (await updates().find())!;
    final changed = [...site.content]..[5] ^= 1;
    for (final wrong in [
      changed,
      site.content.sublist(0, 100),
      [...site.content, 1],
    ]) {
      site.served = wrong;
      await expectLater(
        updates().download(release, folder, onProgress: (_) {}),
        throwsA(isA<UpdateFailed>()),
      );
      expect(folder.listSync(), isEmpty);
    }
  });

  test('si può annullare, e una rete ferma non blocca per sempre', () async {
    site
      ..hangs = true
      ..served = site.content.sublist(0, 100000);
    final release = (await updates().find())!;
    final cancel = Completer<void>();
    final download = updates().download(
      release,
      folder,
      onProgress: (_) => cancel.isCompleted ? null : cancel.complete(),
      cancelled: cancel.future,
    );
    await expectLater(
      download,
      throwsA(
        isA<UpdateFailed>().having((e) => e.message, 'testo', 'Annullato.'),
      ),
    );
    await expectLater(
      updates().download(release, folder, onProgress: (_) {}),
      throwsA(isA<UpdateFailed>()),
    );
  });
}
