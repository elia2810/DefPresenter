import 'package:file_selector/file_selector.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final filePickerProvider = Provider((ref) => const FilePicker());

/// Le finestre di Windows per scegliere i file. Dove c'è `null`, o un elenco
/// vuoto, l'utente ha annullato.
class FilePicker {
  const FilePicker();

  // OpenSong usa file senza estensione: serve anche "tutti".
  static const _all = XTypeGroup(label: 'Tutti i file');
  static const _songs = XTypeGroup(
    label: 'Canti',
    extensions: ['txt', 'xml', 'cho', 'crd', 'chopro', 'chordpro', 'pro'],
  );
  static const _bibles = XTypeGroup(label: 'Bibbie', extensions: ['xml']);
  static const copyExtension = 'defpresenter';
  static const _copies = XTypeGroup(
    label: 'Copia di DefPresenter',
    extensions: [copyExtension],
  );

  Future<List<String>> songs() async => [
    for (final file in await openFiles(
      acceptedTypeGroups: const [_songs, _all],
      confirmButtonText: 'Importa',
    ))
      file.path,
  ];

  Future<String?> folder() =>
      getDirectoryPath(confirmButtonText: 'Importa questa cartella');

  Future<String?> bible() async => (await openFile(
    acceptedTypeGroups: const [_bibles, _all],
    confirmButtonText: 'Importa',
  ))?.path;

  Future<String?> openCopy() async => (await openFile(
    acceptedTypeGroups: const [_copies, _all],
    confirmButtonText: 'Ripristina',
  ))?.path;

  /// [day] finisce nel nome proposto.
  Future<String?> saveCopy(String day) async {
    final place = await getSaveLocation(
      suggestedName: 'DefPresenter $day.$copyExtension',
      acceptedTypeGroups: const [_copies],
      confirmButtonText: 'Salva',
    );
    final path = place?.path;
    if (path == null) return null;
    return path.toLowerCase().endsWith('.$copyExtension')
        ? path
        : '$path.$copyExtension';
  }
}
