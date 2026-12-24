unit Chico.App.Paths;

interface

/// Folder that holds the character packs. Searched next to the executable
/// and up to three levels above it, so it is found both from an installed
/// layout and from the IDE's Win64\Debug output folder.
function CharactersDir: string;

/// Folder for characters the user downloaded. Kept apart from the ones
/// that came with the application, so an update or uninstall leaves them.
function UserCharactersDir: string;

/// Every folder characters are read from; the application's own first.
function CharacterRoots: TArray<string>;

/// Per-user settings file under %APPDATA%.
function SettingsFile: string;

implementation

uses
  System.SysUtils, System.IOUtils;

function CharactersDir: string;
var
  Dir, Candidate: string;
  Level: Integer;
begin
  Dir := ExtractFileDir(ParamStr(0));
  for Level := 0 to 3 do
  begin
    Candidate := TPath.Combine(Dir, 'assets\characters');
    if TDirectory.Exists(Candidate) then
      Exit(Candidate);
    Dir := ExtractFileDir(Dir);
  end;
  raise EDirectoryNotFoundException.Create('"assets\characters" folder not found near ' + ParamStr(0));
end;

function UserCharactersDir: string;
begin
  Result := TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Chico\characters');
end;

function CharacterRoots: TArray<string>;
begin
  Result := [CharactersDir, UserCharactersDir];
end;

function SettingsFile: string;
begin
  Result := TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Chico\settings.ini');
end;

end.
