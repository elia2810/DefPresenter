# 004. Video degli sfondi: `video_player` con Media Foundation

**Data:** 25/12/2026. **Stato:** decisa.

## Scelta

- `video_player` 2.14.1, il pacchetto ufficiale di Flutter, con `video_player_win` 3.3.2 su Windows: usa Media Foundation,
  che è già nel sistema.
- Un solo formato consigliato, **MP4 con H.264**: si legge su Windows e su Android senza aggiungere nulla.
- Lo sfondo e il testo sono due strati separati (`SlideStage`): cambiando slide il video continua, non riparte.

## Scartati

| Pacchetto | Perché |
|---|---|
| `media_kit` | Porta con sé libmpv: decine di MB in più per uno sfondo |
| `fvp` | Porta con sé FFmpeg. Legge più formati, ma non servono |

## Misure

Build release, proiettore vero su 1920×1080 al 100%, video 1280×720 a 30 fotogrammi al secondo.

| Prova | Risultato |
|---|---|
| Video come schermo d'attesa e dietro alle slide | Si vede, e continua da una slide all'altra |
| Memoria del proiettore con il video | 128 MB |
| CPU del proiettore, disegno animato | Circa il 7% di un core |
| File in più | `video_player_win_plugin.dll` |

## Attenzione

- **La finestra del proiettore registra solo il plugin del video**, in `flutter_window.cpp`. Senza, lo sfondo resta nero e
  non c'è nessun errore.
- Un file che manca o non si legge lascia lo sfondo nero: il testo si vede sempre.
- Le immagini e i video sono copiati accanto alla libreria, con un nome `slide-<numero>`. Non entrano nelle copie di
  sicurezza.
