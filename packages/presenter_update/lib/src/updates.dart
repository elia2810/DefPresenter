import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';

import 'app_version.dart';
import 'release.dart';

/// Lo scaricamento non è riuscito. Il messaggio è pronto da mostrare.
class UpdateFailed implements Exception {
  const UpdateFailed(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Cerca e scarica le versioni nuove dalla pagina pubblica del progetto.
///
/// Non manda nulla su chi usa l'app: è la stessa richiesta di chi apre la pagina
/// delle versioni nel browser.
class Updates {
  Updates({
    required this.installer,
    this.current = appVersion,
    Uri? latest,
    this.patience = const Duration(seconds: 10),
  }) : _latest =
           latest ??
           Uri.parse(
             'https://api.github.com/repos/elia2810/DefPresenter/releases/latest',
           );

  final Installer installer;
  final String current;
  final Uri _latest;

  /// Quanto aspettare una risposta prima di lasciar perdere.
  final Duration patience;

  /// La versione nuova, se c'è. `null` anche senza internet: l'app si usa lo
  /// stesso e si riprova al prossimo avvio.
  Future<Release?> find() async {
    final client = _client();
    try {
      final request = await client.getUrl(_latest).timeout(patience);
      request.headers.set('Accept', 'application/vnd.github+json');
      final response = await request.close().timeout(patience);
      if (response.statusCode != HttpStatus.ok) return null;
      final text = await response
          .transform(utf8.decoder)
          .join()
          .timeout(patience);
      final json = jsonDecode(text);
      if (json is! Map<String, dynamic>) return null;
      final release = Release.parse(json, installer);
      if (release == null ||
          isBeta(release.version) ||
          !isNewer(release.version, than: current)) {
        return null;
      }
      return release;
    } on Exception {
      return null;
    } finally {
      client.close(force: true);
    }
  }

  /// Scarica in [folder] e restituisce il file, solo se è identico a quello
  /// pubblicato. [onProgress] riceve quanto è arrivato, da 0 a 1.
  ///
  /// [folder] si svuota prima: serve solo a questo.
  Future<File> download(
    Release release,
    Directory folder, {
    required void Function(double done) onProgress,
    Future<void>? cancelled,
  }) async {
    final client = _client();
    var stopped = false;
    unawaited(
      cancelled?.then((_) {
        stopped = true;
        client.close(force: true);
      }),
    );
    try {
      if (folder.existsSync()) await folder.delete(recursive: true);
      await folder.create(recursive: true);
      final request = await client.getUrl(release.url).timeout(patience);
      final response = await request.close().timeout(patience);
      if (response.statusCode != HttpStatus.ok) {
        throw UpdateFailed('GitHub risponde ${response.statusCode}.');
      }
      final file = File(
        '${folder.path}${Platform.pathSeparator}${release.file}',
      );
      final out = file.openWrite();
      final hash = _Hash();
      var received = 0;
      try {
        // Se per un po' non arriva niente la rete è caduta.
        await for (final chunk in response.timeout(patience * 3)) {
          received += chunk.length;
          if (received > release.size) break;
          hash.add(chunk);
          out.add(chunk);
          onProgress(received / release.size);
        }
      } finally {
        await out.close();
      }
      if (received != release.size || hash.close() != release.sha256) {
        await file.delete();
        throw const UpdateFailed(
          'Il file scaricato è incompleto o diverso da quello pubblicato.',
        );
      }
      return file;
    } on UpdateFailed {
      rethrow;
    } on Exception catch (error) {
      throw UpdateFailed(
        stopped
            ? 'Annullato.'
            : error is FileSystemException
            ? 'Non riesco a salvare il file: ${error.message}.'
            : 'La connessione a internet si è interrotta.',
      );
    } finally {
      client.close(force: true);
    }
  }

  HttpClient _client() => HttpClient()
    ..connectionTimeout = patience
    ..userAgent = 'DefPresenter/$current';
}

/// L'impronta, calcolata mentre il file arriva.
class _Hash {
  _Hash() {
    _input = sha256.startChunkedConversion(
      ChunkedConversionSink.withCallback((digests) => _digest = digests.single),
    );
  }

  late final ByteConversionSink _input;
  Digest? _digest;

  void add(List<int> bytes) => _input.add(bytes);

  String close() {
    _input.close();
    return '$_digest';
  }
}
