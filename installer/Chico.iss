; Chico kurulum paketi. Derlemek için: build.ps1 çalıştırıldıktan sonra
;   ISCC.exe installer\Chico.iss
; Çıktı: installer\output\ChicoSetup-<sürüm>.exe
;
; Yönetici hakkı istemez; yalnızca kuran kullanıcı için kurulur.

#define AppName "Chico"
#define AppVersion "1.1.0"

[Setup]
AppId={{6C2B8E5A-3F0D-4E57-9A41-7C1D5B8E2F90}
AppName={#AppName}
AppVersion={#AppVersion}
DefaultDirName={localappdata}\Programs\{#AppName}
DefaultGroupName={#AppName}
DisableProgramGroupPage=yes
DisableDirPage=yes
PrivilegesRequired=lowest
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
OutputDir=output
OutputBaseFilename=ChicoSetup-{#AppVersion}
Compression=lzma2
SolidCompression=yes
WizardStyle=modern
UninstallDisplayIcon={app}\Chico.exe
; Kurulum ve kaldırma, çalışan Chico'nun kapatılmasını ister.
AppMutex=Local\Chico.SingleInstance

[Languages]
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"

[Files]
Source: "..\bin\Chico.exe"; DestDir: "{app}"; Flags: ignoreversion
; Kaynak çizimler (sheet1.png) ve eski yedekler (sheet.96.png) pakete girmez.
Source: "..\assets\characters\*"; DestDir: "{app}\assets\characters"; Excludes: "sheet1.png,sheet.96.png,thumb.png,index.json"; Flags: ignoreversion recursesubdirs createallsubdirs

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\Chico.exe"

[Run]
Filename: "{app}\Chico.exe"; Description: "{#AppName} uygulamasını başlat"; Flags: nowait postinstall skipifsilent
; Uygulamanın kendi güncellemesi sessiz kurar; bitince Chico yeniden başlar.
Filename: "{app}\Chico.exe"; Flags: nowait; Check: WizardSilent

[Registry]
; Uygulamanın "Windows açılınca başlat" ayarıyla yazdığı kayıt kaldırmada silinir.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueName: "Chico"; Flags: dontcreatekey uninsdeletevalue
