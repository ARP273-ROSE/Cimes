; Installeur des versions d'essai pour Windows : le jeu seul (moteur 3D, liaisons, stations), sans le lanceur.
; Construit par outils/essai/installeur_essai.sh (Inno Setup dans un conteneur). N'exige pas de droits
; d'administrateur. Identifiant propre aux essais : il ne se confond pas avec l'installeur du lanceur.
#ifndef VersionEssai
  #define VersionEssai "0.0.0"
#endif
[Setup]
AppId={{7B0E3C52-6C1E-4E0B-9B55-2F1E6C1D7A41}
AppName=Cimes (essai)
AppVersion={#VersionEssai}
AppPublisher=Cimes
DefaultDirName={localappdata}\Programs\Cimes-essai
DefaultGroupName=Cimes (essai)
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=sortie
OutputBaseFilename=Cimes-Setup-{#VersionEssai}
SetupIconFile=logo.ico
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
UninstallDisplayName=Cimes (essai)

[Languages]
Name: "fr"; MessagesFile: "compiler:Languages\French.isl"
Name: "en"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "bureau"; Description: "{cm:CreateDesktopIcon}"

[Files]
Source: "jeu\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs

[Icons]
Name: "{group}\Cimes — Tignes – Val d'Isère"; Filename: "{app}\cimes_3d.exe"; Parameters: "-- ""--station={app}\stations\tignes-val-disere.cimes"" --depart=domaine --heure-jeu=2026-02-15T11:00"; WorkingDir: "{app}"
Name: "{group}\Cimes — deuxième station"; Filename: "{app}\cimes_3d.exe"; Parameters: "-- ""--station={app}\stations\praz-de-lys-sommand.cimes"" --depart=domaine --heure-jeu=2026-02-15T11:00"; WorkingDir: "{app}"
Name: "{group}\Cimes — Les 3 Vallées"; Filename: "{app}\cimes_3d.exe"; Parameters: "-- ""--station={app}\stations\les-3-vallees.cimes"" --depart=domaine --heure-jeu=2026-02-15T11:00"; WorkingDir: "{app}"
Name: "{group}\Cimes — Vallée de Chamonix (relevé léger)"; Filename: "{app}\cimes_3d.exe"; Parameters: "-- ""--station={app}\stations\vallee-de-chamonix.cimes"" --depart=domaine --heure-jeu=2026-02-15T11:00"; WorkingDir: "{app}"
Name: "{group}\Cimes — Les Portes du Soleil (relevé léger)"; Filename: "{app}\cimes_3d.exe"; Parameters: "-- ""--station={app}\stations\portes-du-soleil.cimes"" --depart=domaine --heure-jeu=2026-02-15T11:00"; WorkingDir: "{app}"
Name: "{group}\Cimes — Zermatt – Cervinia (relevé léger)"; Filename: "{app}\cimes_3d.exe"; Parameters: "-- ""--station={app}\stations\zermatt-cervinia.cimes"" --depart=domaine --heure-jeu=2026-02-15T11:00"; WorkingDir: "{app}"
Name: "{group}\Cimes — démonstration"; Filename: "{app}\cimes_3d.exe"; Parameters: "-- ""--station={app}\stations\demo.cimes"" --depart=domaine"; WorkingDir: "{app}"
Name: "{group}\Dossier du jeu (pack haute définition)"; Filename: "{app}"
Name: "{autodesktop}\Cimes"; Filename: "{app}\cimes_3d.exe"; Parameters: "-- ""--station={app}\stations\tignes-val-disere.cimes"" --depart=domaine --heure-jeu=2026-02-15T11:00"; WorkingDir: "{app}"; Tasks: bureau

[Run]
Filename: "{app}\cimes_3d.exe"; Parameters: "-- ""--station={app}\stations\tignes-val-disere.cimes"" --depart=domaine --heure-jeu=2026-02-15T11:00"; WorkingDir: "{app}"; Description: "{cm:LaunchProgram,Cimes}"; Flags: nowait postinstall skipifsilent
