; Inno Setup 6 Script for PaperMind Windows Desktop Installer
; First run: .\build-portable.ps1 (or .\build-portable.ps1 -CoreOnly)
; Then open this file in Inno Setup Compiler and click Build (F9).

#ifndef Edition
  #define Edition "Full"
#endif

#define MyAppName "PaperMind"
#define MyAppVersion "0.2.0"
#define MyAppPublisher "PaperMind-Open"
#define MyAppURL "https://github.com/wz123719/PaperMind-Open"
#define MyAppExeName "PaperMind.exe"
#define StageDir "..\dist\PaperMind-" + Edition

[Setup]
AppId={{B9F2E4D1-7C64-4A12-9F8B-42E15F9C8A20}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppPublisher={#MyAppPublisher}
AppPublisherURL={#MyAppURL}
DefaultDirName={localappdata}\Programs\{#MyAppName}
DefaultGroupName={#MyAppName}
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
OutputDir=..\dist
OutputBaseFilename=PaperMind-Setup-{#Edition}
SetupIconFile=PaperMind.ico
Compression=lzma2/fast
SolidCompression=yes
WizardStyle=modern
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; GroupDescription: "Additional icons:"

[Files]
Source: "{#StageDir}\*"; DestDir: "{app}"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{group}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\{#MyAppExeName}"
Name: "{autodesktop}\{#MyAppName}"; Filename: "{app}\{#MyAppExeName}"; IconFilename: "{app}\{#MyAppExeName}"; Tasks: desktopicon

[Run]
Filename: "{app}\{#MyAppExeName}"; Description: "Launch {#MyAppName}"; Flags: nowait postinstall skipifsilent
