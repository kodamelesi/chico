unit Chico.Characters.Store;

// Characters that can be downloaded: a catalog file (index.json) lists them,
// each with a small picture and the two files that make a character.
//
//   {"characters": [{"id": "owl", "name": "Baykuş", "category": "Hayvanlar", "thumbnail": "owl/thumb.png",
//     "files": [{"name": "sheet.png", "path": "owl/sheet.png", "sha256": "..."},
//               {"name": "pet.ini",   "path": "owl/pet.ini",   "sha256": "..."}]}]}
//
// Paths are relative to the catalog file and may not leave its folder.
// A third file, lines.json (the character's ready-made lines), may follow.
// The catalog is an https address or, for trying things out, a file on disk.
// Everything here blocks; call it from a background task.

interface

uses
  System.SysUtils, System.Classes;

const
  /// Where the catalog lives once the project has a public repository, for
  /// example https://raw.githubusercontent.com/<owner>/<repo>/main/assets/characters/index.json.
  /// The [store] index= entry of settings.ini is used in its place when set.
  DefaultStoreIndex = 'https://raw.githubusercontent.com/kodamelesi/chico/HEAD/assets/characters/index.json';

type
  EStore = class(Exception);

  TStoreFile = record
    Name: string;
    Location: string;
    Sha256: string;
  end;

  TStoreEntry = record
    Id: string;
    Name: string;
    Category: string;
    Tags: string;
    Description: string;
    ThumbnailLocation: string;
    Thumbnail: TBytes; // a PNG; empty when it could not be fetched
    Files: TArray<TStoreFile>;
  end;

/// The characters the catalog at ASource offers, without their pictures.
function LoadStoreIndex(const ASource: string): TArray<TStoreEntry>;
/// The entry's small picture; empty when there is none or it fails.
function LoadStoreThumbnail(const AEntry: TStoreEntry): TBytes;
/// Downloads the entry's files, checks them and puts the character in
/// ATargetRoot\<id>. Nothing is left behind when it fails.
procedure InstallStoreEntry(const AEntry: TStoreEntry; const ATargetRoot: string);

implementation

uses
  System.IOUtils, System.JSON, System.Hash, System.Generics.Collections, System.Net.HttpClient,
  Chico.Characters.Pack;

const
  MaxIndexBytes = 1024 * 1024;
  MaxThumbnailBytes = 512 * 1024;
  MaxSheetBytes = 8 * 1024 * 1024;
  MaxIniBytes = 64 * 1024;
  MaxLinesBytes = 256 * 1024;
  MaxIdLength = 40;

function IsWebAddress(const ALocation: string): Boolean;
begin
  Result := ALocation.StartsWith('https://', True);
end;

function Fetch(const ALocation: string; AMaxBytes: Integer): TBytes;
var
  Client: THTTPClient;
  Body: TMemoryStream;
  Response: IHTTPResponse;
begin
  if not IsWebAddress(ALocation) then
  begin
    if ALocation.Contains('://') then
      raise EStore.Create('only https addresses are used');
    if TFile.GetSize(ALocation) > AMaxBytes then
      raise EStore.Create('file is too large');
    Exit(TFile.ReadAllBytes(ALocation));
  end;

  Client := THTTPClient.Create;
  Body := TMemoryStream.Create;
  try
    Client.ConnectionTimeout := 10000;
    Client.ResponseTimeout := 60000;
    Response := Client.Get(ALocation, Body);
    if Response.StatusCode <> 200 then
      raise EStore.CreateFmt('server answered %d', [Response.StatusCode]);
    if Body.Size > AMaxBytes then
      raise EStore.Create('file is too large');
    SetLength(Result, Body.Size);
    if Body.Size > 0 then
      Move(Body.Memory^, Result[0], Body.Size);
  finally
    Body.Free;
    Client.Free;
  end;
end;

/// APath made into a full location next to the catalog, or '' when it
/// would point anywhere else.
function Resolve(const AIndexLocation, APath: string): string;
var
  Base: string;
  Cut: Integer;
begin
  Result := '';
  if (APath = '') or APath.Contains('..') or APath.Contains(':') or APath.Contains('\') or
    APath.StartsWith('/') then
    Exit;
  Cut := AIndexLocation.LastIndexOfAny(['/', '\']);
  if Cut < 0 then
    Exit;
  Base := AIndexLocation.Substring(0, Cut + 1);
  if IsWebAddress(AIndexLocation) then
    Result := Base + APath
  else
    Result := Base + APath.Replace('/', '\');
end;

function IsValidId(const AId: string): Boolean;
var
  C: Char;
begin
  Result := (AId <> '') and (Length(AId) <= MaxIdLength);
  for C in AId do
    if not CharInSet(C, ['a'..'z', '0'..'9', '-', '_']) then
      Exit(False);
end;

function LoadStoreIndex(const ASource: string): TArray<TStoreEntry>;
var
  Json, Item, FileItem: TJSONValue;
  Characters, Files: TJSONArray;
  Entry: TStoreEntry;
  Part: TStoreFile;
  HasSheet, HasIni, HasLines, HasLocalLines, Usable: Boolean;
  Local: string;
begin
  Result := nil;
  Json := TJSONObject.ParseJSONValue(TEncoding.UTF8.GetString(Fetch(ASource, MaxIndexBytes)));
  try
    if not (Json is TJSONObject) or
      not TJSONObject(Json).TryGetValue<TJSONArray>('characters', Characters) then
      raise EStore.Create('the catalog is not in the expected form');

    // An entry that asks for anything unusual is left out, not repaired.
    for Item in Characters do
    begin
      Entry := Default(TStoreEntry);
      Entry.Id := Item.GetValue<string>('id', '');
      Entry.Name := Trim(Item.GetValue<string>('name', Entry.Id));
      Entry.Category := Trim(Item.GetValue<string>('category', ''));
      Entry.Tags := Item.GetValue<string>('tags', '');
      Entry.Description := Item.GetValue<string>('description', '');
      // Shown in the application's language where the catalog has it.
      if PackLanguage = 'en' then
      begin
        Local := Trim(Item.GetValue<string>('name_en', ''));
        if Local <> '' then
          Entry.Name := Local;
        Local := Trim(Item.GetValue<string>('category_en', ''));
        if Local <> '' then
          Entry.Category := Local;
        Entry.Tags := Entry.Tags + ' ' + Item.GetValue<string>('tags_en', '');
      end;
      Entry.ThumbnailLocation := Resolve(ASource, Item.GetValue<string>('thumbnail', ''));
      if not IsValidId(Entry.Id) or not Item.TryGetValue<TJSONArray>('files', Files) then
        Continue;

      HasSheet := False;
      HasIni := False;
      HasLines := False;
      HasLocalLines := False;
      Usable := True;
      for FileItem in Files do
      begin
        Part.Name := FileItem.GetValue<string>('name', '');
        Part.Location := Resolve(ASource, FileItem.GetValue<string>('path', ''));
        Part.Sha256 := Trim(FileItem.GetValue<string>('sha256', ''));
        if (Part.Location = '') or (Length(Part.Sha256) <> 64) then
          Usable := False
        else if Part.Name = 'sheet.png' then
          HasSheet := True
        else if Part.Name = 'pet.ini' then
          HasIni := True
        else if (Part.Name = 'lines.json') and not HasLines then
          HasLines := True
        else if (Part.Name = 'lines.en.json') and not HasLocalLines then
          HasLocalLines := True
        else
          Usable := False;
        Entry.Files := Entry.Files + [Part];
      end;
      if Usable and HasSheet and HasIni and (Length(Entry.Files) = 2 + Ord(HasLines) + Ord(HasLocalLines)) then
        Result := Result + [Entry];
    end;
  finally
    Json.Free;
  end;
end;

function LoadStoreThumbnail(const AEntry: TStoreEntry): TBytes;
begin
  Result := nil;
  if AEntry.ThumbnailLocation <> '' then
    try
      Result := Fetch(AEntry.ThumbnailLocation, MaxThumbnailBytes);
    except
      // shown without a picture
    end;
end;

function Sha256Of(const ABytes: TBytes): string;
var
  Hash: THashSHA2;
begin
  Hash := THashSHA2.Create(THashSHA2.TSHA2Version.SHA256);
  if Length(ABytes) > 0 then
    Hash.Update(ABytes[0], Length(ABytes));
  Result := Hash.HashAsString;
end;

procedure InstallStoreEntry(const AEntry: TStoreEntry; const ATargetRoot: string);
var
  Part: TStoreFile;
  Contents: TDictionary<string, TBytes>;
  Bytes: TBytes;
  Staging, Target: string;
  Pair: TPair<string, TBytes>;
begin
  Target := TPath.Combine(ATargetRoot, AEntry.Id);
  if TDirectory.Exists(Target) then
    raise EStore.Create('this character is already there');

  Contents := TDictionary<string, TBytes>.Create;
  try
    // Everything is fetched and checked before a single file is written.
    for Part in AEntry.Files do
    begin
      if Part.Name = 'sheet.png' then
        Bytes := Fetch(Part.Location, MaxSheetBytes)
      else if Part.Name.StartsWith('lines.') then
        Bytes := Fetch(Part.Location, MaxLinesBytes)
      else
        Bytes := Fetch(Part.Location, MaxIniBytes);
      if not SameText(Sha256Of(Bytes), Part.Sha256) then
        raise EStore.CreateFmt('%s does not match the catalog', [Part.Name]);
      Contents.AddOrSetValue(Part.Name, Bytes);
    end;

    // Written beside the characters folder and moved in whole, so the
    // application never sees half a character.
    Staging := TPath.Combine(ExtractFileDir(ExcludeTrailingPathDelimiter(ATargetRoot)),
      'downloads\' + AEntry.Id);
    if TDirectory.Exists(Staging) then
      TDirectory.Delete(Staging, True);
    ForceDirectories(Staging);
    try
      for Pair in Contents do
        TFile.WriteAllBytes(TPath.Combine(Staging, Pair.Key), Pair.Value);
      ForceDirectories(ATargetRoot);
      TDirectory.Move(Staging, Target);
    except
      if TDirectory.Exists(Staging) then
        TDirectory.Delete(Staging, True);
      raise;
    end;
  finally
    Contents.Free;
  end;
end;

end.
