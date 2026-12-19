; Inno Setup script. CI builds it after `flutter build windows --release`.
#define AppName "Cafe POS"
#define AppVersion "1.0.0"

[Setup]
AppId={{6F1C2A7E-4B3D-4E59-9A10-2C7D5E8F9B41}
AppName={#AppName}
AppVersion={#AppVersion}
AppPublisher=Cafe POS
DefaultDirName={autopf}\CafePOS
DefaultGroupName={#AppName}
OutputDir=..\dist
OutputBaseFilename=CafePOS-Setup
Compression=lzma2
SolidCompression=yes
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
WizardStyle=modern
UninstallDisplayIcon={app}\cafe_pos.exe

[Files]
Source: "..\build\windows\x64\runner\Release\*"; DestDir: "{app}"; Flags: recursesubdirs ignoreversion

[Icons]
Name: "{group}\{#AppName}"; Filename: "{app}\cafe_pos.exe"
Name: "{autodesktop}\{#AppName}"; Filename: "{app}\cafe_pos.exe"

[Run]
; Let tablets on the shop Wi-Fi reach the main PC (port 8686).
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Cafe POS"""; Flags: runhidden
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall add rule name=""Cafe POS"" dir=in action=allow protocol=TCP localport=8686 profile=any"; Flags: runhidden
Filename: "{app}\cafe_pos.exe"; Description: "Open {#AppName}"; Flags: nowait postinstall skipifsilent

[UninstallRun]
Filename: "{sys}\netsh.exe"; Parameters: "advfirewall firewall delete rule name=""Cafe POS"""; Flags: runhidden; RunOnceId: "RemoveFirewallRule"
