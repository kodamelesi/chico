unit Chico.Hints.Provider;

interface

uses
  Chico.Characters.Pack, Chico.AI.LineGenerator;

type
  /// Chooses what the character says: its own lines from the pack mixed
  /// with reminders (clock, break, water), never the same text twice in a row.
  THintProvider = class
  private
    FPack: TCharacterPack;
    FLast: string;
    FWorkingSince: TDateTime;
    FNextTimedIsWater: Boolean;
    FUserName: string;
    FPetName: string;
    FGenerator: TLineGenerator;
    function Fill(const AText: string): string;
    function Generated(const ATags: array of string): string;
    function TimeOfDayTag: string;
    function MinutesWorked: Integer;
    function ReminderText(AKind: TReminderKind): string;
    function RandomReminder: string;
    function RandomLine: string;
    function Remember(const AText: string): string;
  public
    constructor Create;
    procedure SetPack(APack: TCharacterPack);
    /// Tells the provider how long the user has been idle, so it can tell
    /// when a break was taken.
    procedure NoteIdle(ASeconds: Cardinal);
    /// Text for when the mouse rests on the character.
    function NextHoverText: string;
    /// Text for a reminder that pops up on its own; alternates break and water.
    function NextTimedText: string;
    /// Something for the character to say of its own accord.
    function NextSpokenText: string;
    /// AText with {name} and {pet} filled in. Without a user name, {name}
    /// disappears together with the comma or space that led up to it.
    function Personalize(const AText: string): string;
    property UserName: string read FUserName write FUserName;
    property PetName: string read FPetName write FPetName;
    /// What the character says the first time it sees the user in a day.
    function Greeting: string;
    /// Where lines written by Claude come from; nil or left empty, the
    /// provider uses the pack's own lines. Not owned.
    property Generator: TLineGenerator read FGenerator write FGenerator;
  end;

implementation

uses
  System.SysUtils, System.DateUtils, Chico.App.Strings;

const
  BreakAfterIdleSeconds = 5 * 60;
  MentionBreakAfterMinutes = 20;
  LineChance = 0.6;
  PersonalChance = 0.25;
  GeneratedChance = 0.75;  // how often a line from Claude is preferred when one is in stock
  MomentChance = 0.4;      // how often that line is one written for this time of day
  LongWorkMinutes = 90;

constructor THintProvider.Create;
begin
  inherited;
  FWorkingSince := Now;
end;

procedure THintProvider.SetPack(APack: TCharacterPack);
begin
  FPack := APack;
  FLast := '';
end;

procedure THintProvider.NoteIdle(ASeconds: Cardinal);
begin
  if ASeconds >= BreakAfterIdleSeconds then
    FWorkingSince := Now;
end;

function THintProvider.MinutesWorked: Integer;
begin
  Result := MinutesBetween(Now, FWorkingSince);
end;

function THintProvider.Personalize(const AText: string): string;
const
  Token = '{name}';
var
  StartsWithName: Boolean;
begin
  Result := StringReplace(AText, '{pet}', FPetName, [rfReplaceAll]);
  if FUserName <> '' then
    Exit(StringReplace(Result, Token, FUserName, [rfReplaceAll]));

  StartsWithName := Result.StartsWith(Token);
  Result := StringReplace(Result, Token + ', ', '', [rfReplaceAll]);
  Result := StringReplace(Result, ', ' + Token, '', [rfReplaceAll]);
  Result := StringReplace(Result, ' ' + Token, '', [rfReplaceAll]);
  Result := Trim(StringReplace(Result, Token, '', [rfReplaceAll]));
  // "{name}, su iç." becomes "Su iç."
  if StartsWithName and (Result <> '') then
    Result := AnsiUpperCase(Result[1]) + Copy(Result, 2);
end;

function THintProvider.Fill(const AText: string): string;
begin
  Result := StringReplace(AText, '{time}', FormatDateTime('hh:nn', Now), [rfReplaceAll]);
  Result := StringReplace(Result, '{minutes}', IntToStr(MinutesWorked), [rfReplaceAll]);
  Result := Personalize(Result);
end;

function THintProvider.Generated(const ATags: array of string): string;
begin
  Result := '';
  if Assigned(FGenerator) and Assigned(FPack) then
    Result := FGenerator.TakeFor(FPack, ATags);
end;

function THintProvider.TimeOfDayTag: string;
begin
  case HourOf(Now) of
    5..11: Result := TagMorning;
    12..17: Result := TagAfternoon;
    18..22: Result := TagEvening;
  else
    Result := TagNight;
  end;
end;

function THintProvider.Greeting: string;
begin
  Result := Generated([TimeOfDayTag]);
  if Result = '' then
    case HourOf(Now) of
      5..11: Result := SGreetingMorning;
      12..17: Result := SGreetingAfternoon;
    else
      Result := SGreetingEvening;
    end;
  Result := Remember(Fill(Result));
end;

function THintProvider.ReminderText(AKind: TReminderKind): string;
begin
  Result := '';
  case AKind of
    rkBreak: Result := Generated([TagBreak]);
    rkWater: Result := Generated([TagWater]);
  end;
  if Result <> '' then
    Exit(Fill(Result));
  if Assigned(FPack) then
    Result := FPack.Reminders[AKind];
  if Result = '' then
    case AKind of
      rkClock: Result := SReminderClock;
      rkBreak: Result := SReminderBreak;
      rkWater: Result := SReminderWater;
    end;
  Result := Fill(Result);
end;

function THintProvider.RandomReminder: string;
begin
  case Random(3) of
    0: Result := ReminderText(rkClock);
    1: Result := ReminderText(rkWater);
  else
    // Telling someone who just sat down to take a break would be silly.
    if MinutesWorked >= MentionBreakAfterMinutes then
      Result := ReminderText(rkBreak)
    else
      Result := ReminderText(rkClock);
  end;
end;

function THintProvider.RandomLine: string;
begin
  Result := '';
  if Random < GeneratedChance then
  begin
    // Now and then one written for this very moment, otherwise any.
    if Random < MomentChance then
    begin
      if MinutesWorked >= LongWorkMinutes then
        Result := Generated([TagLongWork]);
      if (Result = '') and (DayOfTheWeek(Now) >= DaySaturday) then
        Result := Generated([TagWeekend]);
      if Result = '' then
        Result := Generated([TimeOfDayTag]);
    end;
    if Result = '' then
      Result := Generated([TagAny]);
  end;
  if Result <> '' then
    Exit(Fill(Result));

  if (FUserName <> '') and (Random < PersonalChance) then
    case Random(4) of
      0: Result := SPersonalLine1;
      1: Result := SPersonalLine2;
      2: Result := SPersonalLine3;
    else
      Result := SPersonalLine4;
    end
  else if Assigned(FPack) and (Length(FPack.Lines) > 0) then
    Result := FPack.Lines[Random(Length(FPack.Lines))]
  else
    case Random(3) of
      0: Result := SGenericLine1;
      1: Result := SGenericLine2;
    else
      Result := SGenericLine3;
    end;
  Result := Fill(Result);
end;

function THintProvider.Remember(const AText: string): string;
begin
  FLast := AText;
  Result := AText;
end;

function THintProvider.NextHoverText: string;
var
  Attempt: Integer;
begin
  for Attempt := 1 to 8 do
  begin
    if Random < LineChance then
      Result := RandomLine
    else
      Result := RandomReminder;
    if Result <> FLast then
      Break;
  end;
  Result := Remember(Result);
end;

function THintProvider.NextSpokenText: string;
var
  Attempt: Integer;
begin
  for Attempt := 1 to 8 do
  begin
    Result := RandomLine;
    if Result <> FLast then
      Break;
  end;
  Result := Remember(Result);
end;

function THintProvider.NextTimedText: string;
begin
  if FNextTimedIsWater or (MinutesWorked < MentionBreakAfterMinutes) then
    Result := ReminderText(rkWater)
  else
    Result := ReminderText(rkBreak);
  FNextTimedIsWater := not FNextTimedIsWater;
  Result := Remember(Result);
end;

end.
