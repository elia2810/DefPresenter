# Crea la chiave che firma l'APK e la consegna a GitHub, che la usa per le
# release. Si lancia una volta sola: chiede una password e fa il resto.
# Se la chiave c'è già non la tocca, la consegna soltanto.
param(
    [string]$File = (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'defpresenter.p12'),
    [string]$Repo = 'elia2810/DefPresenter',
    # Per le prove: la password senza domande, e niente GitHub.
    [Security.SecureString]$Password,
    [switch]$SkipGitHub
)
$ErrorActionPreference = 'Stop'

function Read-Plain([Security.SecureString]$Secret) {
    (New-Object Management.Automation.PSCredential 'x', $Secret).GetNetworkCredential().Password
}

function Find-Keytool {
    $places = @("$env:ProgramFiles\Android\Android Studio\jbr\bin\keytool.exe")
    if ($env:JAVA_HOME) { $places += "$env:JAVA_HOME\bin\keytool.exe" }
    foreach ($place in $places) { if (Test-Path $place) { return $place } }
    $found = Get-Command keytool -ErrorAction SilentlyContinue
    if (-not $found) { throw 'Non trovo keytool: serve Android Studio.' }
    $found.Source
}

$keytool = Find-Keytool
$new = -not (Test-Path $File)
if (-not $Password) {
    if ($new) { Write-Host 'Scegli una password per la chiave: almeno 8 lettere o numeri, senza accenti.' }
    else { Write-Host "La chiave esiste: $File" }
    $Password = Read-Host 'Password' -AsSecureString
    if ($new -and (Read-Plain (Read-Host 'Ancora una volta' -AsSecureString)) -cne (Read-Plain $Password)) {
        throw 'Le due password sono diverse. Non ho creato nulla: riprova.'
    }
}
$plain = Read-Plain $Password
if ($plain -cnotmatch '^[\x21-\x7e]{8,}$') { throw 'Servono almeno 8 caratteri, senza spazi e senza accenti. Riprova.' }

# Passa da una variabile, così non si vede tra i programmi aperti.
$env:DEFPRESENTER_KEY = $plain
try {
    if ($new) {
        & $keytool -genkeypair -keystore $File -storetype PKCS12 -alias defpresenter -keyalg RSA -keysize 4096 `
            -validity 10000 -dname 'CN=DefPresenter' -storepass:env DEFPRESENTER_KEY
        if ($LASTEXITCODE) { throw 'La chiave non è stata creata.' }
    }
    & $keytool -list -keystore $File -alias defpresenter -storepass:env DEFPRESENTER_KEY
    if ($LASTEXITCODE) { throw 'La password non apre la chiave.' }
}
finally {
    Remove-Item Env:DEFPRESENTER_KEY
}

if (-not $SkipGitHub) {
    [Convert]::ToBase64String([IO.File]::ReadAllBytes($File)) | gh secret set ANDROID_KEYSTORE --repo $Repo
    if ($LASTEXITCODE) { throw 'GitHub non ha preso la chiave.' }
    $plain | gh secret set ANDROID_KEYSTORE_PASSWORD --repo $Repo
    if ($LASTEXITCODE) { throw 'GitHub non ha preso la password.' }
}

Write-Host ''
Write-Host "Fatto. La chiave è qui: $File"
Write-Host 'Copiala su una chiavetta e segnati la password: senza, l''app non si potrà più aggiornare.'
