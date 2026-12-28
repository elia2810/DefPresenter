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

## Com'è diventata nella fase 6

- Schermi, processo e PC tenuto sveglio stanno in `rust/projector`, che un thread controlla ogni 100 ms.
- Se il processo muore si riapre subito. Se muore di continuo si riprova con attese crescenti e la regia lo dice.
- **Mai sopra la regia:** se la finestra della regia è sullo schermo scelto, il proiettore non si apre e l'app spiega
  cosa fare. Il controllo vale anche mentre la regia si sta aprendo e non si vede ancora: altrimenti il proiettore la
  copriva all'avvio.
- L'app non sceglie mai uno schermo di sua iniziativa.

| Prova dal vero, build release | Risultato |
|---|---|
| Finestra del proiettore terminata di colpo | Riaperta dopo circa 0,5 s, con la stessa slide |
| Regia terminata di colpo | Proiettore chiuso in circa 0,1 s |
| Dal clic su "Avanti" alla slide cambiata | Circa 70 ms, compreso il tempo di misura |
| PC tenuto sveglio | Sì mentre il proiettore è aperto, no dopo la chiusura |

Queste prove sono fatte con un solo schermo collegato, con la regia spostata fuori dallo schermo.

## Schermo libero, fase 14

- Quando non si presenta la finestra può sparire e lasciare Windows. Il processo resta aperto, quindi non c'è attesa.
- È invisibile con `DWMWA_CLOAK`. Con `SW_HIDE` Flutter passa allo stato nascosto e non disegna più: tornando si vedrebbe
  per un attimo la slide di prima.
- Lo decide `ProjectorApp` e lo dice al runner con il canale `defpresenter/projector`. Prima disegna, poi compare.
- Nasce invisibile: finché non arriva lo stato non copre nulla.

| Prova dal vero, due schermi, build release | Risultato |
|---|---|
| Niente in proiezione | Finestra invisibile, i clic arrivano a Windows |
| Slide proiettata | Copre tutto lo schermo |
| Dal clic sulla strofa alla finestra visibile | Meno di 0,2 s, compreso il tempo di misura |
| Togli | Torna Windows |
| Nero, senza sfondo | Copre lo schermo |

## Attenzione

- Flutter dichiara al proiettore la scala del monitor principale (1,5) anche se il suo è al 100%. L'immagine è
  comunque nitida. La slide va quindi disegnata sulla tela fissa 1920×1080 di `SlideView`, senza usare misure
  logiche della finestra.

## Non provato

- Il cavo staccato a mano: il monitor è stato spento e riacceso da Windows, via software.
- Un proiettore vero e più di due monitor.
