# 003. Rete: WebSocket con mDNS e indirizzo IP

**Data:** 24/12/2026. **Stato:** decisa.

## Scelta

- **PC:** `axum` 0.8.9 con WebSocket e `mdns-sd` 0.23.1 per annunciare `_defpresenter._tcp`.
- **Telefono:** `web_socket_channel` 3.0.3 e `nsd` 5.0.1, che usa la ricerca di sistema di Android.

## Misure

Galaxy S25 con Android 17 (API 37) in Wi-Fi, PC via cavo sulla stessa rete. App con `targetSdk` 37.

| Prova | Risultato |
|---|---|
| Collegamento con IP | 66 ms |
| PC trovato con mDNS, con il permesso | 88 ms |
| Andata e ritorno di un messaggio | Mediana 8,5 ms, 95% sotto 17 ms, massimo 52 ms |
| Avanti, Nero e Indietro dal telefono | Accettati |
| Due "Avanti" con lo stesso `rev` | Il primo passa, il secondo riceve `stale` |

## Android 17: permesso di rete locale

| Caso | Cosa succede |
|---|---|
| IP, senza permesso | Nessun errore: solo un timeout |
| mDNS, senza permesso | Android mostra una **sua finestra** con i PC trovati. Dopo la scelta il collegamento funziona, senza altri permessi |
| Primo rifiuto | Si può chiedere una seconda volta |

La richiesta di Android parla di "dispositivi vicini" e della loro "posizione relativa", non di rete.

Quindi:

- Prima di collegarsi con QR o IP l'app **controlla il permesso**. Non può capirlo dall'errore, perché firewall chiuso
  e permesso mancante danno lo stesso timeout.
- Prima della richiesta di sistema, una frase nostra spiega a cosa serve.
- Se il permesso è negato, resta la ricerca in rete con la finestra di Android.

## Firewall di Windows

- Finché non si preme "Consenti", Windows tiene una regola di blocco e il telefono va in timeout.
- **mDNS funziona anche con il firewall chiuso:** il telefono vede il PC ma non riesce a collegarsi. L'avviso sul PC
  serve proprio in questo caso.
- La regola vale per il percorso dell'eseguibile. L'installer deve crearla, come previsto nella fase 9.
- In ascolto solo su `127.0.0.1` l'avviso non compare: il server minimo della fase 6 non lo farà apparire.

## Indirizzo giusto

Sul PC di prova c'è anche una scheda virtuale di Hyper-V. L'indirizzo della scheda usata per uscire (`connect` su un
socket UDP, senza mandare nulla) è quello giusto. Resta la scelta a mano, come nel mockup.

## Com'è diventata nella fase 7

- Il server ha due porte: una per il proiettore, solo sul PC, e una per i telefoni, che si apre solo se l'utente vuole.
- L'app chiede a Windows se la sua porta è aperta (`INetFwMgr::IsPortAllowed`) e se la rete è pubblica: così spiega
  cosa fare senza aspettare che un telefono fallisca.
- Reti e firewall si ricontrollano ogni 3 secondi. mDNS annuncia solo gli indirizzi delle schede vere.

| Prova dal vero, build release | Risultato |
|---|---|
| QR letto dall'immagine della finestra | Indirizzo giusto, scheda giusta |
| PC trovato con mDNS | 61 ms, dallo stesso PC |
| Firewall chiuso, poi "Consenti" | L'avviso compare, poi sparisce da solo |
| Codice, ricerca, "Avanti" da un client Dart | Meno di 5 ms, dallo stesso PC |

## Com'è diventata nella fase 8

- Il permesso si controlla prima di ogni collegamento. Una finestra nostra spiega a cosa serve, poi arriva quella di Android.
- Senza permesso la ricerca in rete non parte da sola: la avvia chi preme "Cerca i PC in rete".
- Se il PC cambia indirizzo, il telefono lo ritrova con mDNS dal suo `server_id`.
- Chiudere un collegamento morto può restare in attesa per molti secondi: l'app non aspetta e ne apre un altro.

Emulatore con Android 17, PC con la build release:

| Prova | Risultato |
|---|---|
| Rete staccata a metà canto | Avviso dopo 3,0 s, le parole restano |
| Rete riattaccata, con la strofa cambiata nel frattempo | Strofa giusta dopo 8,2 s, compreso il riavvio della rete di Android |
| App del PC chiusa | Avviso dopo 2,3 s, i comandi si spengono |
| App del PC riaperta | Ricollegato da solo, senza rifare il codice |
| App del telefono riaperta | Parole a schermo dopo 2,8 s |
| Permesso tolto dal PC | Il telefono lo dice e richiede il codice |

## Non provato

- Reti con isolamento dei client e reti segnate come pubbliche.
- PC con VPN attiva.
- L'app della fase 8 su un telefono vero: QR, elenco in rete e Wi-Fi spento e riacceso.
- Tablet vero e versioni di Android precedenti.
