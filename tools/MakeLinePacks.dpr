program MakeLinePacks;

// Writes lines.json into character folders: lines by Claude that ship with
// the character, so it has plenty to say without an API key of the user's.
//
//   MakeLinePacks <characters folder> <lines per character> [en] [id ...]
//
// With "en" the lines are English and go into lines.en.json.
//
// A character that already has enough lines is left alone, so a run that
// was interrupted can simply be started again. Every request is billed to
// the key the application itself uses (see Chico.AI.KeyStore).

{$APPTYPE CONSOLE}

uses
  System.SysUtils, System.Classes, System.IOUtils, System.JSON, System.Generics.Collections,
  Chico.Characters.Pack, Chico.AI.Client, Chico.AI.KeyStore, Chico.AI.LineGenerator;

const
  AnyPerRequest = 26;
  PerTagPerRequest = 3; // eight tags: 50 lines a request
  MaxTokens = 12000;
  MaxFailures = 4;
  WaitAfterFailureMs = 20000;
  InputPricePerMTok = 4.0;
  OutputPricePerMTok = 20.0;

var
  TotalIn, TotalOut: Int64;
  Language: string = 'tr';
  FirstId: Integer = 3;

function LoadLines(const AFile: string): TList<TAILine>;
begin
  Result := TList<TAILine>.Create;
  if FileExists(AFile) then
    Result.AddRange(ParseLines(TFile.ReadAllText(AFile, TEncoding.UTF8)));
end;

procedure SaveLines(const AFile: string; ALines: TList<TAILine>);
var
  Json: TJSONArray;
  Entry: TJSONObject;
  Line: TAILine;
begin
  Json := TJSONArray.Create;
  try
    for Line in ALines do
    begin
      Entry := TJSONObject.Create;
      Entry.AddPair('tag', Line.Tag);
      Entry.AddPair('text', Line.Text);
      Json.AddElement(Entry);
    end;
    TFile.WriteAllText(AFile, Json.Format(1), TUTF8Encoding.Create(False));
  finally
    Json.Free;
  end;
end;

function Wanted(const AId: string): Boolean;
var
  I: Integer;
begin
  if ParamCount < FirstId then
    Exit(True);
  Result := False;
  for I := FirstId to ParamCount do
    if SameText(ParamStr(I), AId) then
      Result := True;
end;

function PackSuffix: string;
begin
  if Language = 'en' then
    Result := '.en'
  else
    Result := '';
end;

/// False when going on is pointless (no key, no credit).
function Fill(APack: TCharacterPack; const AKey: string; ATarget: Integer): Boolean;
var
  FileName, Prompt: string;
  Lines: TList<TAILine>;
  Line, Existing: TAILine;
  Answer: TAIResult;
  Failures, Added: Integer;
  Known: Boolean;
begin
  Result := True;
  FileName := TPath.Combine(ExtractFileDir(APack.SheetFile), 'lines' + PackSuffix + '.json');
  Lines := LoadLines(FileName);
  try
    Failures := 0;
    while (Lines.Count < ATarget) and (Failures < MaxFailures) do
    begin
      Prompt := 'Write the next batch of lines.';
      if Lines.Count > 0 then
      begin
        Prompt := Prompt + ' These were written before; avoid repeating them or their ideas:';
        for Line in Lines do
          Prompt := Prompt + #10'- ' + Line.Text;
      end;
      Answer := AskClaude(AKey, DefaultModel, LineSystemPrompt(APack, AnyPerRequest, PerTagPerRequest, Language),
        Prompt, LineSchema, MaxTokens);
      Inc(TotalIn, Answer.InputTokens);
      Inc(TotalOut, Answer.OutputTokens);

      Added := 0;
      if Answer.Status = asOk then
        for Line in ParseLines(Answer.Text) do
        begin
          Known := False;
          for Existing in Lines do
            if SameText(Existing.Text, Line.Text) then
              Known := True;
          if not Known then
          begin
            Lines.Add(Line);
            Inc(Added);
          end;
        end;

      if Added > 0 then
      begin
        SaveLines(FileName, Lines);
        Writeln(Format('%s: +%d (%d) in=%d out=%d', [APack.Id, Added, Lines.Count, Answer.InputTokens,
          Answer.OutputTokens]));
      end
      else
      begin
        Inc(Failures);
        Writeln(Format('%s: FAILED status=%d %s', [APack.Id, Ord(Answer.Status), Answer.Detail]));
        if Answer.Status in [asNoKey, asUnauthorized, asNoCredit] then
          Exit(False);
        Sleep(WaitAfterFailureMs);
      end;
    end;
    if Lines.Count < ATarget then
      Writeln(Format('%s: GAVE UP at %d', [APack.Id, Lines.Count]));
  finally
    Lines.Free;
  end;
end;

var
  Catalog: TCharacterCatalog;
  Key: string;
  Target, I: Integer;
begin
  try
    if ParamCount < 2 then
    begin
      Writeln('usage: MakeLinePacks <characters folder> <lines per character> [en] [id ...]');
      Halt(1);
    end;
    Target := StrToInt(ParamStr(2));
    if SameText(ParamStr(3), 'en') then
    begin
      Language := 'en';
      PackLanguage := 'en'; // the character's English name and sample lines
      FirstId := 4;
    end;
    Key := LoadApiKey;
    if Key = '' then
    begin
      Writeln('no API key');
      Halt(2);
    end;
    Catalog := TCharacterCatalog.Create([ParamStr(1)]);
    try
      for I := 0 to Catalog.Count - 1 do
        if Wanted(Catalog[I].Id) and not Fill(Catalog[I], Key, Target) then
          Break;
    finally
      Catalog.Free;
    end;
    Writeln(Format('TOTAL in=%d out=%d cost=$%.2f', [TotalIn, TotalOut,
      (TotalIn * InputPricePerMTok + TotalOut * OutputPricePerMTok) / 1000000],
      TFormatSettings.Invariant));
  except
    on E: Exception do
    begin
      Writeln(E.ClassName, ': ', E.Message);
      Halt(3);
    end;
  end;
end.
