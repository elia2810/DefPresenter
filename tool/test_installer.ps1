# Prova l'installer come farebbe un utente: installa, apre l'app, installa di
# nuovo sopra e disinstalla. Cambia programmi e firewall: è fatto per la CI.
param([Parameter(Mandatory)][string]$Installer)
$ErrorActionPreference = 'Stop'

$folder = "$env:ProgramFiles\DefPresenter"
$exe = "$folder\defpresenter.exe"
# La libreria di prova sta a parte, mai in quella vera.
$env:APPDATA = Join-Path ([IO.Path]::GetTempPath()) "defpresenter-$PID"
$library = "$env:APPDATA\DefPresenter\libreria.db"
New-Item -ItemType Directory $env:APPDATA | Out-Null

if (Test-Path $folder) { throw "DefPresenter è già installata in ${folder}: questa prova la toglierebbe" }

function Assert-That([bool]$Condition, [string]$What) {
    if (-not $Condition) { throw "NO: $What" }
    Write-Host "ok: $What"
}

function Invoke-Setup([string]$Path) {
    $setup = Start-Process $Path '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART' -Wait -PassThru
    if ($setup.ExitCode) { throw "$Path finisce con $($setup.ExitCode)" }
}

function Get-Rule {
    @(Get-NetFirewallApplicationFilter -Program $exe -ErrorAction SilentlyContinue | Get-NetFirewallRule)
}

function Assert-Rules {
    $rules = Get-Rule
    Assert-That ($rules.Count -eq 2) "due regole del firewall, trovate: $($rules.Count)"
    $right = $rules | Where-Object {
        $_.Enabled -eq 'True' -and $_.Action -eq 'Allow' -and $_.Direction -eq 'Inbound' -and $_.Profile -eq 'Private'
    }
    Assert-That (@($right).Count -eq 2) 'valgono solo in entrata e sulle reti private'
}

function Test-App {
    $app = Start-Process $exe -PassThru
    $end = (Get-Date).AddSeconds(30)
    do { Start-Sleep -Milliseconds 300; $app.Refresh() } until ($app.MainWindowTitle -or $app.HasExited -or (Get-Date) -gt $end)
    Assert-That ($app.MainWindowTitle -like 'DefPresenter*') "l'app si apre"
    Start-Sleep 2
    $app.CloseMainWindow() | Out-Null
    Assert-That ($app.WaitForExit(10000)) "l'app si chiude"
    Assert-That (Test-Path $library) 'la libreria nasce nella cartella dell''utente'
}

Invoke-Setup $Installer
bash tool/check_contents.sh ($folder -replace '\\', '/')
if ($LASTEXITCODE) { throw 'Contenuto non previsto' }
Assert-Rules
Test-App

# Una regola di blocco, come la lascia Windows a chi preme "Annulla".
New-NetFirewallRule -DisplayName 'DefPresenter' -Direction Inbound -Action Block -Program $exe | Out-Null
Invoke-Setup $Installer
Assert-Rules
Test-App

# Come fa l'app quando si aggiorna: alla fine si riapre da sola. Non si aspettano
# i processi figli, altrimenti si aspetterebbe anche l'app.
$setup = Start-Process $Installer '/VERYSILENT /SUPPRESSMSGBOXES /NORESTART /AGGIORNA=si' -PassThru
Assert-That ($setup.WaitForExit(120000)) "l'aggiornamento finisce"
$end = (Get-Date).AddSeconds(30)
do { Start-Sleep -Milliseconds 300; $app = Get-Process defpresenter -ErrorAction SilentlyContinue } until (@($app).MainWindowTitle -like 'DefPresenter*' -or (Get-Date) -gt $end)
Assert-That (@($app).Count -eq 1 -and $app.MainWindowTitle -like 'DefPresenter*') "dopo l'aggiornamento l'app si riapre"
Start-Sleep 2
$app.CloseMainWindow() | Out-Null
Assert-That ($app.WaitForExit(10000)) "l'app si chiude"

Invoke-Setup "$folder\unins000.exe"
Assert-That (-not (Test-Path $exe)) 'il programma è stato tolto'
Assert-That ((Get-Rule).Count -eq 0) 'le regole del firewall sono state tolte'
Assert-That (Test-Path $library) 'canti e Bibbie restano'
