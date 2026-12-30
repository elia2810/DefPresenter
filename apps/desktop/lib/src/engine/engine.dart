import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../rust/api/import.dart' hide ImportJob;
import '../rust/api/models.dart';

export '../rust/api/import.dart' hide ImportJob;
export '../rust/api/models.dart';

/// Il motore visto dalle schermate. Quello vero è in Rust; i test ne usano uno
/// finto, così non serve compilarlo.
abstract interface class Engine {
  /// Lo stato attuale della proiezione, poi ogni cambio.
  Stream<ProjectionState> states();

  /// I canti trovati, in tutta la libreria o in una categoria sola.
  Future<List<SongItem>> searchSongs(String query, {int? category});
  Future<SongDetails?> song(int id);
  Future<int> songCount();

  /// Salva un canto nuovo, o le modifiche a quello con questo [id].
  Future<int> saveSong({
    int? id,
    required String title,
    required String author,
    required String text,
  });
  Future<int> duplicateSong(int id);
  Future<void> deleteSong(int id);

  /// Nell'ordine in cui sono nate.
  Future<List<CategoryItem>> categories();

  /// La categoria con questo nome, creandola se non c'è.
  Future<int> addCategory(String name);
  Future<void> renameCategory(int id, String name);

  /// I suoi canti restano in libreria.
  Future<void> deleteCategory(int id);

  /// Mette i canti in una categoria, o li toglie.
  Future<void> categorize(int id, List<int> songs, {required bool inside});

  /// Dà un tema a questi canti, o a una categoria. Con `null` torna quello
  /// solito.
  Future<void> setSongTheme(List<int> songs, String? theme);
  Future<void> setCategoryTheme(int id, String? theme);

  /// Dà a un canto un aspetto fatto apposta. Con `null` torna al suo tema.
  Future<void> setSongLook(int song, String? look);

  /// Gli aspetti fatti apposta per i canti.
  Future<List<String>> songLooks();

  /// Il tema è stato eliminato: chi lo usava torna a quello solito.
  Future<void> forgetTheme(String theme);

  /// Quanti canti hanno scelto ogni tema.
  Future<Map<String, int>> themeUses();

  /// I quadretti di un QR, una riga dopo l'altra. `null` se il testo è troppo
  /// lungo.
  List<bool>? qrCode(String text);

  /// La scaletta, in ordine. Un canto ci sta una volta sola.
  Future<List<SongItem>> setlist();
  Future<void> setSetlist(List<int> songs);

  /// Le slide che si ricavano da un testo. Risponde subito, per l'anteprima
  /// mentre si scrive.
  List<SlideData> splitText(String text);

  Future<List<BibleItem>> bibles();
  Future<BibleItem?> activeBible();
  Future<void> setActiveBible(int id);
  Future<void> deleteBible(int id);
  Future<List<BookItem>> books(int bibleId);
  Future<Set<int>> matchingBooks(int bibleId, String query);
  Future<ChapterDetails?> chapter(int bookId, int number);

  Future<Map<String, String>> settings();
  Future<void> setSetting(String key, String value);

  /// Gli schermi e le finestre del proiettore: lo stato attuale, poi ogni
  /// cambio.
  Stream<ProjectorState> projectorStates();

  /// Lo schermo di ogni output acceso, dato il suo id. Gli altri si chiudono.
  Future<void> showOutputs(Map<String, String> screens);

  /// Le pagine web con le slide: lo stato attuale, poi ogni cambio.
  Stream<WebPages> webStates();

  /// Le pagine web che esistono, date le chiavi nei loro indirizzi.
  Future<void> setWebPages(List<String> keys);

  /// Fa vedere un'immagine PNG a chi guarda una pagina web.
  Future<void> showOnWeb(String key, Uint8List png);

  /// Le slide in rete con NDI: lo stato attuale, poi ogni cambio.
  Stream<NdiStatus> ndiStates();

  /// Gli output NDI accesi: il nome in rete, dato il loro id.
  Future<void> setNdiSources(Map<String, String> sources);

  /// Fa vedere un'immagine in NDI: rosso, verde, blu e trasparenza.
  Future<void> showOnNdi(String id, int width, int height, Uint8List rgba);

  /// Fa comparire per poco un numero su ogni schermo.
  void showScreenNumbers();

  /// Il collegamento dei telefoni: lo stato attuale, poi ogni cambio.
  Stream<RemoteState> remoteStates();

  /// Accetta i telefoni sulla rete locale, oppure li scollega tutti.
  Future<void> setRemote(bool enabled, String? networkId);
  void newRemoteCode();

  /// Ricontrolla subito rete e firewall.
  void checkRemoteAgain();
  Future<void> setDevicePermission(String id, {required bool canCommand});
  Future<void> removeDevice(String id);
  void setWindowTitle(String title);

  Future<FileImport> newImport();
  Future<void> exportLibrary(String path);
  Future<void> restoreLibrary(String path);

  Future<CommandOutcome> showSong(int songId, int index);
  Future<CommandOutcome> showChapter(int bookId, int chapter, int index);
  Future<CommandOutcome> next(int rev);
  Future<CommandOutcome> previous(int rev);
  Future<CommandOutcome> setBlack(bool black);
  Future<CommandOutcome> clear();
}

/// Un'importazione: si leggono i file, si mostra cosa c'è dentro e poi si
/// salva. Dove c'è `null`, l'utente ha annullato e non è cambiato nulla.
abstract interface class FileImport {
  Future<ImportPreview?> read(List<String> paths);

  /// Una scelta per ogni canto dell'anteprima, e i nomi delle categorie in cui
  /// metterli: se mancano si creano.
  Future<ImportResult?> saveSongs(
    List<DuplicateChoice> choices,
    List<String> categories,
  );
  Future<int?> saveBible(int index, String name, String abbreviation);

  ImportProgress get progress;
  void cancel();
}

/// Si imposta in `main`, prima di aprire l'app.
final engineProvider = Provider<Engine>(
  (ref) => throw UnimplementedError('engineProvider'),
);
