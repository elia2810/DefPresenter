# 005: più output e pagina web

## Scelta

- **Ogni schermo ha la sua finestra**, cioè un altro processo della stessa app aperto con `--output=<id>` (decisione 001). Un
  guardiano solo le tiene aperte tutte: se se ne chiude una, o si scollega uno schermo, le altre non se ne accorgono.
- **Il server risolve l'aspetto di ogni output** (`rust/server/src/views.rs`). Le parole sono le stesse per tutti; cambiano
  `style`, `idle` e `media`. Chi disegna non sa di quanti output fa parte.
- **La pagina web riceve immagini già fatte**, non testo e tema. Le disegna la regia fuori dallo schermo con gli stessi
  componenti del proiettore (`slide_picture.dart`) e il server le passa così come sono.

## Perché le immagini

Disegnare la slide in JavaScript vorrebbe dire riscrivere `SlideLayout`: due misure del testo diverse, e prima o poi un a capo
diverso tra la sala e la diretta. Con le immagini la pagina è di poche righe e lo sfondo trasparente funziona da solo.

Il prezzo: gli sfondi animati restano fermi e i video non si vedono. Per una diretta di solito si usa un tema trasparente, dove
non ce ne sono.

## Sicurezza della pagina

- L'indirizzo contiene una chiave casuale di 80 bit. Senza, la risposta è 404.
- Il collegamento accetta solo la pagina stessa: `Origin` deve essere uguale a `Host`. Un altro sito non può leggere nulla.
- Sul PC ascolta solo `127.0.0.1`, dalla porta 47490. Da un altro PC si apre soltanto se i telefoni possono collegarsi, sulla
  loro porta.
- Chi guarda non può mandare nulla: né comandi né richieste.

## Scartato, per ora

**NDI.** Serve l'SDK di Vizrt, con una licenza che deve accettare chi distribuisce l'app, e in OBS va installato un plugin a
parte. Le immagini con la trasparenza ci sono già: se servirà, basta mandarle anche lì.
