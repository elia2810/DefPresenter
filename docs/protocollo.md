# Protocollo

Messaggi JSON su WebSocket, `ws://<pc>:<porta>/ws`. Versione 1.

Gli esempi stanno in `fixtures/protocol/` e li leggono sia i test in Rust sia quelli in Dart. Se cambi un messaggio
aggiorna esempi, test, `rust/server/src/protocol.rs`, `packages/presenter_protocol` e questa pagina.

## Le due porte

| Porta | Chi | Quando |
|---|---|---|
| 47470, o la prima libera dopo | Telefoni e tablet, sulla rete locale | Solo se "Consenti il collegamento" è acceso |
| Una qualsiasi, solo su `127.0.0.1` | La finestra del proiettore | Sempre. Può solo guardare |

I telefoni trovano il PC in tre modi: QR, mDNS (servizio `_defpresenter._tcp`, con `v` e `id` nelle proprietà) o
indirizzo scritto a mano. Il QR contiene `defpresenter://pair?h=<ip>&p=<porta>&id=<server_id>`, **mai il codice**.

## Dal client al PC

| Messaggio | Campi | Note |
|---|---|---|
| `hello` | `v`, `device_id`, `name`, `form`, `token`, `output` | Sempre il primo, entro 10 secondi. `form` è `phone`, `tablet` o `projector`. `token` solo se se ne ha uno. `output` lo mandano solo le finestre del proiettore: dalla rete non conta |
| `mirroring` | `on` | Il dispositivo fa vedere le slide a tutto schermo, o ha smesso. Non ha risposta: arriva uno `state` con i temi scelti per lui |
| `claim_control` | `id`, `code` | Il codice a sei cifre letto sul PC |
| `command` | `id`, `action`, altri secondo l'azione | Cambia ciò che è in proiezione |
| `query` | `id`, `what`, altri secondo la richiesta | Chiede dei dati |

| `action` | Campi |
|---|---|
| `show` | `item`: `{"kind":"song","song_id":…}` oppure `{"kind":"chapter","book_id":…,"chapter":…}`, e `index` |
| `next`, `prev` | `rev`: lo stato che si vedeva. Se intanto è cambiato la risposta è `stale` |
| `goto` | `index` |
| `black` | `on`: lo stato voluto, non un'inversione |
| `clear` | |

| `what` | Campi | Risposta |
|---|---|---|
| `songs` | `text`, anche vuoto | Elenco di `id`, `title`, `author` |
| `song` | `song_id` | Il canto con le sue `slides` |
| `bibles` | | Elenco di `id`, `name`, `abbreviation`, `active` |
| `books` | `bible_id`, facoltativo: se manca vale quella in uso sul PC | Elenco di `id`, `code`, `name`, `abbreviation`, `group`, `chapters` |
| `chapter` | `book_id`, `chapter` | Il capitolo con le sue `slides` |

## Dal PC al client

| Messaggio | Campi | Note |
|---|---|---|
| `welcome` | `v`, `server_id`, `name`, `role`, `state` | Risposta a `hello`, con lo stato attuale |
| `state` | `rev`, `black`, `live`, `style`, `idle`, `media` | A ogni cambio. È sempre completo |
| `role` | `role`, `token` | Il permesso è cambiato: `viewer` o `controller`. Il `token` arriva una volta sola e va conservato |
| `result` | `id`, `ok`, `data`, `error` | Risposta a `claim_control`, `command` e `query`, con lo stesso `id` |
| `library_changed` | | Sul PC sono cambiati canti o Bibbie: chi mostra degli elenchi li richieda. Solo a chi può cercare |
| `error` | `error`, `v` | Il collegamento non può continuare, subito dopo si chiude |

`live` è `null` se non c'è niente in proiezione. Altrimenti:

| Campo | Contenuto |
|---|---|
| `kind` con `song_id`, oppure con `book_id` e `chapter` | Cosa è. Mancano se nel frattempo è stato eliminato dalla libreria |
| `title`, `subtitle` | Titolo e autore, oppure capitolo e nome della Bibbia |
| `slides` | Tutte, con `label`, `text` e, per i versetti, `reference` |
| `index` | Quella a schermo. "Dopo" è la successiva |

`style` è il tema di ciò che è in proiezione, `idle` cosa mostrare quando `live` è `null` e `black` è falso. Mancano se
sono quelli soliti: testo bianco su nero, e le colline animate. Chi non li conosce li ignora.

| Campo di `style` | Valori |
|---|---|
| `id`, `name` | Nome scelto dall'utente |
| `background` | `color`, `drawing`, `image`, `video` o `none`, cioè trasparente: su uno schermo resta nero |
| `color` | Il fondo, come `#0f3a4a` |
| `drawing`, `tint` | `hills`, `arches`, `rays`, `stars`; `petrol`, `night`, `plum`, `graphite` |
| `image`, `video` | Il nome di un file, mai un percorso |
| `dim` | Quanto scurire lo sfondo, da 0 a 80 |
| `elements` | Ciò che c'è sopra, dal più lontano al più vicino |
| `ink`, `font`, `shadow`, `uppercase` | Come sono le parole, per le app fino alla 0.3 che non conoscono `elements` |

| Campo di un elemento | Valori |
|---|---|
| `id`, `kind` | `words`, `title`, `author`, `label`, `dots`, `free`, `image`, `shape`, `qr`, `clock`, `date`, `count` |
| `x`, `y`, `w`, `h` | Posizione e misura, in percento dello schermo |
| `size` | Grandezza massima del testo, in percento della larghezza |
| `font` | `figtree`, `serif` o `condensed` |
| `align`, `vertical` | `left`, `center`, `right`; `top`, `middle`, `bottom` |
| `ink`, `opacity` | Colore e opacità (10-100) |
| `line`, `spacing` | Spazio tra le righe (0.9-2) e tra le lettere, in percento della loro grandezza (-5-30) |
| `box`, `box_ink`, `box_lines` | Quanto si vede lo sfondo dietro alla scritta (0-100), il suo colore, e se sta dietro a ogni riga invece che a tutto il riquadro |
| `round`, `edge`, `edge_ink` | Angoli tondi in percento del lato corto (0-50); bordo delle forme in percento della larghezza (0-2) e il suo colore |
| `cover` | L'immagine o il video riempie il riquadro |
| `shadow`, `outline`, `uppercase` | Vero o falso |
| `shape` | `line`, `rectangle`, `circle`, `star`, `cross` |
| `text`, `code` | Il testo libero, l'indirizzo del QR o l'ora del conto; i quadretti del QR |
| `image`, `video` | Il nome di un file |
| `verses_only`, `hidden`, `locked` | Titolo solo con la Bibbia; elemento nascosto; bloccato nell'editor |

Un elemento con un `kind` sconosciuto si salta. Mancano i campi che valgono come al solito.

`idle` ha `kind` (un disegno, `image`, `video`, `black` o `transparent`), `tint`, `moving`, `image` e `video`. Con `free` vero lo schermo del
proiettore resta libero e si vede Windows: vale solo per lui, chi lo rispecchia mostra `kind`.

Un valore sconosciuto vale come quello solito: chi disegna non deve mai fermarsi per un tema che non capisce.

### Immagini e video

`media` elenca i file in uso, sfondi e loghi dei temi, anche quelli che adesso non si vedono: chi rispecchia il proiettore li scarica
prima che servano. Manca se non ce ne sono.

Si prendono dalla stessa porta dei telefoni, con `GET /media/<nome>`. Come per le parole non serve il permesso di comandare,
ma il PC dà **solo i file che sono in `media` in quel momento**: per tutto il resto, libreria compresa, risponde 404. La
finestra del proiettore non li scarica, perché sta sullo stesso PC e legge la cartella.

### Output

Le parole sono uguali per tutti, ma `style`, `idle` e `media` dipendono da chi guarda:

- una finestra del proiettore riceve quelli del suo output;
- un telefono o un tablet in Specchio quelli scelti per lui sul PC, o quelli dell'output che segue;
- tutti gli altri quelli dell'output principale.

Un canto può avere un aspetto fatto apposta, anche diverso da una slide all'altra: in `style` arriva già quello della slide a
schermo.

### Pagina web

Non usa questi messaggi. `GET /live/<chiave>` dà la pagina e `/live/<chiave>/ws` le manda le slide come immagini PNG, una per ogni
cambio. Vedi la [decisione 005](decisioni/005-piu-output.md).

## Errori

| Codice | Significato |
|---|---|
| `version` | Versioni diverse: una delle due app va aggiornata. Chiude |
| `hello_expected` | Il primo messaggio non era `hello`, o era incompleto. Chiude |
| `removed` | Scollegato da chi sta al PC. Chiude |
| `full` | Troppi dispositivi collegati. Chiude |
| `forbidden` | Manca il permesso |
| `wrong_code` | Codice sbagliato. `attempts_left` dice quanti se ne possono ancora provare |
| `too_many_attempts` | Cinque codici sbagliati in un minuto, dallo stesso telefono o dallo stesso indirizzo |
| `stale` | Qualcun altro è arrivato prima |
| `nothing_live`, `at_start`, `at_end` | Non c'è dove andare |
| `not_found` | Il canto, il libro o la slide non esiste più |
| `bad_request`, `internal` | Richiesta incomprensibile, problema del PC |

## Permessi

- Si decidono solo sul PC, a ogni messaggio. Chi non ha il permesso riceve `forbidden` per tutto, anche per ciò che è
  scritto male.
- Il `device_id` serve a riconoscere il telefono nell'elenco e non autorizza nulla: per comandare ci vuole il token.
  Chi si presenta con il `device_id` di un altro non lo scaccia e non ne prende il permesso.
- Il PC salva solo l'impronta del token. Toglierlo dall'elenco, o dargli "Solo lettura", lo annulla.
- Token e codice viaggiano in chiaro sulla rete locale: chi può intercettare il Wi-Fi potrebbe leggerli.

## Regole

- `v` cresce solo quando un cambio non è compatibile. Un campo in più è compatibile: chi non lo conosce lo ignora, e
  così i messaggi di tipo sconosciuto.
- Chi è lento salta gli stati vecchi e riceve l'ultimo.
- Il PC manda un ping ogni 10 secondi e chiude dopo 25 di silenzio. Il client fa lo stesso.
- Se il collegamento cade il client lascia a schermo ciò che c'era e riprova da solo, con attese crescenti. Se arriva
  `error` non riprova.
- Le richieste con l'intestazione `Origin` sono rifiutate: la mandano solo i browser, e una pagina web non deve poter
  leggere cosa è in proiezione né provare i codici. Fa eccezione la pagina web delle slide, che accetta solo se stessa.
