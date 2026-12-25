# Pubblicare una versione

Un tag come `v0.2.0` fa tutto da solo: ripete i controlli, prova l'installer, firma l'APK e pubblica la release.

## Una volta sola: la chiave dell'APK

Android accetta un aggiornamento solo se è firmato con la stessa chiave. **Se la perdi, chi ha l'app deve
disinstallarla e rimetterla.** La chiave la crei e la conservi tu: non va nel repo e nessun altro deve avere la password.

1. Crea la chiave. Ti chiede una password e il tuo nome, che finisce dentro ogni APK: puoi scrivere solo "DefPresenter".

   ```powershell
   & "C:\Program Files\Android\Android Studio\jbr\bin\keytool.exe" -genkeypair -keystore "$HOME\Documents\defpresenter.p12" -storetype PKCS12 -alias defpresenter -keyalg RSA -keysize 4096 -validity 10000
   ```

2. Salva `defpresenter.p12` e la password in due posti sicuri, per esempio un gestore di password e una chiavetta.

3. Dai a GitHub ciò che serve per firmare. I segreti si possono usare ma non rileggere, nemmeno dal proprietario.

   ```powershell
   [Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Documents\defpresenter.p12")) | gh secret set ANDROID_KEYSTORE --repo elia2810/DefPresenter
   ```

   Il secondo comando chiede la password senza mostrarla:

   ```powershell
   gh secret set ANDROID_KEYSTORE_PASSWORD --repo elia2810/DefPresenter
   ```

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
