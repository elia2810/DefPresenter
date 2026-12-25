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

1. Alza la versione in `apps/desktop/pubspec.yaml` e `apps/remote/pubspec.yaml`, uguale nelle due app. Il numero dopo
   il `+` deve crescere sempre: Android lo usa per capire qual è la più nuova.
2. Unisci in `main` con la CI verde.
3. Metti il tag:

   ```powershell
   git tag v0.2.0 main
   ```

   ```powershell
   git push origin v0.2.0
   ```

Se qualcosa non va la release non esce. I motivi sono nella pagina Actions di GitHub.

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
