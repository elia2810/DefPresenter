# Pubblicare una versione

Un tag come `v0.2.0` fa tutto da solo: ripete i controlli, prova l'installer, firma l'APK e pubblica la release.

## Una volta sola: la chiave dell'APK

Android accetta un aggiornamento solo se è firmato con la stessa chiave. **Se la perdi, chi ha l'app deve
disinstallarla e rimetterla.** La chiave la crei e la conservi tu: non va nel repo e nessun altro deve avere la password.

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File tool\create_key.ps1
```

Chiede una password e fa il resto: crea `defpresenter.p12` nella cartella Documenti e consegna chiave e password a GitHub,
come segreti. GitHub li usa per firmare, ma non li mostra più a nessuno.

Poi copia `defpresenter.p12` su una chiavetta e segnati la password in un posto sicuro.

Chi ha già un APK di prova deve disinstallarlo prima di mettere quello firmato.

## Ogni versione

1. Alza la versione in `apps/desktop/pubspec.yaml`, `apps/remote/pubspec.yaml` e
   `packages/presenter_update/lib/src/app_version.dart`, uguale dappertutto: un test lo controlla. Il numero dopo il `+`
   deve crescere sempre: Android lo usa per capire qual è la più nuova.
2. Scrivi le novità in [novita.md](novita.md): sono ciò che si legge nella finestra dell'aggiornamento.
3. Unisci in `main` con la CI verde.
4. Metti il tag:

   ```powershell
   git tag v0.2.0 main
   ```

   ```powershell
   git push origin v0.2.0
   ```

Se qualcosa non va la release non esce. I motivi sono nella pagina Actions di GitHub.

**Appena esce, tutte le app la propongono al prossimo avvio.** Non pubblicare una versione poco prima di un incontro.
Una release segnata come "pre-release" non viene proposta a nessuno.

## Una beta da far provare

Si lavora sul branch `release/dev`. La versione si scrive come `0.4.0-beta.1` negli stessi tre posti, il tag è
`v0.4.0-beta.1` e si mette su `release/dev` invece che su `main`. Esce come pre-release: il link si manda a chi deve provarla,
e le app non la propongono da sole, nemmeno a chi ha già una beta. Chi la usa riceve poi la versione definitiva.

Le novità sono quelle della versione definitiva, che in [novita.md](novita.md) c'è già.

## Come si aggiornano le app

- All'avvio, e solo lì, l'app chiede a GitHub qual è l'ultima release. Se sta già proiettando non dice nulla.
- Scarica il suo file e ne confronta l'impronta SHA-256 con quella che dà GitHub. Se è diversa lo butta.
- **Windows:** avvia l'installer con `/SILENT /AGGIORNA=si`. Windows chiede il permesso, poi l'app si riapre.
- **Android:** apre la conferma di sistema. Funziona solo se l'APK è firmato con la stessa chiave.
- La 0.2.0 non sa aggiornarsi: la 0.3.0 si installa a mano, sopra la vecchia.

Per provarlo senza pubblicare, compila con `--dart-define=UPDATES=<indirizzo>`: a quell'indirizzo deve rispondere un JSON
come quello di `releases/latest`.

## Provare l'installer senza pubblicare

Ogni pull request lo costruisce e lo prova: installa, apre l'app, installa di nuovo sopra e disinstalla. Il file si
scarica dalla pagina della CI, alla voce `defpresenter-windows`.

Su questo PC serve Inno Setup 6.7:

```powershell
& "${env:ProgramFiles(x86)}\Inno Setup 6\ISCC.exe" installer\defpresenter.iss
```

`tool/test_installer.ps1` installa e disinstalla davvero: è fatto per la CI.

## Registrazione come sviluppatore Android

Per ora non si fa. In Italia l'APK si installa senza. Google estende l'obbligo a tutto il mondo nel 2027, senza ancora una
data per l'Italia: da allora, senza registrazione, chi installa l'app per la prima volta dovrà seguire una procedura lunga.
L'account gratuito vale per pochi telefoni, quello da 25 dollari non ha limiti.
[Regole di Google](https://developer.android.com/developer-verification/guides/faq).
