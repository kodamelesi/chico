unit Chico.AI.LineGenerator;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections,
  Chico.Characters.Pack, Chico.AI.Client;

const
  // What a generated line is for. A line is only said when its tag fits
  // the moment.
  TagAny = 'any';
  TagMorning = 'morning';
  TagAfternoon = 'afternoon';
  TagEvening = 'evening';
  TagNight = 'night';
  TagWeekend = 'weekend';
  TagLongWork = 'longwork';
  TagBreak = 'break';
  TagWater = 'water';

type
  TAILine = record
    Tag: string;
    Text: string;
  end;

  /// Keeps the lines written by Claude for each character: the pack that
  /// ships with it (lines.json in its folder) and a small live stock.
  ///
  /// Nothing here makes the character wait: Take hands out a line that is
  /// already in stock (or nothing), and Maintain orders a new batch in the
  /// background when the stock runs low. The stock is kept on disk, so it
  /// is there at the next start and without a connection.
  ///
  /// Lines hold the placeholders {name}, {pet}, {time} and {minutes}
  /// instead of real values; the user's name is never sent.
  TLineGenerator = class
  private
    FAlive: IAliveFlag;
    FStock: TObjectDictionary<string, TList<TAILine>>;
    FRecent: TObjectDictionary<string, TStringList>;
    FShipped: TObjectDictionary<string, TList<TAILine>>;
    FLive: Boolean;
    FLanguage: string;
    FBusy: Boolean;
    FRetryAfter: TDateTime;
    FBackoffMinutes: Integer;
    FLastStatus: TAIStatus;
    FAsked: Boolean;
    FRequestDay: Integer;
    FRequestsToday: Integer;
    FLastInputTokens: Integer;
    FLastOutputTokens: Integer;
    procedure SetLanguage(const AValue: string);
    procedure ReceivedIn(const AId, ALanguage: string; const AResult: TAIResult);
    function Suffix: string;
    function Folder: string;
    function StockFile(const AId: string): string;
    function StockOf(const AId: string): TList<TAILine>;
    function RecentOf(const AId: string): TStringList;
    function ShippedOf(APack: TCharacterPack): TList<TAILine>;
    procedure SaveStock(const AId: string);
    procedure LoadUsage;
    procedure SaveUsage;
    function BuildUserPrompt(const AId: string): string;
    procedure Received(const AId: string; const AResult: TAIResult);
  public
    constructor Create;
    destructor Destroy; override;
    /// A stocked line for AId whose tag is one of ATags, removed from the
    /// stock. Empty when there is none.
    function Take(const AId: string; const ATags: array of string): string;
    /// A line for APack whose tag is one of ATags: from the live stock
    /// while Live is set, otherwise (or when that has none) from the pack
    /// that came with the character, avoiding what was said lately.
    function TakeFor(APack: TCharacterPack; const ATags: array of string): string;
    /// Whether lines ordered from Claude on this computer are handed out.
    property Live: Boolean read FLive write FLive;
    /// 'tr' or 'en': the language of the lines handed out and ordered.
    property Language: string read FLanguage write SetLanguage;
    function Count(const AId: string): Integer;
    /// Orders a batch for APack when its stock is low, unless one is on
    /// its way, the last one failed recently, or today's limit is reached.
    procedure Maintain(APack: TCharacterPack; const AModel: string);
    /// True once a request has come back, whatever the outcome.
    property Asked: Boolean read FAsked;
    property LastStatus: TAIStatus read FLastStatus;
    /// What the last answered request used, for working out its cost.
    property LastInputTokens: Integer read FLastInputTokens;
    property LastOutputTokens: Integer read FLastOutputTokens;
  end;

const
  /// The shape of an answer to LineSystemPrompt.
  LineSchema =
    '{"type":"object","properties":{"lines":{"type":"array","items":{"type":"object",' +
    '"properties":{"tag":{"type":"string","enum":["any","morning","afternoon","evening","night",' +
    '"weekend","longwork","break","water"]},"text":{"type":"string"}},' +
    '"required":["tag","text"],"additionalProperties":false}}},' +
    '"required":["lines"],"additionalProperties":false}';

/// The instructions for writing APack's lines: AAny lines that fit any
/// moment and APerTag for each of the eight other tags.
function LineSystemPrompt(APack: TCharacterPack; AAny, APerTag: Integer; const ALanguage: string = 'tr'): string;
/// The usable lines in AJson, which is an answer of the LineSchema shape
/// or a bare array of lines as kept on disk.
function ParseLines(const AJson: string): TArray<TAILine>;

implementation

uses
  System.IOUtils, System.JSON, System.Math, System.DateUtils, System.Threading, System.IniFiles,
  Chico.AI.KeyStore;

const
  LowStock = 6;
  MaxLineLength = 90;
  MaxRecent = 30;
  MaxRequestsPerDay = 5;
  FirstBackoffMinutes = 10;
  MaxBackoffMinutes = 6 * 60;
  MaxTokens = 6000;

  Tags: array[0..8] of string = (TagAny, TagMorning, TagAfternoon, TagEvening, TagNight,
    TagWeekend, TagLongWork, TagBreak, TagWater);

  SystemPromptFmt =
    'You write the speech-bubble lines of a desktop pet: a small character that walks along the ' +
    'top of the Windows taskbar and now and then says something to the person at the computer. ' +
    'The lines are shown one at a time in a small bubble above the character, hours apart, so ' +
    'each one has to stand on its own.'#10#10 +
    'The character: %s'#10#10 +
    '%s' +
    'Write in Turkish, in this character''s own voice: warm, playful, a little surprising, the ' +
    'way a pet that likes its owner would talk. Use the informal "sen". Keep every line under ' +
    '80 characters, one sentence or two very short ones, because the bubble is small. Plain ' +
    'text only: no emoji (the bubble cannot draw them), no quotation marks around the line, ' +
    'no stage directions.'#10#10 +
    'Placeholders are filled in when a line is shown; write them exactly as given:'#10 +
    '- {name}: the person''s first name. Use it in about a third of the lines, only as a form ' +
    'of address and never with a suffix attached to it (write "Hadi {name}, mola!", not ' +
    '"{name}''in molası"). The name may be missing, in which case the placeholder and the ' +
    'comma or space before it are removed, so the line must still read well without it; do ' +
    'not start a line with it.'#10 +
    '- {pet}: the character''s own name. Use it rarely.'#10 +
    '- {minutes}: how many minutes the person has been at the computer without a break. Only ' +
    'in "break" and "longwork" lines.'#10 +
    '- {time}: the current time as HH:MM.'#10#10 +
    'Each line has a tag saying when it may be shown:'#10 +
    '- any: fits any moment'#10 +
    '- morning, afternoon, evening, night: fits that time of day (night is after 23:00)'#10 +
    '- weekend: the person is at the computer on a Saturday or Sunday'#10 +
    '- longwork: the person has been working for a long stretch'#10 +
    '- break: a nudge to stand up and take a short break'#10 +
    '- water: a nudge to drink some water'#10#10 +
    'Write %d lines: %d tagged any and %d for each of the other eight tags. Make them differ ' +
    'from each other in subject and shape, not variations of one joke.';

function ReadText(const AFile: string): string;
begin
  Result := '';
  if FileExists(AFile) then
    try
      Result := TFile.ReadAllText(AFile, TEncoding.UTF8);
    except
      // unreadable stock is the same as no stock
    end;
end;

function IsKnownTag(const ATag: string): Boolean;
var
  Tag: string;
begin
  for Tag in Tags do
    if Tag = ATag then
      Exit(True);
  Result := False;
end;

function ParseLines(const AJson: string): TArray<TAILine>;
var
  Json, Item: TJSONValue;
  Lines: TJSONArray;
  Line: TAILine;
begin
  Result := nil;
  Json := TJSONObject.ParseJSONValue(AJson);
  try
    Lines := nil;
    if Json is TJSONArray then
      Lines := TJSONArray(Json)
    else if Json is TJSONObject then
      TJSONObject(Json).TryGetValue<TJSONArray>('lines', Lines);
    if Lines = nil then
      Exit;
    for Item in Lines do
    begin
      Line.Tag := Item.GetValue<string>('tag', '');
      Line.Text := Trim(Item.GetValue<string>('text', ''));
      // Too long for the bubble, or opening with a name that may be missing.
      if IsKnownTag(Line.Tag) and (Line.Text <> '') and (Length(Line.Text) <= MaxLineLength) and
        not Line.Text.StartsWith('{name}') then
        Result := Result + [Line];
    end;
  finally
    Json.Free;
  end;
end;

function LineSystemPrompt(APack: TCharacterPack; AAny, APerTag: Integer; const ALanguage: string): string;
var
  Character, Examples, Line: string;
begin
  Character := APack.Personality;
  if Character = '' then
    Character := Format('a character called "%s"; work out its nature from the name', [APack.Name]);

  Examples := '';
  if Length(APack.Lines) > 0 then
  begin
    Examples := 'Lines it already says, to show its voice (do not repeat them):'#10;
    for Line in APack.Lines do
      Examples := Examples + '- ' + Line + #10;
    Examples := Examples + #10;
  end;
  Result := Format(SystemPromptFmt, [Character, Examples, AAny + 8 * APerTag, AAny, APerTag]);
  if ALanguage = 'en' then
  begin
    Result := StringReplace(Result, 'Write in Turkish,', 'Write in English,', []);
    Result := StringReplace(Result, 'Use the informal "sen". ', '', []);
    Result := StringReplace(Result, '(write "Hadi {name}, mola!", not "{name}''in molası")',
      '(write "Come on {name}, break time!", not "{name}''s break")', []);
  end;
end;

{ TLineGenerator }

constructor TLineGenerator.Create;
begin
  inherited;
  FAlive := NewAliveFlag;
  FStock := TObjectDictionary<string, TList<TAILine>>.Create([doOwnsValues]);
  FRecent := TObjectDictionary<string, TStringList>.Create([doOwnsValues]);
  FShipped := TObjectDictionary<string, TList<TAILine>>.Create([doOwnsValues]);
  FBackoffMinutes := FirstBackoffMinutes;
  FLanguage := 'tr';
  LoadUsage;
end;

destructor TLineGenerator.Destroy;
begin
  FAlive.Die; // a batch still on its way is dropped when it arrives
  FShipped.Free;
  FRecent.Free;
  FStock.Free;
  inherited;
end;

function TLineGenerator.Folder: string;
begin
  Result := TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Chico\lines');
end;

procedure TLineGenerator.SetLanguage(const AValue: string);
begin
  if AValue = FLanguage then
    Exit;
  FLanguage := AValue;
  // What is held belongs to the other language.
  FStock.Clear;
  FShipped.Clear;
  FRecent.Clear;
end;

function TLineGenerator.Suffix: string;
begin
  // Turkish came first and keeps the plain file names.
  if FLanguage = 'en' then
    Result := '.en'
  else
    Result := '';
end;

function TLineGenerator.StockFile(const AId: string): string;
begin
  Result := TPath.Combine(Folder, LowerCase(AId) + Suffix + '.json');
end;

function TLineGenerator.StockOf(const AId: string): TList<TAILine>;
var
  Json: TJSONValue;
  Item: TJSONValue;
  Line: TAILine;
begin
  if FStock.TryGetValue(LowerCase(AId), Result) then
    Exit;
  Result := TList<TAILine>.Create;
  FStock.Add(LowerCase(AId), Result);
  Json := TJSONObject.ParseJSONValue(ReadText(StockFile(AId)));
  try
    if Json is TJSONArray then
      for Item in TJSONArray(Json) do
      begin
        Line.Tag := Item.GetValue<string>('tag', '');
        Line.Text := Item.GetValue<string>('text', '');
        if IsKnownTag(Line.Tag) and (Line.Text <> '') then
          Result.Add(Line);
      end;
  finally
    Json.Free;
  end;
end;

function TLineGenerator.RecentOf(const AId: string): TStringList;
begin
  if not FRecent.TryGetValue(LowerCase(AId), Result) then
  begin
    Result := TStringList.Create;
    FRecent.Add(LowerCase(AId), Result);
  end;
end;

procedure TLineGenerator.SaveStock(const AId: string);
var
  Lines: TJSONArray;
  Entry: TJSONObject;
  Line: TAILine;
begin
  Lines := TJSONArray.Create;
  try
    for Line in StockOf(AId) do
    begin
      Entry := TJSONObject.Create;
      Entry.AddPair('tag', Line.Tag);
      Entry.AddPair('text', Line.Text);
      Lines.AddElement(Entry);
    end;
    try
      ForceDirectories(Folder);
      TFile.WriteAllText(StockFile(AId), Lines.ToJSON, TEncoding.UTF8);
    except
      // the stock stays in memory; losing it at exit costs one request
    end;
  finally
    Lines.Free;
  end;
end;

procedure TLineGenerator.LoadUsage;
var
  Ini: TMemIniFile;
begin
  Ini := TMemIniFile.Create(TPath.Combine(Folder, 'usage.ini'));
  try
    FRequestDay := Ini.ReadInteger('usage', 'day', 0);
    FRequestsToday := Ini.ReadInteger('usage', 'requests', 0);
  finally
    Ini.Free;
  end;
end;

procedure TLineGenerator.SaveUsage;
var
  Ini: TMemIniFile;
begin
  try
    ForceDirectories(Folder);
    Ini := TMemIniFile.Create(TPath.Combine(Folder, 'usage.ini'));
    try
      Ini.WriteInteger('usage', 'day', FRequestDay);
      Ini.WriteInteger('usage', 'requests', FRequestsToday);
      Ini.UpdateFile;
    finally
      Ini.Free;
    end;
  except
    // the limit is then only kept for this run
  end;
end;

function TLineGenerator.Count(const AId: string): Integer;
begin
  Result := StockOf(AId).Count;
end;

function TLineGenerator.Take(const AId: string; const ATags: array of string): string;
var
  Stock: TList<TAILine>;
  Fitting: TList<Integer>;
  I, Chosen: Integer;
  Tag: string;
  Recent: TStringList;
begin
  Result := '';
  Stock := StockOf(AId);
  Fitting := TList<Integer>.Create;
  try
    for I := 0 to Stock.Count - 1 do
      for Tag in ATags do
        if Stock[I].Tag = Tag then
        begin
          Fitting.Add(I);
          Break;
        end;
    if Fitting.Count = 0 then
      Exit;
    Chosen := Fitting[Random(Fitting.Count)];
    Result := Stock[Chosen].Text;
    Stock.Delete(Chosen);
  finally
    Fitting.Free;
  end;

  Recent := RecentOf(AId);
  Recent.Add(Result);
  while Recent.Count > MaxRecent do
    Recent.Delete(0);
  SaveStock(AId);
end;

function TLineGenerator.ShippedOf(APack: TCharacterPack): TList<TAILine>;
begin
  if FShipped.TryGetValue(LowerCase(APack.Id), Result) then
    Exit;
  Result := TList<TAILine>.Create;
  FShipped.Add(LowerCase(APack.Id), Result);
  Result.AddRange(ParseLines(ReadText(TPath.Combine(ExtractFileDir(APack.SheetFile), 'lines' + Suffix + '.json'))));
end;

function TLineGenerator.TakeFor(APack: TCharacterPack; const ATags: array of string): string;
var
  Fresh, Fitting: TList<string>;
  Line: TAILine;
  Tag: string;
  Recent: TStringList;
begin
  Result := '';
  if FLive then
    Result := Take(APack.Id, ATags);
  if Result <> '' then
    Exit;

  // The pack is not used up: a line may come back, but not soon.
  Recent := RecentOf(APack.Id);
  Fitting := TList<string>.Create;
  Fresh := TList<string>.Create;
  try
    for Line in ShippedOf(APack) do
      for Tag in ATags do
        if Line.Tag = Tag then
        begin
          Fitting.Add(Line.Text);
          if Recent.IndexOf(Line.Text) < 0 then
            Fresh.Add(Line.Text);
          Break;
        end;
    if Fresh.Count > 0 then
      Result := Fresh[Random(Fresh.Count)]
    else if Fitting.Count > 0 then
      Result := Fitting[Random(Fitting.Count)]
    else
      Exit;
  finally
    Fresh.Free;
    Fitting.Free;
  end;
  Recent.Add(Result);
  while Recent.Count > MaxRecent do
    Recent.Delete(0);
end;

function TLineGenerator.BuildUserPrompt(const AId: string): string;
var
  Line: TAILine;
  Text: string;
  Used: TStringList;
begin
  // What it said lately and what is still in stock, so a new batch does
  // not bring the same ideas again.
  Used := TStringList.Create;
  try
    Used.AddStrings(RecentOf(AId));
    for Line in StockOf(AId) do
      Used.Add(Line.Text);
    Result := 'Write the next batch of lines.';
    if Used.Count > 0 then
    begin
      Result := Result + ' These were written before; avoid repeating them or their ideas:';
      for Text in Used do
        Result := Result + #10'- ' + Text;
    end;
  finally
    Used.Free;
  end;
end;

procedure TLineGenerator.Maintain(APack: TCharacterPack; const AModel: string);
var
  Key, Id, Model, SystemPrompt, UserPrompt, Asked: string;
  Alive: IAliveFlag;
  Today: Integer;
begin
  if FBusy or (APack = nil) or (Now < FRetryAfter) or (Count(APack.Id) >= LowStock) then
    Exit;

  Today := Trunc(Date);
  if Today <> FRequestDay then
  begin
    FRequestDay := Today;
    FRequestsToday := 0;
  end;
  if FRequestsToday >= MaxRequestsPerDay then
    Exit;

  Key := LoadApiKey;
  if Key = '' then
  begin
    FLastStatus := asNoKey;
    FAsked := True;
    FRetryAfter := IncMinute(Now, 1);
    Exit;
  end;

  // Everything the request needs is copied here; the pack may be gone by
  // the time the answer arrives.
  Id := APack.Id;
  Model := AModel;
  if Model = '' then
    Model := DefaultModel;
  SystemPrompt := LineSystemPrompt(APack, 10, 2, FLanguage);
  UserPrompt := BuildUserPrompt(Id);
  Alive := FAlive;
  Asked := FLanguage;

  FBusy := True;
  Inc(FRequestsToday);
  SaveUsage;
  TTask.Run(
    procedure
    var
      Answer: TAIResult;
    begin
      try
        Answer := AskClaude(Key, Model, SystemPrompt, UserPrompt, LineSchema, MaxTokens);
      except
        on E: Exception do
        begin
          Answer := Default(TAIResult);
          Answer.Status := asBadResponse;
          Answer.Detail := E.Message;
        end;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            ReceivedIn(Id, Asked, Answer);
        end);
    end);
end;

procedure TLineGenerator.ReceivedIn(const AId, ALanguage: string; const AResult: TAIResult);
var
  Current: string;
begin
  // The language may have been switched while the request was out: the
  // answer belongs to the stock of the language it was asked in.
  Current := FLanguage;
  Language := ALanguage;
  try
    Received(AId, AResult);
  finally
    Language := Current;
  end;
end;

procedure TLineGenerator.Received(const AId: string; const AResult: TAIResult);
var
  Json, Item: TJSONValue;
  Lines: TJSONArray;
  Stock: TList<TAILine>;
  Line, Existing: TAILine;
  Known: Boolean;
  Added: Integer;
begin
  FBusy := False;
  FAsked := True;
  FLastStatus := AResult.Status;
  FLastInputTokens := AResult.InputTokens;
  FLastOutputTokens := AResult.OutputTokens;
  Added := 0;

  if AResult.Status = asOk then
  begin
    Stock := StockOf(AId);
    Json := TJSONObject.ParseJSONValue(AResult.Text);
    try
      if (Json is TJSONObject) and TJSONObject(Json).TryGetValue<TJSONArray>('lines', Lines) then
        for Item in Lines do
        begin
          Line.Tag := Item.GetValue<string>('tag', '');
          Line.Text := Trim(Item.GetValue<string>('text', ''));
          // Too long for the bubble, or something already in stock.
          if not IsKnownTag(Line.Tag) or (Line.Text = '') or (Length(Line.Text) > MaxLineLength) then
            Continue;
          Known := False;
          for Existing in Stock do
            if SameText(Existing.Text, Line.Text) then
              Known := True;
          if not Known then
          begin
            Stock.Add(Line);
            Inc(Added);
          end;
        end;
    finally
      Json.Free;
    end;
    if Added = 0 then
      FLastStatus := asBadResponse
    else
      SaveStock(AId);
  end;

  if FLastStatus = asOk then
  begin
    FBackoffMinutes := FirstBackoffMinutes;
    FRetryAfter := 0;
  end
  else
  begin
    // Each failure in a row waits twice as long before the next try.
    FRetryAfter := IncMinute(Now, FBackoffMinutes);
    FBackoffMinutes := Min(FBackoffMinutes * 2, MaxBackoffMinutes);
  end;
end;

end.
