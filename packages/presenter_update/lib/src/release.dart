import 'package:meta/meta.dart';

/// Il file da scaricare, secondo il sistema.
enum Installer {
  windows('exe'),
  android('apk');

  const Installer(this.extension);

  final String extension;
}

/// Una versione pubblicata, con il file per questo sistema.
@immutable
class Release {
  const Release({
    required this.version,
    required this.notes,
    required this.file,
    required this.url,
    required this.size,
    required this.sha256,
  });

  /// Legge la risposta di GitHub. `null` se manca qualcosa: senza impronta un
  /// file non si può controllare, quindi non si scarica.
  static Release? parse(Map<String, dynamic> json, Installer installer) {
    final tag = json['tag_name'];
    final assets = json['assets'];
    if (tag is! String || !tag.startsWith('v') || assets is! List) return null;
    final version = tag.substring(1);
    final file = 'DefPresenter-$version.${installer.extension}';
    for (final asset in assets) {
      if (asset
          case {
            'name': final String name,
            'browser_download_url': final String address,
            'size': final int size,
            'digest': final String digest,
          }
          when name == file) {
        final url = Uri.tryParse(address);
        final hash = RegExp(r'^sha256:([0-9a-f]{64})$').firstMatch(digest)?[1];
        if (url == null || hash == null) return null;
        final body = json['body'];
        return Release(
          version: version,
          notes: body is String ? releaseNotes(body) : '',
          file: file,
          url: url,
          size: size,
          sha256: hash,
        );
      }
    }
    return null;
  }

  final String version;

  /// Cosa cambia, in poche righe semplici.
  final String notes;
  final String file;
  final Uri url;
  final int size;
  final String sha256;
}

/// Le novità dalla pagina della versione: quelle prima di questo segno. Il resto
/// spiega come installare, e a chi ha già l'app non serve.
const notesEnd = '<!-- fine novità -->';

String releaseNotes(String body) {
  final end = body.indexOf(notesEnd);
  if (end < 0) return '';
  return body
      .substring(0, end)
      .replaceAll('\r\n', '\n')
      .split('\n')
      .map(
        (line) => line
            .replaceFirst(RegExp(r'^\s*[-*]\s+'), '• ')
            .replaceAll('**', '')
            .replaceAll('`', '')
            .trimRight(),
      )
      .join('\n')
      .trim();
}
