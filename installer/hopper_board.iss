; Hopper Board Windows installer (Inno Setup 6).
; Built by .github/workflows/build.yml:  ISCC /DAppVersion=1.0.0 installer\hopper_board.iss

#ifndef AppVersion
  #define AppVersion "1.0.0"
#endif

[Setup]
AppId={{8E4B3C2A-6F1D-4B7E-9A55-2C1D0B7A4E91}
AppName=Hopper Board
AppVersion={#AppVersion}
AppVerName=Hopper Board {#AppVersion}
AppPublisher=Jaydan-JayTech
AppPublisherURL=https://github.com/Jaydan-JayTech/Hopper-Board
DefaultDirName={localappdata}\Programs\Hopper Board
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=Hopper-Board-Windows-Setup
SetupIconFile=..\windows\runner\resources\app_icon.ico
UninstallDisplayIcon={app}\hopper_board.exe
UninstallDisplayName=Hopper Board
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
CloseApplications=force
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\Hopper Board"; Filename: "{app}\hopper_board.exe"

[Run]
; Also runs after a silent update, so Board comes straight back.
Filename: "{app}\hopper_board.exe"; Description: "Open Hopper Board"; Flags: nowait postinstall

[UninstallRun]
Filename: "reg.exe"; Parameters: "delete HKCU\Software\Microsoft\Windows\CurrentVersion\Run /v ""Hopper Board"" /f"; Flags: runhidden; RunOnceId: "RemoveStartAtLogin"
