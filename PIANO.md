# Piano: app per proiettare canti e Bibbia

Documento per Claude Code. Leggilo tutto prima di scrivere codice.

- **Prodotto:** un'app Windows che proietta canti e Bibbia in chiesa, più un'app Android (telefono e tablet) che si collega al PC in rete locale.
- **Mockup:** https://claude.ai/artifact/XhHDLcJsmFvjQQXkvZskrU
- **Mockup delle schermate mancanti:** https://claude.ai/artifact/6AbxnoQED8cq5Z15qTLTbw (approvato il 24/12/2026)
- **Account GitHub:** `elia2810`
- **Nome dell'app e del repo:** DefPresenter
- **Repo:** https://github.com/elia2810/DefPresenter (lo crea l'utente a mano, vuoto)
- **Prima versione:** solo Windows e Android. Mac, iPhone e iPad vengono dopo.

---

## 1. Come lavorare

1. Procedi una fase alla volta, nell'ordine scritto qui. Alla fine di ogni fase fermati, mostra cosa funziona e aspetta l'ok.
2. Un branch e una pull request per fase. `main` deve sempre compilare.
3. Una fase è finita solo quando i suoi criteri sono verificati davvero, non quando il codice è scritto. Se qualcosa non l'hai potuto provare, scrivilo nella PR.
4. Il mockup decide aspetto e comportamento. Se tecnicamente non si può seguire, spiega il motivo e proponi l'alternativa prima di cambiare.
5. Non aggiungere funzioni non previste. Le idee vanno in `docs/idee.md`.
6. Le versioni dei pacchetti vanno verificate su pub.dev e crates.io al momento di aggiungerli, poi bloccate con i lockfile nel repo.
7. Interfaccia e documenti in italiano. Nomi nel codice in inglese.
8. Segreti, keystore e password non entrano mai nel repo.
9. Il canvas del mockup non va modificato.

### Decisioni già prese dall'utente

- Flutter per le interfacce, Rust per il motore sul PC.
- App moderna e leggera, prima Windows e poi anche Mac.
- Animazioni in stile Hyprland, elementi che compaiono piano piano.
- Bibbia con due viste: tavola a colori o elenco uguale ai canti.
- Strofe e versetti in verticale, griglia come opzione.
- App mobile con due modalità: Canto e Comando.
- Collegamento con QR, ricerca in rete locale o indirizzo IP.
- **L'app parte vuota:** nessuna Bibbia e nessun canto inclusi. Ognuno mette quello che vuole.
- **Importazione dalle impostazioni:** Bibbie in XML, canti in TXT o altri formati.
- **Un canto è un unico blocco di testo.** Un doppio a capo divide le slide in automatico, come in Holyrics.

### Decisioni prese prima della fase 0 (24/12/2026)

- **Chi può comandare.** Seguire le parole è libero per chi è sulla rete. Per comandare serve il codice a 6 cifre mostrato sul PC; dopo il codice il telefono riceve un token segreto (sezione 5).
- **Slide proiettata:** testo bianco su nero, dimensione automatica. Per i versetti il riferimento compare in piccolo.
- **Etichette delle slide:** una riga come `[Ritornello]` dà il nome alla slide e non viene proiettata. Se è seguita da una riga vuota, passa alla slide dopo. Senza etichetta la slide si chiama "Slide 1", "Slide 2" e così via.
- **Aperto e in proiezione sono due cose diverse,** sul PC come sul telefono. Aprire un altro canto, chiudere un pannello o cambiare capitolo non toglie nulla dallo schermo. Una barra in basso mostra sempre cosa è in proiezione, con Nero, Togli, indietro e avanti.
- **Scelta del monitor:** nelle impostazioni, sezione "Proiettore".
- **Schermate mancanti:** disegnate in un secondo mockup, approvato. Vale quanto il primo.
- **Interruttore "Mostra le slide sul proiettore":** nella sezione "Proiettore". Spento, lo schermo torna libero.
- **Server minimo già nella fase 6,** raggiungibile solo dal PC stesso, per la finestra del proiettore.
- **"Consenti il collegamento" spento** chiude tutto, anche la sola lettura.
- **Mockup nel repo con testi segnaposto:** il repo è pubblico e non contiene canti né versetti.
- **Versione Windows:** si distribuisce solo come `.exe` che installa l'app, mai portabile.
- **APK fuori dal Play Store:** per ora niente registrazione come sviluppatore. Se ne riparla quando Google la chiederà anche in Italia, dal 2027.

---

## 2. Mockup

Leggi il canvas dal link. I due file che contano sono:

| File nel canvas | Contenuto |
|---|---|
| `project/Main.dc.html` | App desktop completa, tutte le schermate e le animazioni |
| `project/Telefono.dc.html` | App mobile completa, layout per telefono, tablet orizzontale e verticale |

Gli altri `.dc.html` aprono le stesse due app in uno stato diverso: usali come riferimento visivo delle singole schermate.

I sorgenti sono copiati in `docs/mockup/` con testi segnaposto e un'anteprima per ogni schermata, così le sessioni successive non dipendono dal link. Se il link non si legge, chiedi all'utente di esportare il design dal canvas (Share, poi Export) e di metterlo in quella cartella.

I file sono HTML: servono a ricavare misure, colori, tempi e logica. Vanno riscritti in Flutter, non convertiti né mostrati in una webview.

### Cose finte nel mockup, da non portare nell'app

- I pulsanti "Simula collegamento" e "Simula cambio dal PC".
- Il QR, che non codifica nulla.
- Tutti i canti e tutti i versetti: l'app vera parte vuota. I versetti del mockup sono scritti a memoria e incompleti, non usarli nemmeno nei test.
- L'elenco dei libri, il numero di capitoli e la scritta "Riveduta Luzzi": arrivano dalla Bibbia importata.
- La barra del titolo disegnata: usa quella vera di Windows o una personalizzata che si comporti allo stesso modo.
- "PC sala", gli indirizzi IP e i dispositivi in elenco.
- Il nome "Canti" nella barra del titolo: l'app si chiama DefPresenter.
- La voce "Telefono e iPad": nella v1 chiamala "Telefono e tablet".
- Il testo "Inquadra il QR, oppure scrivi il codice": il QR serve a seguire, il codice a comandare.
- Sul PC, il canto aperto che coincide con quello in proiezione: vale la decisione della sezione 1.

### Valori di design

Valgono fino alla 0.3. Dalla 0.4 lo stile è Metro (fase 19) e i colori sono quelli di `presenter_ui`: niente petrolio.

Font: **Figtree**, incluso nell'app (deve funzionare senza internet).

Tutti i colori neutri derivano da una tinta `h` e da un moltiplicatore di saturazione `m`, in OKLCH. Flutter non ha OKLCH: scrivi in `presenter_ui` una conversione OKLCH → sRGB con test.

| Tinta | h | m |
|---|---|---|
| Petrolio (predefinita) | 218 | 1 |
| Blu notte | 268 | 1.25 |
| Prugna | 345 | 1 |
| Grafite | 218 | 0.12 |

| Ruolo | Scuro: L, C | Chiaro: L, C |
|---|---|---|
| Cielo (fondo) | 0.40, 0.060·m | 0.87, 0.042·m |
| Sfondo, livello 1 | 0.36, 0.052·m | 0.79, 0.050·m |
| Sfondo, livello 2 | 0.315, 0.043·m | 0.70, 0.060·m |
| Sfondo, livello 3 | 0.265, 0.036·m | 0.60, 0.066·m |
| Pannello | 0.245, 0.030·m | bianco |
| Scheda | 0.31, 0.036·m | 0.96, 0.008·m |
| Scheda al passaggio | 0.375, 0.044·m | 0.925, 0.014·m |
| Testo | 0.965, 0.006 | 0.25, 0.030·m |
| Testo secondario | 0.78, 0.026·m | 0.47, 0.030·m |
| Linee | 0.38, 0.040·m | 0.89, 0.014·m |

| Colore in evidenza | Scuro | Chiaro |
|---|---|---|
| Pesca (predefinito) | `#FFC9AD` | `#A8431A` |
| Cielo | `#A9D4FF` | `#1B5FA8` |
| Menta | `#A8E0C8` | `#0F6B4C` |
| Lilla | `#D6C6FF` | `#5B3FB0` |

Testo sopra il colore in evidenza: `#16252B` nel tema scuro, bianco nel chiaro.

Gruppi della Bibbia, tinta OKLCH: Pentateuco 200, Storici 245, Poetici 290, Profeti maggiori 335, Profeti minori 15, Vangeli e Atti 60, Lettere di Paolo 105, Altre lettere e Apocalisse 160. Luminosità 0.41 (scuro) o 0.88 (chiaro), saturazione 0.055.

Raggi: pannelli 24, pulsanti laterali 20, blocchi 18, righe 14. Pulsanti laterali 60×60. Area minima di tocco 44.

### Animazioni

- Curva principale: `Cubic(0.05, 0.9, 0.1, 1.04)`, con un leggero rimbalzo finale.
- Scorrimento tra Bibbia, Canti e Impostazioni: 750 ms. Lo sfondo si muove meno dell'interfaccia (parallasse).
- Pannelli che si spostano: 650 ms. Cambio strofa in modalità Canto: 700 ms.
- Righe e blocchi entrano dal basso, uno dopo l'altro, a circa 50 ms di distanza.
- Moltiplicatore scelto dall'utente: Lente 1.8, Normali 1, Rapide 0.55.
- Se il sistema chiede meno animazioni, vai direttamente allo stato finale.
- La slide proiettata non aspetta mai le animazioni della regia.

---

## 3. Architettura

```
┌──────────────────────── PC Windows ────────────────────────┐
│  App desktop (Flutter)  ──FFI──►  Motore (Rust)            │
│                                    ├─ SQLite: canti, Bibbie│
│                                    ├─ stato in proiezione  │
│                                    └─ server WebSocket     │
│  Finestra proiettore  ◄──stato─────┘        ▲              │
└─────────────────────────────────────────────┼──────────────┘
                                              │ rete locale
                                   App Android (Flutter puro)
```

**Regola principale:** lo stato vive solo nel motore Rust. PC, proiettore e telefoni mandano comandi e ricevono lo stato aggiornato. Nessuno tiene una propria versione di "cosa è in proiezione".

### Tecnologie

| Parte | Scelta |
|---|---|
| Interfacce | Flutter stabile (al 24/12/2026: 3.50.4, Dart 3.14.4) |
| Ponte Flutter–Rust | `flutter_rust_bridge` 2.13.0 con i Native Assets ([decisione 002](docs/decisioni/002-rust-in-flutter.md)) |
| Finestra del proiettore | Secondo processo della stessa app ([decisione 001](docs/decisioni/001-finestra-proiettore.md)) |
| Database | SQLite con `rusqlite`, SQLite incluso, ricerca FTS5 |
| Lettura XML | `quick-xml`, a flusso, senza caricare entità esterne |
| Server | `axum` con WebSocket, `tokio` |
| Ricerca in rete | mDNS, servizio `_defpresenter._tcp` |
| Stato in Flutter | Riverpod |
| Android | Dart puro: Rust non serve sul telefono |

In Flutter 3.50 è cambiata la distribuzione di Material e Cupertino: controlla le note di rilascio prima di impostare le dipendenze.

### Struttura del repo

```
DefPresenter/
├─ CLAUDE.md
├─ PIANO.md                questo file
├─ README.md
├─ pubspec.yaml            workspace Dart, versione di Flutter
├─ Cargo.toml              workspace Rust
├─ rust-toolchain.toml     versione di Rust
├─ apps/
│  ├─ desktop/             Windows, in futuro macOS
│  └─ remote/              Android, in futuro iOS
├─ packages/
│  ├─ presenter_ui/        tema, animazioni, sfondi, blocchi, SlideView
│  └─ presenter_protocol/  messaggi e client WebSocket in Dart
├─ rust/
│  ├─ core/                database, ricerca, slide, stato. Niente rete e niente Flutter
│  ├─ import/              lettura di Bibbie e canti dai vari formati
│  ├─ server/              WebSocket, mDNS, permessi
│  ├─ projector/           schermi collegati e finestra del proiettore, solo Windows
│  └─ bridge/              funzioni esposte a Flutter
├─ fixtures/
│  ├─ protocol/            messaggi JSON di esempio, usati dai test Rust e Dart
│  └─ import/              piccoli file di prova, uno per ogni formato
├─ docs/
│  ├─ mockup/
│  ├─ decisioni/           una pagina per ogni scelta tecnica importante
│  └─ idee.md
└─ .github/workflows/
```

Se `flutter_rust_bridge` richiede un'altra posizione per `bridge`, segui la sua convenzione e annotalo.

---

## 4. Dati e importazione

### Regola generale

Al primo avvio il database è vuoto. L'app, l'installer e l'APK non contengono Bibbie né canti. Canti e Bibbia mostrano una schermata vuota curata, con i pulsanti "Importa" e, per i canti, "Scrivi un canto". Se manca tutto sul PC, anche il telefono lo dice chiaramente.

### Tabelle

SQLite nella cartella dati dell'utente (`%APPDATA%`), con migrazioni numerate e una copia di sicurezza automatica prima di ogni migrazione.

- `songs`: id, titolo, titolo senza accenti (ordine e doppioni), autore, **testo**, date di creazione e modifica
- `songs_fts`: indice di ricerca su titolo, autore e testo, senza distinguere accenti e maiuscole
- `bibles`: id, nome, sigla, lingua, file di origine
- `bible_books`: Bibbia, codice, nome, sigla, gruppo, ordine
- `bible_verses`: libro, capitolo, versetto, ultimo versetto se ne unisce più di uno, testo
- `settings`: chiave, valore
- `devices`: id, nome, tipo, permesso, impronta del token, ultimo accesso

Le slide di un canto **non** si salvano: si ricavano sempre dal testo.

### Dal testo alle slide

Una sola funzione in `rust/core`, usata da regia, proiettore, telefoni e anteprima:

1. Uniforma gli a capo (`\r\n` e `\r` diventano `\n`).
2. Una riga con soli spazi o tabulazioni vale come riga vuota.
3. **Una o più righe vuote separano due slide.** Tre a capo di fila non creano slide vuote.
4. Un a capo singolo resta un a capo dentro la slide.
5. Righe vuote all'inizio e alla fine del testo si ignorano.
6. Se la prima riga di una slide è solo `[testo]`, diventa l'etichetta e non si proietta.
7. Un'etichetta da sola, seguita da una riga vuota, non crea una slide: passa a quella dopo.

Esempio:

```
[Strofa 1]
Prima riga
Seconda riga

[Ritornello]
Terza riga
Quarta riga

Quinta riga
```

Risultato: tre slide, chiamate "Strofa 1", "Ritornello" e "Slide 3".

Una slide troppo lunga viene rimpicciolita, mai divisa di nascosto. Durante la scrittura un avviso segnala quando il testo diventerebbe troppo piccolo.

Se si modifica un canto mentre è in proiezione, a schermo resta la versione attuale. Le modifiche valgono da quando lo si riproietta.

### Importazione delle Bibbie

Si possono avere più Bibbie insieme. Il formato si riconosce dal contenuto, non dall'estensione.

| Formato | Come si riconosce |
|---|---|
| Zefania | `<XMLBIBLE>`, `<BIBLEBOOK bnumber>`, `<CHAPTER cnumber>`, `<VERS vnumber>` |
| OSIS | `<osis>`, `<div type="book" osisID>`, `<verse osisID="Gen.1.1">` |
| OpenSong | `<bible>`, `<b n>`, `<c n>`, `<v n>` |
| Beblia | `<bible>`, `<testament>`, `<book number>`, `<chapter number>`, `<verse number>` |
| USFX | `<usfx>`, `<book id>`, `<c id>`, `<v id>` |

- OSIS e USFX possono segnare i versetti anche solo con inizio e fine, senza racchiudere il testo: gestisci entrambi i casi.
- Togli note, titoli e riferimenti dal testo dei versetti.
- Ogni libro viene ricondotto a un codice standard, da cui arrivano gruppo, colore e sigla italiana per la tavola. Il nome esteso è quello del file, se presente.
- Accetta canoni diversi: libri deuterocanonici, solo Nuovo Testamento, singoli libri. Tavola ed elenco mostrano solo i libri presenti e si adattano.
- Un libro non riconosciuto si importa lo stesso, in fondo, e viene segnalato.
- Se c'è più di una Bibbia, quella attiva si sceglie nelle impostazioni e dalla schermata Bibbia, dove il mockup mostra il nome della versione.

### Importazione dei canti

| Formato | Priorità | Note |
|---|---|---|
| TXT | v0.1 | Un file per canto, anche molti insieme o una cartella intera |
| Testo incollato | v0.1 | Direttamente nella scrittura del canto |
| OpenLyrics (`.xml`) | v0.1 | Ogni `<verse>` diventa una slide con etichetta |
| OpenSong | v0.1 | XML con testo semplice, spesso senza estensione. Si scartano le righe degli accordi, che iniziano con un punto |
| ChordPro (`.cho`, `.pro`) | v0.1 | Si scartano gli accordi tra parentesi quadre |
| Esportazione da Holyrics (JSON o TXT) | Quando c'è un file vero | Chiedi all'utente un file di esempio prima di scrivere il lettore. Non provare a leggere i formati binari |

Per i TXT:

- Il titolo è nella riga `Titolo:` (o `Title:`) in cima, se c'è. Altrimenti è il nome del file.
- `Autore:`, `Artista:` o `Author:` sono facoltativi.
- Codifiche: UTF-8 con e senza BOM, UTF-16 e Windows-1252. Gli accenti italiani devono arrivare giusti.

Se il file indica l'ordine di esecuzione (`verseOrder` in OpenLyrics, `presentation` in OpenSong), il testo importato lo segue per esteso: il ritornello si ripete dove va cantato, così "Avanti" segue il canto.

Attenzione a ChordPro: lì le parentesi quadre contengono accordi, mentre nel nostro testo una riga `[Ritornello]` è un'etichetta. Converti prima di salvare.

### Comportamento comune

- Dalle impostazioni, oppure trascinando i file sulla finestra.
- Prima di salvare, un riepilogo: formato riconosciuto, quanti canti o libri, capitoli e versetti, eventuali problemi.
- Doppioni: canto identico, si salta. Stesso titolo ma testo diverso: si sceglie se tenerli entrambi, sostituire o saltare, anche per tutti insieme.
- Un file rotto non blocca gli altri. Alla fine c'è l'elenco di cosa non è entrato e perché.
- L'importazione avviene in sottofondo, si può annullare e non lascia mai dati a metà.
- La proiezione in corso non si interrompe.
- Esportazione e ripristino di tutta la libreria in un unico file, per copie di sicurezza e per passare a un altro PC.

### File per i test

Piccoli file scritti apposta in `fixtures/import/`, uno per formato, più casi difficili: codifiche diverse, versetti mancanti, XML rotto. Per una prova con una Bibbia intera si può scaricare la Riveduta 1927, che eBible indica come pubblico dominio (https://ebible.org/bible/details.php?id=ita1927). Non va inserita nel repo né distribuita con l'app.

---

## 5. Collegamento in rete locale

### Permessi

| Ruolo | Come si ottiene | Cosa può fare |
|---|---|---|
| Solo lettura | Basta collegarsi, con QR, elenco in rete o IP | Vedere strofa attuale e successiva |
| Può comandare | Codice a 6 cifre mostrato sul PC, oppure permesso dato dal PC | Tutto il resto |

- Il QR contiene solo l'indirizzo, **mai il codice**: così si può proiettare a tutta l'assemblea senza dare il comando a chiunque.
- Il codice si chiede quando si sceglie "Comando". Questa piccola schermata non è nel mockup: falla nello stesso stile.
- Nel modulo con l'IP, il campo del codice diventa facoltativo.
- Dopo il codice giusto il PC dà al telefono un token casuale, che il telefono conserva e ripresenta a ogni collegamento. Il `device_id` da solo non autorizza nulla. Sul PC si salva solo l'impronta del token.
- Il telefono autorizzato resta autorizzato anche dopo un riavvio, finché il PC non lo rimuove. Rimuoverlo annulla il token.
- Massimo 5 tentativi al minuto per dispositivo e per indirizzo IP, perché il `device_id` si può cambiare.
- Chi è in sola lettura riceve lo stato, ma non può fare ricerche né mandare comandi.
- I permessi si controllano sul server, a ogni comando. Nascondere un pulsante non basta.
- Funziona anche con nessuno al PC: basta che l'app sia aperta e il telefono già autorizzato.

All'inizio "Consenti il collegamento" è spento: accendendolo Windows fa la sua domanda sul firewall, e così si capisce a cosa serve.

QR: `defpresenter://pair?h=<ip>&p=<porta>&id=<id server>`. Porta predefinita 47470, con passaggio alla successiva se occupata.

### Messaggi

JSON su WebSocket, con numero di versione.

Dal telefono:

```json
{"type":"hello","v":1,"device_id":"…","name":"Telefono regia","form":"phone","token":"…"}
{"type":"claim_control","id":1,"code":"482913"}
{"type":"command","id":2,"action":"next","rev":41}
{"type":"command","id":3,"action":"show","item":{"kind":"song","song_id":12},"index":0}
{"type":"query","id":4,"what":"songs","text":"stelle"}
```

Dal PC:

```json
{"type":"welcome","v":1,"server_id":"…","name":"PC sala","role":"viewer","state":{}}
{"type":"state","rev":42,"black":false,"live":{"kind":"song","title":"…","subtitle":"…","slides":[{"label":"Strofa 1","text":"…"}],"index":1}}
{"type":"role","role":"controller","token":"…"}
{"type":"result","id":4,"ok":true,"data":[]}
{"type":"result","id":2,"ok":false,"error":"stale"}
```

- `token` in `hello` è facoltativo. In `role` arriva una volta sola, subito dopo il codice giusto.
- Azioni: `show`, `next`, `prev`, `goto`, `black`, `clear`. `black` porta lo stato voluto (`"on":true`) invece di invertirlo: se due persone premono "Nero" insieme, lo schermo resta nero.
- Le slide dei versetti hanno anche `reference`, per esempio "Giovanni 3:16".
- Ricerche: `songs`, `song`, `bibles`, `books`, `chapter`.
- `rev` cresce a ogni cambio. `next` e `prev` con un `rev` vecchio vengono rifiutati: se due persone premono "Avanti" insieme, si avanza di una strofa sola.
- Lo stato contiene tutte le slide del canto, quindi il telefono mostra "Dopo" senza chiederlo.
- Versione non compatibile: messaggio chiaro che invita ad aggiornare.
- Connessione persa: il telefono lascia le parole a schermo, avvisa in modo discreto e riprova da solo con attese crescenti. Quando torna, riceve lo stato completo.

### Attenzioni

- **Android 17:** le app che puntano all'API 37 o superiore devono dichiarare e chiedere `ACCESS_LOCAL_NETWORK`. Gestisci anche il rifiuto: senza permesso il collegamento con IP va in timeout, senza un errore chiaro ([decisione 003](docs/decisioni/003-rete.md)). https://developer.android.com/privacy-and-security/local-network-permission
- **Firewall di Windows:** il primo avvio può bloccare le connessioni. Succede anche se Windows considera pubblica la rete della chiesa, perché la regola vale solo per le reti private. L'app deve accorgersene e spiegare cosa fare.
- **Più schede di rete o VPN sul PC:** scegli l'indirizzo giusto per il QR e lascia cambiarlo a mano.
- **Wi-Fi con isolamento dei client:** alcune reti impediscono ai dispositivi di vedersi. Se il collegamento non riesce, dillo tra le cause possibili.

---

## 6. Fasi

### Fase 0: preparazione

Va fatta su un PC Windows: l'app Windows si compila solo lì.

1. Controlla gli strumenti: Flutter stabile, Visual Studio con il carico C++ per desktop, Rust con toolchain MSVC, Android SDK, Git, `gh`. Elenca cosa manca e chiedi prima di installare.
2. Leggi i mockup e copiali in `docs/mockup/`.
3. Il repo su GitHub lo crea l'utente a mano, vuoto. Collega questa cartella:
   ```
   git init -b main
   git add PIANO.md
   git commit -m "docs: piano del progetto"
   git remote add origin https://github.com/elia2810/DefPresenter.git
   git push -u origin main
   ```
   Salta i passi già fatti. Se il repo ha un altro nome chiedi l'indirizzo. Se non è vuoto (per esempio ha già un README), scarica prima quello che c'è e uniscilo, senza forzare il push.
4. Crea struttura, workspace, `.gitignore`, `.gitattributes`, `README.md` e `CLAUDE.md` (sezione 7).
5. Aggiungi la CI: analisi, formattazione e test per Dart e Rust, build Windows, build APK.
6. Chiedi conferma delle scelte proposte nella sezione 1.

**Finita quando:** le due app vuote partono su Windows e Android, e la CI è verde.

### Fase 1: prove sui punti rischiosi

Codice minimo, da buttare. Serve a scegliere, non a costruire. Resta su un branch non unito: in `main` vanno solo le decisioni.

**A. Finestra sul proiettore.** È il rischio più grande. Prova in questo ordine e fermati alla prima che passa:

1. **Secondo processo della stessa app**, avviato con `--projector`, collegato al server locale come un qualsiasi client. Una finestra per processo, Flutter stabile, stesso protocollo dei telefoni. È la candidata preferita.
2. `desktop_multi_window`: un motore Flutter per ogni finestra.
3. `multiview_desktop`: tutte le finestre in un solo motore. La sua guida toglie la registrazione dei plugin su Windows: verifica che gli altri plugin funzionino.

L'API multi-finestra ufficiale di Flutter è sperimentale e disponibile solo sul canale `main`: non usarla per ora.

La prova passa se: la finestra va a schermo intero sul monitor scelto, è nitida con monitor a scale diverse (per esempio 100% e 150%), non compare sopra la regia, sopravvive a scollegare e ricollegare il proiettore, e si chiude sempre insieme all'app principale. Misura anche la memoria usata.

**B. Rust dentro Flutter:** una funzione e un flusso di eventi, in build release, su Windows.

**C. Rete:** un telefono Android vero che si collega via WebSocket al PC, con mDNS e con IP.

**Finita quando:** ogni scelta è scritta in `docs/decisioni/` con quello che hai misurato.

### Fase 2: base grafica (`presenter_ui`)

- Tema con tinte, colori in evidenza, chiaro e scuro.
- Animazioni della sezione 2 come componenti riutilizzabili.
- Sfondi: Colline, Arcate, Raggi, Stelle, Tinta unita, immagine dell'utente. Pannelli pieni o trasparenti.
- Blocco di testo con stato "In proiezione", riga di elenco, campo di ricerca, selettore, casella della tavola.
- `SlideView`: tela fissa 1920×1080 scalata, testo che si adatta da solo. Usata ovunque compaia la slide, così gli a capo sono identici su proiettore e anteprime.
- Una pagina di prova che mostra tutti i componenti.

**Finita quando:** la pagina di prova corrisponde al mockup in scuro e chiaro, e ci sono test con immagini di riferimento per i componenti principali.

### Fase 3: motore Rust

- Database e migrazioni.
- Divisione del testo in slide, con le regole della sezione 4.
- Lettori di Bibbie e canti, provabili anche da riga di comando.
- Ricerca di canti e libri.
- Stato della proiezione e tutte le azioni, senza dipendere da rete o interfaccia.

**Finita quando:** i test coprono database vuoto, righe vuote multiple o con spazi, etichette, tutti i formati di importazione, codifiche, doppioni, inizio e fine canto, schermo nero, `rev` vecchio e ricerca con accenti. La ricerca su 5.000 canti generati risponde in meno di 50 ms.

### Fase 4: app desktop

- Apertura animata, pannello centrale, ricerca, elenco che si sposta di lato e blocchi.
- Bibbia a sinistra e impostazioni a destra, con scorrimento di tutta l'interfaccia.
- Bibbia in vista Tavola ed Elenco, capitoli e versetti, scelta della versione.
- Barra "In proiezione" con Nero, Togli, indietro e avanti.
- Impostazioni salvate: Aspetto, Sfondo, Canti e Bibbia.
- Tastiera: frecce e barra spaziatrice per avanti e indietro, `N` per lo schermo nero, `Ctrl+F` per la ricerca ed `Esc` per uscirne. I tasti non devono interferire mentre si scrive.

Durante questa fase i dati arrivano dai file di prova, caricati con un comando di sviluppo che non finisce nella versione distribuita.

**Finita quando:** tutte le schermate del mockup funzionano con dati importati, anche in finestre piccole.

### Fase 5: libreria

Queste schermate sono nel mockup delle schermate mancanti.

- **Impostazioni, nuova sezione "Libreria":** importa Bibbie, importa canti, Bibbie presenti con rimozione, copia di sicurezza e ripristino.
- **Schermate vuote** per Canti e Bibbia.
- **Scrittura di un canto:** titolo, autore e un solo campo di testo grande. A fianco le slide si aggiornano mentre si scrive, divise dal doppio a capo.
- Pulsante "+" accanto alla ricerca, poi modifica, duplica ed elimina, con conferma prima di eliminare.
- Trascinamento dei file sulla finestra.

**Finita quando:** partendo da un'app appena installata e vuota si importano una Bibbia XML completa e una cartella di TXT, si incolla un canto nuovo e tutto è subito cercabile e pronto da proiettare.

### Fase 6: proiezione

- Finestra del proiettore come secondo processo, secondo la decisione 001. Se il processo muore, la regia lo riapre.
- Server minimo su `127.0.0.1`, con lo stesso protocollo della sezione 5. La fase 7 lo apre alla rete.
- Impostazioni, sezione "Proiettore": scelta del monitor, ricordata al riavvio, e interruttore per spegnere la proiezione.
- Schermo nero, dissolvenza breve tra le slide, nessun cursore visibile.
- PC che non va in sospensione durante la proiezione.
- Se il proiettore si scollega, la regia continua e avvisa.

**Finita quando:** si può condurre un culto intero solo dal PC, con canti e versetti.

Qui esce la **v0.1**: app Windows usabile da sola.

### Fase 7: server e permessi

- Il server della fase 6 si apre alla rete locale: mDNS, QR vero, codice, token, dispositivi collegati.
- Impostazioni, sezione "Telefono e tablet", come nel mockup.
- Protocollo della sezione 5, documentato in `docs/protocollo.md`.
- Client Dart in `presenter_protocol`, con riconnessione automatica.

**Finita quando:** gli stessi file in `fixtures/protocol/` passano i test in Rust e in Dart, un dispositivo in sola lettura non riesce a comandare nemmeno mandando messaggi a mano, e 50 client simulati ricevono il cambio strofa in meno di 200 ms.

### Fase 8: app Android

- Collegamento con QR, elenco in rete e IP. Ricorda l'ultimo PC e si ricollega da sola.
- Scelta della modalità, modificabile in ogni momento.
- **Canto:** "Ora" e "Dopo", strofa che sale e si ingrandisce, versi lunghi con rientro, dimensione del testo, schermo sempre acceso.
- **Comando:** canti, Bibbia, blocchi, barra con anteprima, Nero, indietro e avanti. I tasti volume cambiano strofa solo in questa modalità e solo se l'opzione è attiva.
- Layout per telefono, tablet orizzontale e verticale. Un solo APK.
- Tasto o gesto Indietro di Android coerente in ogni schermata.

**Finita quando:** il percorso completo funziona su un telefono vero e su un tablet (anche emulato), spegnendo e riaccendendo il Wi-Fi a metà canto.

### Fase 9: rilascio

- Un solo `.exe` che installa l'app, con la regola del firewall per le reti private. Nessuna versione portabile.
- Prima di tutto: decidere con l'utente la registrazione come sviluppatore Android. Google la estende a tutto il mondo nel 2027, anche per le app fuori dal Play Store.
- APK universale firmato. Il keystore lo crea e lo conserva l'utente: guidalo, non generarlo di nascosto.
- Release GitHub automatica a ogni tag `v*`.
- Controllo che installer e APK non contengano Bibbie o canti.
- Guida breve in italiano: installare, importare Bibbie e canti, scrivere un canto, collegare il proiettore, collegare i telefoni, problemi comuni.
- Prova generale con proiettore e più telefoni collegati.

Qui esce la **v0.2**: Windows e Android insieme.

### Fase 10: tavola, ricerca e aggiornamenti

Mockup: [versione 0.3](https://claude.ai/artifact/XnQexrS695Go7VQVdBXE9w), approvato il 25/12/2026.

- Tavola della Bibbia con libri, capitoli e versetti insieme e, a destra, le versioni con il testo. Un clic sceglie, il
  doppio clic proietta. Se i numeri non ci stanno, due caselle con la freccia mostrano gli altri.
- `Esc` finisce la presentazione. La barra in basso resta sempre, così niente si sposta sotto al mouse.
- La ricerca mette per primo il titolo identico.
- Aggiornamento proposto all'avvio, su Windows e Android, senza perdere nulla.

Qui esce la **v0.3**.

### Fase 11: sfondi e stili

- Schermo d'attesa quando non si presenta nulla: disegni animati, immagine o video.
- Stili delle slide, da creare e modificare, uno per i canti e uno per la Bibbia.

### Fase 12: specchio

- Terza modalità dell'app Android: lo stesso schermo del proiettore, in sola lettura.

### Fase 13: due aspetti

Mockup, approvati il 28/12/2026: [Classico](https://claude.ai/artifact/D63P4Fs1cXxgacDRkEggu2) e
[Da scrivania](https://claude.ai/artifact/LLZdBjLNQeGVspzGzc4Baf). Le funzioni sono le stesse, cambiano solo misure,
colori e disposizione. Valgono anche per le fasi 14, 15 e 16: ogni funzione nuova si fa in tutti e due.

- Al primo avvio si sceglie l'aspetto. Poi si cambia in Impostazioni, Aspetto.
- Anteprima di ciò che è in proiezione sempre in alto a destra, con i comandi sotto. Nelle finestre piccole resta la barra.
- Il canto aperto si può vedere come testo o come slide vere.

### Fase 14: schermo libero e strofe

- Quando non si presenta nulla il proiettore può restare libero: si vede Windows, e la slide compare solo mentre serve.
- Strofa, ritornello e bridge si scelgono da un'etichetta colorata, senza parentesi quadre. Il canto resta un testo unico.

### Fase 15: categorie e scaletta

- Categorie nella schermata dei canti: si creano, si riempiono con i canti già importati o importando direttamente lì.
- Un canto può stare in più categorie.
- Scaletta accanto ai canti, da riempire e riordinare. A fine canto "Avanti" apre il successivo senza proiettarlo.

### Fase 16: temi

- I temi prendono il posto degli stili: elementi da spostare e ridimensionare sulla slide, come testo, titolo, logo, forme,
  orologio e QR.
- Un tema vale per un canto, per una categoria, per tutti i canti o per la Bibbia. Se due categorie di un canto hanno temi
  diversi vince quella più in alto nell'elenco.

### Fase 17: output e personalizzazione

- Più posti dove si vedono le slide: schermi, pagina web per la diretta, telefoni e tablet in Specchio. Ognuno con i suoi temi.
- Editor dei temi con più scelte, e salvataggio esplicito: finché non si salva, sugli schermi resta la versione di prima.
- Un canto può avere un aspetto solo suo, per tutte le slide o solo per alcune.

### Fase 18: Semplice e Completa

- Al posto dei due aspetti ci sono due modalità. Cambiano ciò che si può modificare, mai ciò che è a schermo.
- Semplice è per chi vuole le cose di base; Completa ha tutto. Si passa dall'una all'altra in ogni momento.

### Fase 19: stile Metro

- Nomi delle sezioni in alto, grigio scuro per cominciare, nero e chiaro da scegliere. Niente petrolio.
- App Android e modalità Semplice solo così. Completa nasce così, e può tornare all'aspetto Da scrivania.

### Fase 20: NDI

- Un output in più, in Completa: le slide in rete con NDI, per OBS e i mixer video, con lo sfondo trasparente.
- L'app non contiene NDI: usa quello installato sul PC, e dice dove trovarlo (decisione 006).

Qui esce la **v0.4**.

### Dopo, solo su richiesta

- Modalità Canto come pagina web servita dal PC, per chi non installa nulla. Il protocollo è già adatto.
- Versione macOS.
- iPhone e iPad, che richiedono un Mac con Xcode.
- Importazione da altri programmi e da Word o PowerPoint, dopo aver verificato i formati.

---

## 7. `CLAUDE.md`

Il file è nel repo: [CLAUDE.md](CLAUDE.md). Si aggiorna lì, non qui.

---

## 8. Primo messaggio per Claude Code

```
Leggi PIANO.md per intero e poi il mockup:
https://claude.ai/artifact/XhHDLcJsmFvjQQXkvZskrU

Non scrivere ancora codice. Dimmi:
1. se riesci a leggere project/Main.dc.html e project/Telefono.dc.html
2. quali strumenti mancano su questo PC
3. dubbi o contraddizioni che trovi nel piano
4. le scelte della sezione 1 che devo confermare

Il repo su GitHub l'ho creato io, vuoto: https://github.com/elia2810/DefPresenter
Dopo il mio ok esegui solo la fase 0 e fermati.
```

Per le sessioni successive:

```
Leggi CLAUDE.md e PIANO.md. Esegui solo la fase N.
Prima mostrami come vuoi farla, poi aspetta il mio ok.
```
