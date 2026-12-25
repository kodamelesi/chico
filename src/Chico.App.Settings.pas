unit Chico.App.Settings;

interface

uses
  System.Generics.Collections;

const
  MaxOwnReminders = 20;
  MaxCompanions = 2; // characters on screen beside the first

type
  /// Something the user asked to be reminded of at a time of day.
  TOwnReminder = record
    Minute: Integer;  // of the day
    Daily: Boolean;
    /// yyyy-mm-dd. For a daily one, the day it last went off; for one that
    /// goes off once, the day it is due.
    Day: string;
    Text: string;
    function TimeText: string;
  end;

  TSettings = class
  private
    FFileName: string;
    FCharacterId: string;
    FCompanions: TArray<string>;
    FRecent: TArray<string>;
    FActivity: Integer;
    FSizePercent: Integer;
    FOnWindows: Boolean;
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
    FMeetSeconds: Integer;
    FLanguage: string;
    FPetNames: TDictionary<string, string>;
    FOwn: TArray<TOwnReminder>;
    FPomodoroWork: Integer;
    FPomodoroBreak: Integer;
    FQuietEnabled: Boolean;
    FQuietFrom: Integer;
    FQuietTo: Integer;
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
    /// The other characters on screen beside that one, MaxCompanions at most.
    property Companions: TArray<string> read FCompanions write FCompanions;
    /// Minutes of work and of rest in one pomodoro round.
    property PomodoroWork: Integer read FPomodoroWork;
    property PomodoroBreak: Integer read FPomodoroBreak;
    /// Hours in which the character says nothing by itself. From and To
    /// are minutes of the day; From after To means across midnight.
    property QuietEnabled: Boolean read FQuietEnabled write FQuietEnabled;
    property QuietFrom: Integer read FQuietFrom write FQuietFrom;
    property QuietTo: Integer read FQuietTo write FQuietTo;
    function IsQuiet(ANow: TDateTime): Boolean;
    /// The user's own reminders, the earliest time of day first.
    property OwnReminders: TArray<TOwnReminder> read FOwn;
    /// One that goes off once is due today if its time is still ahead,
    /// otherwise tomorrow. False when the list is full or the text empty.
    function AddOwnReminder(AMinute: Integer; ADaily: Boolean; const AText: string; ANow: TDateTime): Boolean;
    procedure DeleteOwnReminder(AIndex: Integer);
    /// Index of a reminder whose time has come, or -1.
    function DueOwnReminder(ANow: TDateTime): Integer;
    /// It has been shown: a daily one waits for tomorrow, the other is removed.
    procedure OwnReminderShown(AIndex: Integer; ANow: TDateTime);
    /// The characters used lately, the latest first.
    property Recent: TArray<string> read FRecent;
    /// Puts AId at the front of Recent.
    procedure NoteRecent(const AId: string);
    /// How often the character walks: 0 rarely, 1 normally, 2 often.
    property Activity: Integer read FActivity write FActivity;
    property SizePercent: Integer read FSizePercent write FSizePercent;
    /// Whether it climbs onto the windows of other applications.
    property OnWindows: Boolean read FOnWindows write FOnWindows;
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
    /// Seconds between two greetings of characters that meet; 0 for the
    /// usual pause. Only read, for trying things out.
    property MeetSeconds: Integer read FMeetSeconds;
  end;

/// A minute of the day as 15:00.
function ClockText(AMinute: Integer): string;
/// Reads a time of day as people type it: 15:00, 15.00, 1500, 9.
function TryParseClock(const AText: string; out AMinute: Integer): Boolean;

implementation

uses
  System.SysUtils, System.Classes, System.Math, System.IniFiles, System.DateUtils;

const
  NamesSection = 'names';
  OwnSection = 'own';
  DayFormat = 'yyyy-mm-dd';

function TryParseClock(const AText: string; out AMinute: Integer): Boolean;
var
  Text: string;
  Parts: TArray<string>;
  Hour, Minute: Integer;
begin
  Result := False;
  Text := Trim(AText).Replace('.', ':').Replace(' ', '');
  Minute := 0;
  if Text.Contains(':') then
  begin
    Parts := Text.Split([':']);
    if (Length(Parts) <> 2) or not TryStrToInt(Parts[0], Hour) or not TryStrToInt(Parts[1], Minute) then
      Exit;
  end
  else if (Length(Text) in [1, 2]) and TryStrToInt(Text, Hour) then
    // just the hour
  else if (Length(Text) in [3, 4]) and TryStrToInt(Text, Hour) then
  begin
    Minute := Hour mod 100;
    Hour := Hour div 100;
  end
  else
    Exit;
  if (Hour < 0) or (Hour > 23) or (Minute < 0) or (Minute > 59) then
    Exit;
  AMinute := Hour * 60 + Minute;
  Result := True;
end;

function MinuteOfDay(ANow: TDateTime): Integer;
begin
  Result := HourOf(ANow) * 60 + MinuteOf(ANow);
end;

function ClockText(AMinute: Integer): string;
begin
  Result := Format('%.2d:%.2d', [AMinute div 60, AMinute mod 60]);
end;

function TOwnReminder.TimeText: string;
begin
  Result := ClockText(Minute);
end;

function TSettings.IsQuiet(ANow: TDateTime): Boolean;
var
  Minute: Integer;
begin
  Minute := MinuteOfDay(ANow);
  if not FQuietEnabled or (FQuietFrom = FQuietTo) then
    Result := False
  else if FQuietFrom < FQuietTo then
    Result := (Minute >= FQuietFrom) and (Minute < FQuietTo)
  else
    Result := (Minute >= FQuietFrom) or (Minute < FQuietTo);
end;

function TSettings.AddOwnReminder(AMinute: Integer; ADaily: Boolean; const AText: string; ANow: TDateTime): Boolean;
var
  Item: TOwnReminder;
  At: Integer;
begin
  Result := (Length(FOwn) < MaxOwnReminders) and (Trim(AText) <> '') and (AMinute >= 0) and (AMinute < 24 * 60);
  if not Result then
    Exit;
  Item.Minute := AMinute;
  Item.Daily := ADaily;
  Item.Text := Trim(AText);
  if AMinute > MinuteOfDay(ANow) then
  begin
    // Still ahead today.
    if ADaily then
      Item.Day := ''
    else
      Item.Day := FormatDateTime(DayFormat, ANow);
  end
  else if ADaily then
    Item.Day := FormatDateTime(DayFormat, ANow) // starts tomorrow
  else
    Item.Day := FormatDateTime(DayFormat, IncDay(ANow));
  At := Length(FOwn);
  while (At > 0) and (FOwn[At - 1].Minute > AMinute) do
    Dec(At);
  Insert(Item, FOwn, At);
end;

procedure TSettings.DeleteOwnReminder(AIndex: Integer);
begin
  if (AIndex >= 0) and (AIndex < Length(FOwn)) then
    Delete(FOwn, AIndex, 1);
end;

function TSettings.DueOwnReminder(ANow: TDateTime): Integer;
var
  I: Integer;
  Today: string;
  Late: Boolean;
begin
  Today := FormatDateTime(DayFormat, ANow);
  for I := 0 to High(FOwn) do
  begin
    Late := MinuteOfDay(ANow) >= FOwn[I].Minute;
    if FOwn[I].Daily then
    begin
      if Late and (FOwn[I].Day < Today) then
        Exit(I);
    end
    else if (FOwn[I].Day < Today) or ((FOwn[I].Day = Today) and Late) then
      Exit(I);
  end;
  Result := -1;
end;

procedure TSettings.OwnReminderShown(AIndex: Integer; ANow: TDateTime);
begin
  if (AIndex < 0) or (AIndex >= Length(FOwn)) then
    Exit;
  if FOwn[AIndex].Daily then
    FOwn[AIndex].Day := FormatDateTime(DayFormat, ANow)
  else
    Delete(FOwn, AIndex, 1);
end;

constructor TSettings.Create(const AFileName: string);
begin
  inherited Create;
  FFileName := AFileName;
  FActivity := 1;
  FSizePercent := 100;
  FOnWindows := True;
  FRemindersEnabled := True;
  FReminderMinutes := 60;
  FPomodoroWork := 25;
  FPomodoroBreak := 5;
  FQuietFrom := 22 * 60;
  FQuietTo := 8 * 60;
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
  I, Bar: Integer;
  Rest: string;
  Parts: TArray<string>;
  Item: TOwnReminder;
begin
  if not FileExists(FFileName) then
    Exit;
  Ini := TMemIniFile.Create(FFileName, TEncoding.UTF8);
  Values := TStringList.Create;
  try
    FCharacterId := Ini.ReadString('pet', 'character', FCharacterId);
    FCompanions := nil;
    for Entry in Ini.ReadString('pet', 'companions', '').Split([',']) do
      if (Trim(Entry) <> '') and (Length(FCompanions) < MaxCompanions) then
        FCompanions := FCompanions + [Trim(Entry)];
    FRecent := nil;
    for Entry in Ini.ReadString('pet', 'recent', '').Split([',']) do
      if Trim(Entry) <> '' then
        FRecent := FRecent + [Trim(Entry)];
    FActivity := EnsureRange(Ini.ReadInteger('pet', 'activity', FActivity), 0, 2);
    FSizePercent := EnsureRange(Ini.ReadInteger('pet', 'size', FSizePercent), 25, 400);
    FOnWindows := Ini.ReadBool('pet', 'onWindows', FOnWindows);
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
    FMeetSeconds := Ini.ReadInteger('pet', 'meetSeconds', 0);
    FLanguage := LowerCase(Trim(Ini.ReadString('app', 'language', '')));
    FPomodoroWork := EnsureRange(Ini.ReadInteger('pomodoro', 'work', FPomodoroWork), 1, 180);
    FPomodoroBreak := EnsureRange(Ini.ReadInteger('pomodoro', 'break', FPomodoroBreak), 1, 60);
    FQuietEnabled := Ini.ReadBool('quiet', 'enabled', False);
    if not TryParseClock(Ini.ReadString('quiet', 'from', ''), FQuietFrom) then
      FQuietFrom := 22 * 60;
    if not TryParseClock(Ini.ReadString('quiet', 'to', ''), FQuietTo) then
      FQuietTo := 8 * 60;

    FPetNames.Clear;
    Ini.ReadSectionValues(NamesSection, Values);
    for I := 0 to Values.Count - 1 do
      if Trim(Values.ValueFromIndex[I]) <> '' then
        FPetNames.AddOrSetValue(LowerCase(Trim(Values.Names[I])), Trim(Values.ValueFromIndex[I]));

    // time|daily|day|text; the text may hold bars of its own.
    FOwn := nil;
    Values.Clear;
    Ini.ReadSectionValues(OwnSection, Values);
    for I := 0 to Values.Count - 1 do
    begin
      Rest := Values.ValueFromIndex[I];
      Parts := nil;
      while Length(Parts) < 3 do
      begin
        Bar := Pos('|', Rest);
        if Bar = 0 then
          Break;
        Parts := Parts + [Copy(Rest, 1, Bar - 1)];
        Delete(Rest, 1, Bar);
      end;
      if (Length(Parts) < 3) or (Trim(Rest) = '') or not TryParseClock(Parts[0], Item.Minute) or
        (Length(FOwn) >= MaxOwnReminders) then
        Continue;
      Item.Daily := Trim(Parts[1]) = '1';
      Item.Day := Trim(Parts[2]);
      Item.Text := Trim(Rest);
      FOwn := FOwn + [Item];
    end;
  finally
    Values.Free;
    Ini.Free;
  end;
end;

procedure TSettings.Save;
var
  Ini: TMemIniFile;
  Pair: TPair<string, string>;
  I: Integer;
begin
  ForceDirectories(ExtractFileDir(FFileName));
  Ini := TMemIniFile.Create(FFileName, TEncoding.UTF8);
  try
    Ini.WriteString('pet', 'character', FCharacterId);
    Ini.WriteString('pet', 'companions', string.Join(',', FCompanions));
    Ini.WriteString('pet', 'recent', string.Join(',', FRecent));
    Ini.WriteInteger('pet', 'activity', FActivity);
    Ini.WriteInteger('pet', 'size', FSizePercent);
    Ini.WriteBool('pet', 'onWindows', FOnWindows);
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
    Ini.WriteInteger('pomodoro', 'work', FPomodoroWork);
    Ini.WriteInteger('pomodoro', 'break', FPomodoroBreak);
    Ini.WriteBool('quiet', 'enabled', FQuietEnabled);
    Ini.WriteString('quiet', 'from', ClockText(FQuietFrom));
    Ini.WriteString('quiet', 'to', ClockText(FQuietTo));
    Ini.WriteString('update', 'checked', FUpdateChecked);
    Ini.EraseSection(NamesSection);
    for Pair in FPetNames do
      Ini.WriteString(NamesSection, Pair.Key, Pair.Value);
    Ini.EraseSection(OwnSection);
    for I := 0 to High(FOwn) do
      Ini.WriteString(OwnSection, IntToStr(I + 1),
        Format('%s|%d|%s|%s', [FOwn[I].TimeText, Ord(FOwn[I].Daily), FOwn[I].Day, FOwn[I].Text]));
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
