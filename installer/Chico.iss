; Chico kurulum paketi. Derlemek için: build.ps1 çalıştırıldıktan sonra
;   ISCC.exe installer\Chico.iss
; Çıktı: installer\output\ChicoSetup-<sürüm>.exe
;
; Yönetici hakkı istemez; yalnızca kuran kullanıcı için kurulur.

#define AppName "Chico"
#define AppVersion "1.4.0"
; Where the built program is; ISCC /DExeDir=... picks another folder, for
; packaging while the one in bin is running.
#ifndef ExeDir
  #define ExeDir "..\bin"
#endif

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
SetupIconFile=..\res\Chico.ico
; Kurulum ve kaldırma, çalışan Chico'nun kapatılmasını ister.
AppMutex=Local\Chico.SingleInstance

; Kurulum dili Windows'un diline göre seçilir, sorulmaz.
ShowLanguageDialog=no

[Languages]
Name: "english"; MessagesFile: "compiler:Default.isl"
Name: "turkish"; MessagesFile: "compiler:Languages\Turkish.isl"

[CustomMessages]
english.StartApp=Start {#AppName}
turkish.StartApp={#AppName} uygulamasını başlat

[Files]
Source: "{#ExeDir}\Chico.exe"; DestDir: "{app}"; Flags: ignoreversion
; Pakete birkaç karakter girer; kalanı uygulamadaki "Daha fazla karakter"
; penceresinden, depodaki katalogdan indirilir. Kaynak çizimler (sheet1.png)
; ve eski yedekler (sheet.96.png) pakete girmez.
Source: "..\assets\characters\capybara\*"; DestDir: "{app}\assets\characters\capybara"; Excludes: "sheet1.png,sheet.96.png,thumb.png"; Flags: ignoreversion
Source: "..\assets\characters\cat\*"; DestDir: "{app}\assets\characters\cat"; Excludes: "sheet1.png,sheet.96.png,thumb.png"; Flags: ignoreversion
Source: "..\assets\characters\coffee_cup\*"; DestDir: "{app}\assets\characters\coffee_cup"; Excludes: "sheet1.png,sheet.96.png,thumb.png"; Flags: ignoreversion
Source: "..\assets\characters\developer\*"; DestDir: "{app}\assets\characters\developer"; Excludes: "sheet1.png,sheet.96.png,thumb.png"; Flags: ignoreversion
Source: "..\assets\characters\dog\*"; DestDir: "{app}\assets\characters\dog"; Excludes: "sheet1.png,sheet.96.png,thumb.png"; Flags: ignoreversion
Source: "..\assets\characters\dragon\*"; DestDir: "{app}\assets\characters\dragon"; Excludes: "sheet1.png,sheet.96.png,thumb.png"; Flags: ignoreversion
Source: "..\assets\characters\ninja\*"; DestDir: "{app}\assets\characters\ninja"; Excludes: "sheet1.png,sheet.96.png,thumb.png"; Flags: ignoreversion
Source: "..\assets\characters\robot\*"; DestDir: "{app}\assets\characters\robot"; Excludes: "sheet1.png,sheet.96.png,thumb.png"; Flags: ignoreversion

[Icons]
Name: "{autoprograms}\{#AppName}"; Filename: "{app}\Chico.exe"

[Run]
Filename: "{app}\Chico.exe"; Description: "{cm:StartApp}"; Flags: nowait postinstall skipifsilent
; Uygulamanın kendi güncellemesi sessiz kurar; bitince Chico yeniden başlar.
Filename: "{app}\Chico.exe"; Flags: nowait; Check: WizardSilent

[Registry]
; Uygulamanın "Windows açılınca başlat" ayarıyla yazdığı kayıt kaldırmada silinir.
Root: HKCU; Subkey: "Software\Microsoft\Windows\CurrentVersion\Run"; ValueName: "Chico"; Flags: dontcreatekey uninsdeletevalue
