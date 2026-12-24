unit Chico.Characters.Pack;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  TAnimKind = (akIdle, akWalk, akSit, akSleep, akDrag, akFall);
  TReminderKind = (rkClock, rkBreak, rkWater);

  TAnimDef = record
    Row: Integer;
    Frames: Integer;
    Fps: Double;
    Defined: Boolean;
  end;

  ECharacterPack = class(Exception);

  /// One character: a folder with a sprite sheet and a pet.ini describing
  /// it. See assets\characters\README.md for the file format.
  TCharacterPack = class
  private
    FId: string;
    FName: string;
    FSheetFile: string;
    FFrameWidth: Integer;
    FFrameHeight: Integer;
    FScale: Double;
    FPixelArt: Boolean;
    FFacesLeft: Boolean;
    FWalkSpeed: Double;
    FFootOffset: Integer;
    FAnimations: array[TAnimKind] of TAnimDef;
    FLines: TArray<string>;
    FReminders: array[TReminderKind] of string;
    FPersonality: string;
    FCategory: string;
    FTags: string;
    FLocalName, FLocalCategory, FLocalTags: string;
    FLocalLines: TArray<string>;
    FLocalReminders: array[TReminderKind] of string;
    function GetName: string;
    function GetCategory: string;
    function GetTags: string;
    function GetLines: TArray<string>;
    function GetReminder(AKind: TReminderKind): string;
  public
    /// Reads AFolder\pet.ini. Raises ECharacterPack when the pack is unusable.
    constructor Create(const AFolder: string);
    function Has(AKind: TAnimKind): Boolean;
    /// The animation for AKind, or idle when the pack does not define it.
    function Animation(AKind: TAnimKind): TAnimDef;
    property Id: string read FId;
    /// Name, Category, Tags, Lines and Reminders are in the language of
    /// PackLanguage where pet.ini has them in it, else as first written.
    property Name: string read GetName;
    /// The group the character is listed under, as written in pet.ini;
    /// empty when it names none.
    property Category: string read GetCategory;
    /// Extra words the character is found by when searching, as written
    /// in pet.ini (tags=).
    property Tags: string read GetTags;
    property SheetFile: string read FSheetFile;
    property FrameWidth: Integer read FFrameWidth;
    property FrameHeight: Integer read FFrameHeight;
    property Scale: Double read FScale;
    property PixelArt: Boolean read FPixelArt;
    property FacesLeft: Boolean read FFacesLeft;
    /// Pixels per second at 100% size.
    property WalkSpeed: Double read FWalkSpeed;
    /// Empty rows below the feet in a frame, in sheet pixels.
    property FootOffset: Integer read FFootOffset;
    property Lines: TArray<string> read GetLines;
    /// A few sentences on who the character is, for lines written by
    /// Claude. Empty when pet.ini gives none.
    property Personality: string read FPersonality;
    /// The pack's own wording of a reminder; empty means use the default.
    property Reminders[AKind: TReminderKind]: string read GetReminder;
  end;

  /// Every usable character found under the root folders. A broken pack is
  /// skipped and reported in Errors instead of stopping the application.
  /// When two roots hold a character of the same id, the earlier root wins.
  TCharacterCatalog = class
  private
    FPacks: TObjectList<TCharacterPack>;
    FErrors: TStringList;
    function GetCount: Integer;
    function GetItem(AIndex: Integer): TCharacterPack;
  public
    constructor Create(const ARoots: TArray<string>);
    destructor Destroy; override;
    function Find(const AId: string): TCharacterPack;
    property Count: Integer read GetCount;
    property Items[AIndex: Integer]: TCharacterPack read GetItem; default;
    property Errors: TStringList read FErrors;
  end;

var
  /// Empty for the language a pet.ini is first written in (Turkish for the
  /// characters that ship), or a code such as 'en': a pack is then read
  /// from its name.en=, category.en= and tags.en= entries and its
  /// [lines.en] and [reminders.en] sections.
  PackLanguage: string;

/// The choices of a category selector: AAll, every category in use in
/// alphabetical order, and AOther when some characters name no category.
/// Only AAll when no character names one.
function CategoryTabs(const ACategories: TArray<string>; const AAll, AOther: string): TArray<string>;
/// Whether a character of ACategory is listed under choice ATab.
function InCategoryTab(const ACategory: string; const ATabs: TArray<string>; ATab: Integer;
  const AOther: string): Boolean;

/// AParts joined into the text a character is searched by: lower case and
/// without Turkish diacritics, so "kopek" finds "Köpek".
function SearchKey(const AParts: array of string): string;
/// Whether every word of AQuery occurs in AKey (made by SearchKey).
function MatchesSearch(const AKey, AQuery: string): Boolean;

implementation

uses
  System.IOUtils, System.IniFiles, System.Generics.Defaults;

function SearchFold(const AText: string): string;
var
  C: Char;
begin
  Result := '';
  for C in AText do
    case C of
      'I', 'i', #$0130, #$0131: Result := Result + 'i';
      #$015E, #$015F: Result := Result + 's';
      #$011E, #$011F: Result := Result + 'g';
      #$00DC, #$00FC: Result := Result + 'u';
      #$00D6, #$00F6: Result := Result + 'o';
      #$00C7, #$00E7: Result := Result + 'c';
      #$00C2, #$00E2: Result := Result + 'a';
    else
      Result := Result + string(C).ToLower;
    end;
end;

function SearchKey(const AParts: array of string): string;
var
  Part: string;
begin
  Result := '';
  for Part in AParts do
    Result := Result + ' ' + SearchFold(Part);
end;

function MatchesSearch(const AKey, AQuery: string): Boolean;
var
  Word: string;
begin
  for Word in SearchFold(AQuery).Split([' ', ','], TStringSplitOptions.ExcludeEmpty) do
    if Pos(Word, AKey) = 0 then
      Exit(False);
  Result := True;
end;

function CategoryTabs(const ACategories: TArray<string>; const AAll, AOther: string): TArray<string>;
var
  Category, Known: string;
  Names: TArray<string>;
  Found, Unnamed: Boolean;
begin
  Unnamed := False;
  for Category in ACategories do
  begin
    if Category = '' then
    begin
      Unnamed := True;
      Continue;
    end;
    Found := False;
    for Known in Names do
      if SameText(Known, Category) then
        Found := True;
    if not Found then
      Names := Names + [Category];
  end;
  Result := [AAll];
  if Length(Names) = 0 then
    Exit;
  TArray.Sort<string>(Names, TComparer<string>.Construct(
    function(const A, B: string): Integer
    begin
      Result := CompareText(A, B);
    end));
  Found := False;
  for Known in Names do
    if SameText(Known, AOther) then
      Found := True;
  Result := Result + Names;
  if Unnamed and not Found then
    Result := Result + [AOther];
end;

function InCategoryTab(const ACategory: string; const ATabs: TArray<string>; ATab: Integer;
  const AOther: string): Boolean;
begin
  if (ATab <= 0) or (ATab > High(ATabs)) then
    Exit(True);
  Result := SameText(ACategory, ATabs[ATab]) or ((ACategory = '') and SameText(ATabs[ATab], AOther));
end;

const
  AnimNames: array[TAnimKind] of string = ('idle', 'walk', 'sit', 'sleep', 'drag', 'fall');
  ReminderNames: array[TReminderKind] of string = ('clock', 'break', 'water');

function ParseFloat(const AText: string; ADefault: Double): Double;
begin
  // pet.ini always uses a dot as the decimal separator, whatever the
  // Windows locale is.
  Result := StrToFloatDef(Trim(AText), ADefault, TFormatSettings.Invariant);
end;

function ParseAnimation(const AText: string): TAnimDef;
var
  Parts: TArray<string>;
begin
  Result := Default(TAnimDef);
  Parts := AText.Split([',']);
  if Length(Parts) < 2 then
    Exit;
  Result.Row := StrToIntDef(Trim(Parts[0]), -1);
  Result.Frames := StrToIntDef(Trim(Parts[1]), 0);
  if Length(Parts) > 2 then
    Result.Fps := ParseFloat(Parts[2], 0);
  Result.Defined := (Result.Row >= 0) and (Result.Frames >= 1);
end;

{ TCharacterPack }

constructor TCharacterPack.Create(const AFolder: string);
var
  Ini: TMemIniFile;
  IniFile: string;
  Kind: TAnimKind;
  Reminder: TReminderKind;
  Values: TStringList;
  I: Integer;
begin
  inherited Create;
  FId := ExtractFileName(ExcludeTrailingPathDelimiter(AFolder));
  IniFile := TPath.Combine(AFolder, 'pet.ini');
  if not FileExists(IniFile) then
    raise ECharacterPack.Create('pet.ini is missing');

  Ini := TMemIniFile.Create(IniFile, TEncoding.UTF8);
  Values := TStringList.Create;
  try
    FName := Ini.ReadString('pet', 'name', FId);
    FCategory := Trim(Ini.ReadString('pet', 'category', ''));
    FTags := Trim(Ini.ReadString('pet', 'tags', ''));
    FSheetFile := TPath.Combine(AFolder, Ini.ReadString('pet', 'sheet', 'sheet.png'));
    FFrameWidth := Ini.ReadInteger('pet', 'frameWidth', 0);
    FFrameHeight := Ini.ReadInteger('pet', 'frameHeight', 0);
    FScale := ParseFloat(Ini.ReadString('pet', 'scale', '1'), 1);
    FPixelArt := Ini.ReadBool('pet', 'pixelArt', False);
    FFacesLeft := SameText(Trim(Ini.ReadString('pet', 'facing', 'right')), 'left');
    FWalkSpeed := ParseFloat(Ini.ReadString('pet', 'walkSpeed', '60'), 60);
    FFootOffset := Ini.ReadInteger('pet', 'footOffset', 0);

    for Kind := Low(TAnimKind) to High(TAnimKind) do
      FAnimations[Kind] := ParseAnimation(Ini.ReadString('animations', AnimNames[Kind], ''));

    Ini.ReadSectionValues('lines', Values);
    for I := 0 to Values.Count - 1 do
      if Trim(Values.ValueFromIndex[I]) <> '' then
        FLines := FLines + [Trim(Values.ValueFromIndex[I])];

    FPersonality := Trim(Ini.ReadString('personality', 'description', ''));

    // The same in a second language, read once so switching costs nothing.
    FLocalName := Trim(Ini.ReadString('pet', 'name.en', ''));
    FLocalCategory := Trim(Ini.ReadString('pet', 'category.en', ''));
    FLocalTags := Trim(Ini.ReadString('pet', 'tags.en', ''));
    Values.Clear;
    Ini.ReadSectionValues('lines.en', Values);
    for I := 0 to Values.Count - 1 do
      if Trim(Values.ValueFromIndex[I]) <> '' then
        FLocalLines := FLocalLines + [Trim(Values.ValueFromIndex[I])];
    for Reminder := Low(TReminderKind) to High(TReminderKind) do
      FLocalReminders[Reminder] := Trim(Ini.ReadString('reminders.en', ReminderNames[Reminder], ''));

    for Reminder := Low(TReminderKind) to High(TReminderKind) do
      FReminders[Reminder] := Trim(Ini.ReadString('reminders', ReminderNames[Reminder], ''));
  finally
    Values.Free;
    Ini.Free;
  end;

  if not FileExists(FSheetFile) then
    raise ECharacterPack.Create('sprite sheet is missing: ' + ExtractFileName(FSheetFile));
  if (FFrameWidth < 1) or (FFrameHeight < 1) then
    raise ECharacterPack.Create('frameWidth and frameHeight must be set');
  if (FScale <= 0) or (FWalkSpeed <= 0) then
    raise ECharacterPack.Create('scale and walkSpeed must be positive');
  if not FAnimations[akIdle].Defined then
    raise ECharacterPack.Create('the "idle" animation is required');
  if not FAnimations[akWalk].Defined then
    raise ECharacterPack.Create('the "walk" animation is required');
end;

function TCharacterPack.Has(AKind: TAnimKind): Boolean;
begin
  Result := FAnimations[AKind].Defined;
end;

function TCharacterPack.Animation(AKind: TAnimKind): TAnimDef;
begin
  if FAnimations[AKind].Defined then
    Result := FAnimations[AKind]
  else
    Result := FAnimations[akIdle];
end;

function TCharacterPack.GetReminder(AKind: TReminderKind): string;
begin
  if (PackLanguage = 'en') and (FLocalReminders[AKind] <> '') then
    Exit(FLocalReminders[AKind]);
  // A pack translated in part keeps the application's own wording for
  // the rest, not a reminder in the other language.
  if (PackLanguage = 'en') and (Length(FLocalLines) > 0) then
    Exit('');
  Result := FReminders[AKind];
end;

function TCharacterPack.GetName: string;
begin
  if (PackLanguage = 'en') and (FLocalName <> '') then
    Result := FLocalName
  else
    Result := FName;
end;

function TCharacterPack.GetCategory: string;
begin
  if (PackLanguage = 'en') and (FLocalCategory <> '') then
    Result := FLocalCategory
  else
    Result := FCategory;
end;

function TCharacterPack.GetTags: string;
begin
  if (PackLanguage = 'en') and (FLocalTags <> '') then
    Result := FLocalTags
  else
    Result := FTags;
end;

function TCharacterPack.GetLines: TArray<string>;
begin
  if (PackLanguage = 'en') and (Length(FLocalLines) > 0) then
    Result := FLocalLines
  else
    Result := FLines;
end;

{ TCharacterCatalog }

constructor TCharacterCatalog.Create(const ARoots: TArray<string>);
var
  Root, Folder: string;
  Folders: TArray<string>;
begin
  inherited Create;
  FPacks := TObjectList<TCharacterPack>.Create(True);
  FErrors := TStringList.Create;
  for Root in ARoots do
    if TDirectory.Exists(Root) then
      for Folder in TDirectory.GetDirectories(Root) do
        if Find(ExtractFileName(Folder)) = nil then
          Folders := Folders + [Folder];

  // One list in the order of the folder names, wherever each one lives.
  TArray.Sort<string>(Folders, TComparer<string>.Construct(
    function(const A, B: string): Integer
    begin
      Result := CompareText(ExtractFileName(A), ExtractFileName(B));
    end));

  for Folder in Folders do
    try
      if Find(ExtractFileName(Folder)) = nil then
        FPacks.Add(TCharacterPack.Create(Folder));
    except
      on E: Exception do
        FErrors.Add(ExtractFileName(Folder) + ': ' + E.Message);
    end;
end;

destructor TCharacterCatalog.Destroy;
begin
  FErrors.Free;
  FPacks.Free;
  inherited;
end;

function TCharacterCatalog.Find(const AId: string): TCharacterPack;
begin
  for Result in FPacks do
    if SameText(Result.Id, AId) then
      Exit;
  Result := nil;
end;

function TCharacterCatalog.GetCount: Integer;
begin
  Result := FPacks.Count;
end;

function TCharacterCatalog.GetItem(AIndex: Integer): TCharacterPack;
begin
  Result := FPacks[AIndex];
end;

end.
