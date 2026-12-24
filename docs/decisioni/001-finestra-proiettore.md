# 001. Finestra del proiettore: secondo processo

**Data:** 24/12/2026. **Stato:** decisa.

## Scelta

La finestra del proiettore è un **secondo processo della stessa app**, avviato con `--projector` e collegato
al server locale come un client qualsiasi.

Era la prima candidata e ha superato tutti i criteri. Come previsto dal piano, `desktop_multi_window` e
`multiview_desktop` non sono stati provati.

## Misure

Build release, Flutter 3.50.4, Windows 11. Regia su 3840×2160 al 150%, proiettore su 1920×1080 al 100%.

| Criterio | Risultato |
|---|---|
| Schermo intero sul monitor scelto | Sì, copre esattamente il monitor |
| Nitidezza, monitor al 100% | 0 pixel sbagliati su 2.073.600, con righe larghe un pixel |
| Nitidezza, monitor al 150% | 0 pixel sbagliati su 8.294.400 |
| Non compare sopra la regia e non ruba il focus | Sì |
| Proiettore scollegato | Finestra nascosta; 0 ms sopra il monitor principale. Regia e proiettore continuano |
| Proiettore ricollegato | Torna al suo posto circa 40 ms dopo il monitor, con la slide aggiornata e nitida |
| Regia chiusa normalmente | Il proiettore si chiude con lei |
| Regia terminata di colpo | Il proiettore si chiude in circa 20 ms |
| Proiettore terminato di colpo | La regia continua |
| Dal comando alla slide disegnata | Mediana 10 ms, massimo 19 ms |
| Memoria in uso (working set) | Regia 100 MB, proiettore 83 MB |
| Memoria privata | Regia 190 MB, proiettore 181 MB |

## Come va fatta

- **Finestra:** `WS_POPUP` con `WS_EX_TOPMOST`, `WS_EX_TOOLWINDOW` e `WS_EX_NOACTIVATE`, creata nel runner C++.
  Non serve nessun plugin.
- **Monitor:** si ricorda con il nome dell'interfaccia (`EnumDisplayDevices` con `EDD_GET_DEVICE_INTERFACE_NAME`),
  non con `\\.\DISPLAY2`, che può cambiare.
- **Scollegamento:** a ogni `WM_DISPLAYCHANGE` la finestra cerca il suo monitor. Se manca si nasconde, se c'è lo
  copre di nuovo. Il controllo si ripete dopo 500 ms, quando Windows ha finito di spostare le finestre.
- **Chiusura:** il motore Rust mette il processo in un Job Object con `KILL_ON_JOB_CLOSE`. È Windows a chiuderlo,
  anche se la regia va in crash.
- **Rust:** il processo del proiettore non lo carica.

## Attenzione

- Flutter dichiara al proiettore la scala del monitor principale (1,5) anche se il suo è al 100%. L'immagine è
  comunque nitida. La slide va quindi disegnata sulla tela fissa 1920×1080 di `SlideView`, senza usare misure
  logiche della finestra.
- La regia deve riaprire il proiettore se il suo processo muore. La prova non lo faceva.

## Non provato

- Il cavo staccato a mano: il monitor è stato spento e riacceso da Windows, via software.
- Un proiettore vero e più di due monitor.
