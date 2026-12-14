; Build on the Intel laptop using Inno Setup 6.3+ or 7.
; This packages the already exported game, without altering game files.
#ifndef PackageDir
  #define PackageDir "C:\NAMMA_FINAL_INTEL\Package"
#endif
#ifndef InstallerOutput
  #define InstallerOutput "C:\NAMMA_FINAL_INTEL\Installer"
#endif

[Setup]
AppId=NAMMA-NAGAR-BAD-COMPANY-Chapter1
AppName=NAMMA NAGAR - The City Needs You
AppVersion=2.0
AppPublisher=Team BAD COMPANY
DefaultDirName={localappdata}\NAMMA NAGAR
DefaultGroupName=NAMMA NAGAR
DisableProgramGroupPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64os
ArchitecturesInstallIn64BitMode=x64os
MinVersion=10.0
OutputDir={#InstallerOutput}
OutputBaseFilename=NAMMA_NAGAR_Setup_V2
Compression=lzma2/fast
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\GAME\NAMMA_NAGAR.exe
SetupLogging=yes

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"

[Tasks]
Name: "desktopicon"; Description: "Create a desktop shortcut"; Flags: unchecked

[Files]
Source: "{#PackageDir}\GAME\*"; DestDir: "{app}\GAME"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "*.log,__pycache__"
Source: "{#PackageDir}\AI\*"; DestDir: "{app}\AI"; Flags: ignoreversion recursesubdirs createallsubdirs; Excludes: "*.log,__pycache__"
Source: "{#PackageDir}\runtime\*"; DestDir: "{app}\runtime"; Flags: ignoreversion recursesubdirs createallsubdirs
Source: "{#PackageDir}\PLAY-*.cmd"; DestDir: "{app}"; Flags: ignoreversion
Source: "{#PackageDir}\Intel_AI_Benchmark.json"; DestDir: "{app}"; Flags: ignoreversion

[Icons]
Name: "{group}\Play NAMMA NAGAR"; Filename: "{app}\GAME\NAMMA_NAGAR.exe"; WorkingDir: "{app}\GAME"
Name: "{group}\Reset to automatic graphics"; Filename: "{app}\GAME\NAMMA_NAGAR.exe"; Parameters: "-- --auto-graphics"; WorkingDir: "{app}\GAME"
Name: "{group}\Play - High graphics"; Filename: "{app}\GAME\NAMMA_NAGAR.exe"; Parameters: "-- --street-high"; WorkingDir: "{app}\GAME"
Name: "{group}\Play - Performance mode"; Filename: "{app}\GAME\NAMMA_NAGAR.exe"; Parameters: "-- --safe-graphics"; WorkingDir: "{app}\GAME"
Name: "{group}\Microsoft Visual C++ runtime help"; Filename: "https://learn.microsoft.com/en-us/cpp/windows/latest-supported-vc-redist/"
Name: "{group}\Uninstall NAMMA NAGAR"; Filename: "{uninstallexe}"
Name: "{userdesktop}\NAMMA NAGAR"; Filename: "{app}\GAME\NAMMA_NAGAR.exe"; WorkingDir: "{app}\GAME"; Tasks: desktopicon

[Run]
Filename: "{app}\GAME\NAMMA_NAGAR.exe"; WorkingDir: "{app}\GAME"; Description: "Launch NAMMA NAGAR"; Flags: nowait postinstall skipifsilent unchecked
