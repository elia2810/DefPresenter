# Protocollo

Messaggi JSON su WebSocket, `ws://<pc>:<porta>/ws`. La porta è 47470, o la prima libera dopo.

Gli esempi stanno in `fixtures/protocol/` e li leggono sia i test in Rust sia quelli in Dart. Se cambi un messaggio
aggiorna esempi, test, `rust/server/src/protocol.rs`, `packages/presenter_protocol` e questa pagina.

## Stato attuale

| Parte | Fase |
|---|---|
| `hello`, `welcome`, `state`, `error` | 6, usati dalla finestra del proiettore |
| `command` e `query` | 6: rispondono sempre `forbidden`. Dalla 7 funzionano per chi ha il permesso |
| `claim_control`, `role`, `token`, `server_id`, nome del PC | 7 |

Nella fase 6 il server ascolta solo su `127.0.0.1`.

## Dal client al PC

| Messaggio | Campi | Note |
|---|---|---|
| `hello` | `v`, `device_id`, `name`, `form` | Sempre il primo, entro 10 secondi. `form` è `phone`, `tablet` o `projector` |
| `command` | `id`, `action`, `rev`… | Cambia ciò che è in proiezione |
| `query` | `id`, `what`… | Chiede dei dati |

## Dal PC al client

| Messaggio | Campi | Note |
|---|---|---|
| `welcome` | `v`, `role`, `state` | Risposta a `hello`, con lo stato attuale. `role` per ora è sempre `viewer` |
| `state` | `rev`, `black`, `live` | A ogni cambio. È sempre completo |
| `result` | `id`, `ok`, `error` | Risposta a `command` e `query`, con lo stesso `id` |
| `error` | `error`, `v` | Il collegamento non può continuare, subito dopo si chiude |

`live` è `null` se non c'è niente in proiezione. Altrimenti:

| Campo | Contenuto |
|---|---|
| `kind` | `song` o `chapter`. Manca se nel frattempo è stato eliminato dalla libreria |
| `title`, `subtitle` | Titolo e autore, oppure capitolo e nome della Bibbia |
| `slides` | Tutte, con `label`, `text` e, per i versetti, `reference` |
| `index` | Quella a schermo. "Dopo" è la successiva |

## Errori

| Codice | Significato |
|---|---|
| `forbidden` | Manca il permesso |
| `version` | Versioni diverse: una delle due app va aggiornata |
| `hello_expected` | Il primo messaggio non era `hello` |

## Regole

- `v` cresce solo quando un cambio non è compatibile. Un campo in più è compatibile: chi non lo conosce lo ignora, e
  così i messaggi di tipo sconosciuto.
- Chi è lento salta gli stati vecchi e riceve l'ultimo.
- Se il collegamento cade, il client lascia a schermo ciò che c'era e si ricollega da solo.
- Le richieste con l'intestazione `Origin` sono rifiutate: la mandano solo i browser, e una pagina web aperta sul PC
  non deve poter leggere cosa è in proiezione.
