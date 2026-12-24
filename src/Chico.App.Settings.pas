unit Chico.App.Settings;

interface

uses
  System.Generics.Collections;

type
  TSettings = class
  private
    FFileName: string;
    FCharacterId: string;
    FRecent: TArray<string>;
    FActivity: Integer;
    FSizePercent: Integer;
    FRemindersEnabled: Boolean;
    FReminderMinutes: Integer;
    FUserName: string;
    FNameAsked: Boolean;
    FAIEnabled: Boolean;
    FAIModel: string;
    FLastGreeting: string;
    FStoreIndex: string;
    FUpdateAuto: Boolean;
    FUpdateChecked: string;
    FUpdateSource: string;
    FTalkSeconds: Integer;
    FLanguage: string;
    FPetNames: TDictionary<string, string>;
  public
    constructor Create(const AFileName: string);
    destructor Destroy; override;
    procedure Load;
    procedure Save;
    /// The name the user gave the character AId, or ADefault when none.
    function PetName(const AId, ADefault: string): string;
    /// An empty name, or one equal to ADefault, removes the user's choice.
    procedure SetPetName(const AId, AName, ADefault: string);
    property CharacterId: string read FCharacterId write FCharacterId;
    /// The characters used lately, the latest first.
    property Recent: TArray<string> read FRecent;
    /// Puts AId at the front of Recent.
    procedure NoteRecent(const AId: string);
    /// How often the character walks: 0 rarely, 1 normally, 2 often.
    property Activity: Integer read FActivity write FActivity;
    property SizePercent: Integer read FSizePercent write FSizePercent;
    property RemindersEnabled: Boolean read FRemindersEnabled write FRemindersEnabled;
    property ReminderMinutes: Integer read FReminderMinutes write FReminderMinutes;
    /// What the character calls the user; empty when not given.
    property UserName: string read FUserName write FUserName;
    /// The user has been asked for their name once, whatever they answered.
    property NameAsked: Boolean read FNameAsked write FNameAsked;
    /// Lines written by Claude. Needs an API key in the key store as well.
    property AIEnabled: Boolean read FAIEnabled write FAIEnabled;
    /// Empty means the application's default model.
    property AIModel: string read FAIModel write FAIModel;
    /// The day (yyyy-mm-dd) the character last greeted the user.
    property LastGreeting: string read FLastGreeting write FLastGreeting;
    /// Where the catalog of downloadable characters is read from; empty
    /// means the application's own address.
    property StoreIndex: string read FStoreIndex write FStoreIndex;
    /// Whether a newer release is looked for by itself, once a day.
    /// 'tr' or 'en'; empty follows Windows.
    property Language: string read FLanguage write FLanguage;
    property UpdateAuto: Boolean read FUpdateAuto write FUpdateAuto;
    /// The day (yyyy-mm-dd) a newer release was last looked for.
    property UpdateChecked: string read FUpdateChecked write FUpdateChecked;
    /// For trying the updater out: a file describing a release. Not saved.
    property UpdateSource: string read FUpdateSource;
    /// For trying things out: seconds between the character's own remarks
    /// instead of the pace its activity sets. Not saved.
    property TalkSeconds: Integer read FTalkSeconds;
  end;

implementation

uses
  System.SysUtils, System.Classes, System.Math, System.IniFiles;

const
  NamesSection = 'names';

constructor TSettings.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  FActivity := 1;
  FSizePercent := 100;
  FRemindersEnabled := True;
  FReminderMinutes := 60;
  FPetNames := TDictionary<string, string>.Create;
end;

destructor TSettings.Destroy;
begin
  FPetNames.Free;
  inherited;
end;

function TSettings.PetName(const AId, ADefault: string): string;
begin
  if not FPetNames.TryGetValue(LowerCase(AId), Result) or (Result = '') then
    Result := ADefault;
end;

procedure TSettings.SetPetName(const AId, AName, ADefault: string);
var
  Name: string;
begin
  Name := Trim(AName);
  if (Name = '') or (Name = ADefault) then
    FPetNames.Remove(LowerCase(AId))
  else
    FPetNames.AddOrSetValue(LowerCase(AId), Name);
end;

procedure TSettings.Load;
var
  Entry: string;
  Ini: TMemIniFile;
  Values: TStringList;
  I: Integer;
begin
  if not FileExists(FFileName) then
    Exit;
  Ini := TMemIniFile.Create(FFileName, TEncoding.UTF8);
  Values := TStringList.Create;
  try
    FCharacterId := Ini.ReadString('pet', 'character', FCharacterId);
    FRecent := nil;
    for Entry in Ini.ReadString('pet', 'recent', '').Split([',']) do
      if Trim(Entry) <> '' then
        FRecent := FRecent + [Trim(Entry)];
    FActivity := EnsureRange(Ini.ReadInteger('pet', 'activity', FActivity), 0, 2);
    FSizePercent := EnsureRange(Ini.ReadInteger('pet', 'size', FSizePercent), 25, 400);
    FRemindersEnabled := Ini.ReadBool('reminders', 'enabled', FRemindersEnabled);
    FReminderMinutes := EnsureRange(Ini.ReadInteger('reminders', 'minutes', FReminderMinutes), 1, 24 * 60);
    FUserName := Trim(Ini.ReadString('user', 'name', ''));
    FNameAsked := Ini.ReadBool('user', 'asked', False);
    FLastGreeting := Ini.ReadString('user', 'greeted', '');
    FAIEnabled := Ini.ReadBool('ai', 'enabled', False);
    FAIModel := Trim(Ini.ReadString('ai', 'model', ''));
    FStoreIndex := Trim(Ini.ReadString('store', 'index', ''));
    FUpdateAuto := Ini.ReadBool('update', 'auto', True);
    FUpdateChecked := Ini.ReadString('update', 'checked', '');
    FUpdateSource := Trim(Ini.ReadString('update', 'source', ''));
    FTalkSeconds := Ini.ReadInteger('pet', 'talkSeconds', 0);
    FLanguage := LowerCase(Trim(Ini.ReadString('app', 'language', '')));

    FPetNames.Clear;
    Ini.ReadSectionValues(NamesSection, Values);
    for I := 0 to Values.Count - 1 do
      if Trim(Values.ValueFromIndex[I]) <> '' then
        FPetNames.AddOrSetValue(LowerCase(Trim(Values.Names[I])), Trim(Values.ValueFromIndex[I]));
  finally
    Values.Free;
    Ini.Free;
  end;
end;

procedure TSettings.Save;
var
  Ini: TMemIniFile;
  Pair: TPair<string, string>;
begin
  ForceDirectories(ExtractFileDir(FFileName));
  Ini := TMemIniFile.Create(FFileName, TEncoding.UTF8);
  try
    Ini.WriteString('pet', 'character', FCharacterId);
    Ini.WriteString('pet', 'recent', string.Join(',', FRecent));
    Ini.WriteInteger('pet', 'activity', FActivity);
    Ini.WriteInteger('pet', 'size', FSizePercent);
    Ini.WriteBool('reminders', 'enabled', FRemindersEnabled);
    Ini.WriteInteger('reminders', 'minutes', FReminderMinutes);
    Ini.WriteString('user', 'name', FUserName);
    Ini.WriteBool('user', 'asked', FNameAsked);
    Ini.WriteString('user', 'greeted', FLastGreeting);
    Ini.WriteBool('ai', 'enabled', FAIEnabled);
    Ini.WriteString('ai', 'model', FAIModel);
    Ini.WriteString('store', 'index', FStoreIndex);
    Ini.WriteBool('update', 'auto', FUpdateAuto);
    Ini.WriteString('app', 'language', FLanguage);
    Ini.WriteString('update', 'checked', FUpdateChecked);
    Ini.EraseSection(NamesSection);
    for Pair in FPetNames do
      Ini.WriteString(NamesSection, Pair.Key, Pair.Value);
    Ini.UpdateFile;
  finally
    Ini.Free;
  end;
end;

procedure TSettings.NoteRecent(const AId: string);
const
  MaxRecent = 8;
var
  Entry: string;
  Kept: TArray<string>;
begin
  Kept := [AId];
  for Entry in FRecent do
    if not SameText(Entry, AId) and (Length(Kept) < MaxRecent) then
      Kept := Kept + [Entry];
  FRecent := Kept;
end;

end.
