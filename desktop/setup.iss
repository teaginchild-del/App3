; Makes Foliage-Setup.exe: a standard installer for the current user, with no administrator rights needed.
; For IT: Foliage-Setup.exe /VERYSILENT installs without any windows.
#define Version GetVersionNumbersString("..\dist\Foliage.exe")
[Setup]
AppId={{6E0F5B0C-6B0D-4C53-9E4B-2D7B8A6F41C9}
AppName=Foliage
AppVersion={#Version}
AppPublisher=Foliage
AppPublisherURL=https://github.com/teaginchild-del/App3
VersionInfoVersion={#Version}
VersionInfoDescription=Foliage Setup
DefaultDirName={localappdata}\Programs\Foliage
DisableDirPage=yes
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
MinVersion=10.0
SetupIconFile=winres\icon.ico
UninstallDisplayIcon={app}\Foliage.exe
WizardStyle=modern
OutputDir=..\dist
OutputBaseFilename=Foliage-Setup
[Files]
Source: "..\dist\Foliage.exe"; DestDir: "{app}"; Flags: ignoreversion
[Icons]
Name: "{userdesktop}\Foliage"; Filename: "{app}\Foliage.exe"
Name: "{userprograms}\Foliage"; Filename: "{app}\Foliage.exe"
[InstallDelete]
; Left by version 1, which installed itself.
Type: files; Name: "{app}\Foliage.exe.old"
Type: files; Name: "{app}\Foliage.exe.new"
Type: files; Name: "{localappdata}\Foliage\Foliage.html"
Type: files; Name: "{localappdata}\Foliage\icon-added"
Type: files; Name: "{localappdata}\Foliage\setup-problem.txt"
[Run]
Filename: "{app}\Foliage.exe"; Description: "Open Foliage"; Flags: nowait postinstall skipifsilent
[UninstallDelete]
; The window's own settings and cache. Combined PDFs are in Downloads and are not touched.
Type: filesandordirs; Name: "{localappdata}\Foliage"
Type: dirifempty; Name: "{app}"
