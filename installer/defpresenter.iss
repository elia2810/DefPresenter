; L'installer di DefPresenter, un solo .exe. Si compila con Inno Setup 6.7 dopo
; `flutter build windows --release`: vedi docs/rilascio.md.

#define App "DefPresenter"
#define Exe "defpresenter.exe"
#define Source "..\apps\desktop\build\windows\x64\runner\Release"
; "0.2.0+2" diventa "0.2.0": la versione si scrive solo in pubspec.yaml.
#define Full GetStringFileInfo(AddBackslash(SourcePath) + Source + "\" + Exe, "ProductVersion")
#define Version Pos("+", Full) > 0 ? Copy(Full, 1, Pos("+", Full) - 1) : Full
; Windows vuole solo numeri: "0.4.0-beta.1" diventa "0.4.0".
#define Numbers Pos("-", Version) > 0 ? Copy(Version, 1, Pos("-", Version) - 1) : Version

[Setup]
; Non cambia mai: è così che una versione nuova sostituisce la vecchia.
AppId={{A7087F47-B975-4296-BBE3-BFEA50F0473B}
AppName={#App}
AppVersion={#Version}
AppVerName={#App} {#Version}
AppPublisher={#App}
AppPublisherURL=https://github.com/elia2810/DefPresenter
VersionInfoVersion={#Numbers}
VersionInfoTextVersion={#Version}
VersionInfoProductTextVersion={#Version}
DefaultDirName={autopf}\{#App}
DisableProgramGroupPage=yes
; La regola del firewall la può creare solo un amministratore.
PrivilegesRequired=admin
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0.17763
OutputDir=..\build\installer
OutputBaseFilename={#App}-{#Version}
SetupIconFile=..\apps\desktop\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\{#Exe}
UninstallDisplayName={#App}
Compression=lzma2/max
SolidCompression=yes
WizardStyle=modern
CloseApplications=yes
RestartApplications=no

[Languages]
Name: "it"; MessagesFile: "compiler:Languages\Italian.isl"

[Tasks]
Name: "desktopicon"; Description: "{cm:CreateDesktopIcon}"

[InstallDelete]
; Un file tolto in una versione nuova non deve restare.
Type: filesandordirs; Name: "{app}\data"

[Files]
Source: "{#Source}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{autoprograms}\{#App}"; Filename: "{app}\{#Exe}"
Name: "{autodesktop}\{#App}"; Filename: "{app}\{#Exe}"; Tasks: desktopicon

[Run]
; Si tolgono prima le regole di questo programma: una di blocco, lasciata da un
; "Annulla" alla domanda di Windows, vincerebbe sulla nostra.
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=all program=""{app}\{#Exe}"""; Flags: runhidden; StatusMsg: "Regola del firewall..."
; Solo reti private: in un bar o in albergo il PC resta chiuso. TCP per i
; telefoni, UDP per farsi trovare.
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""{#App}"" dir=in action=allow profile=private protocol=TCP program=""{app}\{#Exe}"""; Flags: runhidden; StatusMsg: "Regola del firewall..."
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""{#App}"" dir=in action=allow profile=private protocol=UDP localport=5353 program=""{app}\{#Exe}"""; Flags: runhidden; StatusMsg: "Regola del firewall..."
; Un aggiornamento chiesto dall'app: alla fine si riapre, senza i permessi di
; amministratore dell'installer.
Filename: "{app}\{#Exe}"; Flags: nowait runasoriginaluser; Check: IsUpdate
Filename: "{app}\{#Exe}"; Description: "{cm:LaunchProgram,{#App}}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
; Canti e Bibbie restano: stanno nella cartella dell'utente, non qui.
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=all program=""{app}\{#Exe}"""; Flags: runhidden; RunOnceId: "Firewall"

[Code]
{ L'app avvia l'installer con /AGGIORNA=si: vedi lib/src/platform/installer.dart. }
function IsUpdate: Boolean;
begin
  Result := ExpandConstant('{param:AGGIORNA|no}') = 'si';
end;
