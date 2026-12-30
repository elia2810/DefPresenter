# DefPresenter

App Windows (Flutter + Rust) per proiettare canti e Bibbia, con app Android che
si collega in rete locale. Piano completo: PIANO.md. Mockup: docs/mockup/.

## Regole
- Una fase del piano alla volta, su un branch con PR. Alla fine fermati.
- Lo stato in proiezione vive solo in rust/core. Le interfacce mandano comandi.
- "Aperto" e "in proiezione" sono due cose diverse: aprire altro non toglie nulla dallo schermo.
- rust/core non dipende da rete, Flutter o interfaccia.
- L'app parte vuota: mai includere Bibbie o canti in app, installer, APK o repo.
  Vale anche per mockup, test e fixtures: solo testi segnaposto.
- Un canto è un testo unico. Le slide si ricavano dal testo (righe vuote = nuova slide)
  con l'unica funzione in rust/core, mai ricalcolate altrove e mai salvate.
- Una migrazione del database già uscita non si modifica: se ne aggiunge una nuova.
- Eliminare canti e Bibbie o ripristinare una copia passa da `Engine`, non da `Library`: ciò che è
  in proiezione resta a schermo ma perde il suo id, che SQLite potrebbe dare a un altro canto.
- Le finestre al centro (`ModalLayer`) stanno fuori dal `FocusScope` della regia, altrimenti i tasti
  comandano la proiezione mentre si compila un campo.
- rust/bridge traduce soltanto i tipi: la logica sta in rust/core. Se lo cambi, rigenera il codice Dart.
- I permessi si decidono solo in `rust/server/src/hub.rs` e si controllano a ogni messaggio. Il device_id non autorizza: serve il token.
- Colori, raggi, durate e curve stanno in packages/presenter_ui, mai scritti a mano nelle app.
- Prima di creare un componente guarda la pagina di prova (`main_gallery.dart`): forse c'è già.
  Se ne aggiungi uno, mettilo anche lì e tra le immagini di riferimento.
- L'app desktop ha due modalità, `AppMode.simple` e `AppMode.full`: Semplice è un sottoinsieme di Completa. La modalità cambia ciò
  che si può modificare, mai ciò che è a schermo: quello che in Semplice manca si dice, con un pulsante per aprirlo in Completa.
  Si passa dall'una all'altra solo da `ModeQuestions`. Una funzione nuova va in Completa; in Semplice solo se serve a tutti.
- Lo stile è Metro: nomi grandi in alto e schede tonde. `AppLook` è `simple` (Semplice, telefoni e tablet), `metro` (Completa, come
  nasce) e `desk` (Completa, "Da scrivania"). Sul telefono c'è solo `simple`.
- I componenti sono gli stessi e prendono raggi e altezze da `context.shape`, con `shape(semplice, completa, [a filo])`: mai due
  copie di un componente, mai `Metrics` in quelli usati da tutti. `isDense` è la Completa, `isFlat` solo Da scrivania. Diverso è
  solo il guscio (`shell.dart`, `simple/`, `desk/`).
- Le schede stanno sulla pagina dentro a una `PageArea`, oppure dentro a un `Panel`: è chi le contiene a decidere il colore.
- Il petrolio non si usa più, da nessuna parte: i fondi sono grigio scuro, nero o chiaro (`Ground`).
- Chi scrive un canto vede parti con un'etichetta (`SongBlock`), ma si salva sempre il testo unico con `textOf`. Le parti
  si ricavano dalle slide del motore: `song_blocks.dart` non decide mai dove finisce una slide.
- Le categorie stanno nell'ordine in cui sono nate, e ne hanno solo un numero di colore: la tinta la dà `colors.category`.
- La scaletta sta nel motore, ma aprire il canto dopo è dell'app: "Avanti" a fine canto apre, non proietta mai da solo.
- Con lo schermo libero la finestra del proiettore resta aperta ma invisibile (`DWMWA_CLOAK`). Mai `SW_HIDE`: Flutter
  smette di disegnare e al ritorno si vede per un attimo la slide di prima.
- `colors.accent` è ciò che è scelto, `colors.live` ciò che è in proiezione. In Semplice sono lo stesso colore.
- La barra del titolo prende il colore della pagina da `WindowFrame`: da sola Windows la tinge con lo sfondo del desktop.
- La finestra del proiettore non deve mai aprirsi sopra la regia, nemmeno mentre l'app si avvia.
- Le slide si vedono su più output, ognuno con i suoi temi. Quello `principale` c'è sempre e sta nelle chiavi `projector_*`; gli
  altri in `outputs`. Cosa vede ognuno lo decide solo `rust/server/src/views.rs`: in Dart `themeOn` fa la stessa scelta per le
  anteprime, e se ne cambi una cambi l'altra.
- La pagina web e NDI ricevono immagini disegnate da `slide_picture.dart`, mai testo e tema (decisione 005).
- NDI non sta mai nel repo, nell'app o nell'installer: `rust/ndi` carica quello installato sul PC. Il marchio e il collegamento a
  ndi.video si scrivono come chiede la sua licenza (decisione 006).
- L'aspetto di un canto solo sta nel canto (`songs.look`): una slide si riconosce dalle sue parole, perché non è salvata.
- Nell'editor dei temi si salva con "Salva". Prima di aprire altro si passa da `ThemeEditor.leave`.
- Temi, output e schermo d'attesa sono testi JSON nelle impostazioni: il motore li mette nello stato senza interpretarli, li legge
  solo `SlideTheme`/`IdleScreen` in presenter_ui. Le chiavi si chiamano ancora `slide_styles` e simili, e nel protocollo
  `style`: `SlideTheme.parse` legge anche gli stili della 0.3. Un valore sconosciuto non deve mai fermare la proiezione.
- Immagini e video si indicano con il solo nome del file, controllato da `mediaName` e in Rust da `media::is_name`: mai un
  percorso. Alla rete si danno solo quelli in uso, elencati nello stato.
- Quale tema ha un canto lo decide solo `Library::theme_of`: il suo, poi quello della prima categoria che ne ha uno. Temi e
  categorie si cambiano da `Engine`, così ciò che è in proiezione si aggiorna subito.
- Le parole sono l'unico elemento che c'è sempre in un tema, una volta sola.
- La misura del testo di una slide la decide solo `SlideLayout`. `isSmall` è l'avviso "testo piccolo".
- L'app Android non calcola nulla: mostra lo stato che arriva dal PC e manda comandi. Senza rete
  tiene le ultime parole e spegne i pulsanti.
- I test di `apps/remote` parlano con `FakePc` (`test/fake_pc.dart`), mai con la rete o con i plugin.
- Se cambi il protocollo: aggiorna fixtures/protocol, test Rust, test Dart e docs/protocollo.md.
- Testi dell'app in italiano, nomi nel codice in inglese.
- Niente funzioni fuori piano: scrivile in docs/idee.md.
- Mai segreti o keystore nel repo. La chiave dell'APK la crea e la conserva l'utente (docs/rilascio.md): non crearla per lui.
- Si distribuiscono solo l'installer `.exe` e l'APK firmato, mai la cartella dell'app. Se la build produce un file nuovo,
  `tool/check_contents.sh` si ferma: controlla cos'è prima di aggiungerlo all'elenco.
- Una versione pubblicata viene proposta da tutte le app al prossimo avvio: non mettere mai un tag senza che lo chieda l'utente.
- La versione sta in tre posti, uguali: i due `pubspec.yaml` e `packages/presenter_update/lib/src/app_version.dart`.
- L'app non va su internet per nient'altro che cercare e scaricare aggiornamenti.
- Non modificare il canvas originale del mockup.
- Le scelte tecniche già misurate stanno in docs/decisioni/. Leggile prima di toccare finestra
  del proiettore, ponte Rust o rete.

## Prima di dire che è finito
- dart format, flutter analyze e flutter test
- cargo fmt --check, cargo clippy -- -D warnings e cargo test
- Avvia l'app e prova davvero il percorso toccato
- Di' cosa non hai potuto provare

## Comandi
Dalla radice del repo, dove non è scritto altro:

| Cosa | Comando |
|---|---|
| Dipendenze | `flutter pub get` |
| Formattazione Dart | `dart format .` |
| Analisi Dart | `flutter analyze` |
| Test Dart | `flutter test` dentro `apps/desktop`, `apps/remote` o il pacchetto |
| Elenco degli schermi collegati | `cargo run -p presenter_projector --example schermi`, con `-- --numeri` per vederli a video |
| Reti di questo PC, la migliore per prima | `cargo run -p presenter_server --example rete` |
| Cercare in rete i PC con DefPresenter | `cargo run -p presenter_server --example trova` |
| Pagina di prova dei componenti | `flutter run -d windows -t lib/main_gallery.dart` dentro `apps/desktop` |
| Aggiornare le immagini di riferimento, solo su Windows | `flutter test --update-goldens --tags golden` dentro `packages/presenter_ui`, `apps/desktop` o `apps/remote` |
| Formattazione Rust | `cargo fmt --all` |
| Analisi Rust | `cargo clippy --workspace --all-targets -- -D warnings` |
| Test Rust | `cargo test --workspace` |
| Rigenerare il ponte | `flutter_rust_bridge_codegen generate` dentro `apps/desktop`, poi `cargo fmt --all` e `dart format .` |
| Libreria finta per provare l'app | `cargo run -p presenter_import --example libreria_di_prova -- <file.db>` |
| Avvio con la libreria finta | `flutter run -d windows --dart-define=LIBRARY=<file.db>` dentro `apps/desktop` |
| Prova dell'app con il motore vero | `flutter test integration_test -d windows --dart-define=LIBRARY=<file.db>` dentro `apps/desktop` |
| Provare l'importazione | `cargo run -p presenter_import -- <file o cartelle>`, con `--libreria prova.db` per salvare |
| Avvio Windows | `flutter run -d windows` dentro `apps/desktop` |
| Provare l'aggiornamento | `--dart-define=UPDATES=<indirizzo>` alla build: vedi docs/rilascio.md |
| Avvio Android | `flutter run -d <dispositivo>` dentro `apps/remote` |
| Build Windows | `flutter build windows --release` dentro `apps/desktop` |
| Installer, dopo la build Windows | `& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" installer\defpresenter.iss` |
| Controllo che non ci siano Bibbie o canti | `tool/check_contents.sh <cartella Release o .apk>` in Git Bash |
| Build APK | `flutter build apk --release` dentro `apps/remote` |

Sul PC di sviluppo principale:
- Nel PATH c'è una virgoletta fuori posto dopo la voce di Tailscale: alcuni programmi, come
  `flutter_rust_bridge_codegen`, non trovano `cargo`. Metti `~/.cargo/bin` all'inizio del PATH.
- Dall'emulatore il PC si raggiunge scrivendo l'indirizzo `10.0.2.2`. QR ed elenco in rete si provano
  solo con un telefono vero. L'emulatore `Pixel_10_Pro` è dell'utente: usa `Medium_Phone_API_37.0`.
- I test non devono aprirsi alla rete: `Options` con `address` su `127.0.0.1` e `announce` falso.
  Altrimenti Windows chiede il permesso del firewall per ogni eseguibile di prova.
- `flutter_rust_bridge_codegen` 2.13.0 e `cargo-expand` non sono installati: si aggiungono con
  `cargo install`, chiedendo prima all'utente.
- Flutter 3.50.4 è in `C:\dev\flutter-3.50.4`. Quello nel PATH è una versione
  più vecchia, usata da un altro progetto: non aggiornarlo.
- La toolchain Rust predefinita è GNU. Per questa cartella è impostata la MSVC con
  `rustup override set 1.100.0-x86_64-pc-windows-msvc`.
- L'NDK 28.2.13676358, richiesto dalla build dell'APK, è già installato. Se una versione nuova di
  Flutter ne chiede un altro, Gradle qui non riesce a installarlo da solo: usa
  `android sdk install ndk/<versione>`, con `android` in `cmdline-tools\latest\bin` dell'SDK.

## Fase attuale
Beta della v0.4 su `release/dev`, fasi 17-20 del piano: output e personalizzazione, modalità Semplice e Completa, stile Metro, NDI. Fatte.
Poi si unisce in `main` ed esce la 0.4.0.
