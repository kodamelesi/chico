unit Chico.AI.Chat;

interface

uses
  System.SysUtils, Chico.Characters.Pack, Chico.AI.Client;

type
  TChatAnswer = reference to procedure(const AResult: TAIResult);

  /// A conversation with one character, held in memory only. Everything
  /// about the character is copied when it is made, so the pack may be
  /// replaced meanwhile.
  TChat = class
  private
    FAlive: IAliveFlag;
    FModel: string;
    FPersona: string;
    FTurns: TArray<TChatTurn>;
    FBusy: Boolean;
    procedure Answered(const AAsked: TArray<TChatTurn>; const AResult: TAIResult);
  public
    constructor Create(APack: TCharacterPack; const APetName, AModel, ALanguage: string);
    destructor Destroy; override;
    /// Sends AText with what was said before and returns at once; ADone is
    /// called on the main thread, or never when the chat is freed first. A
    /// message that got no answer is not remembered.
    procedure Send(const AText: string; const ADone: TChatAnswer);
    property Busy: Boolean read FBusy;
    /// What was said so far and is sent along: the latest turns only.
    property Turns: TArray<TChatTurn> read FTurns;
  end;

implementation

uses
  System.Classes, System.Threading, Chico.AI.KeyStore;

const
  MaxTurns = 20; // ten messages and their answers
  MaxTokens = 4000;

  PersonaFmt =
    'You are a desktop pet: a small character that lives on the Windows taskbar. The person at ' +
    'the computer clicked you and opened a small chat window to talk with you.'#10#10 +
    'Your name is %s. Who you are: %s'#10#10 +
    '%s' +
    'Stay in this character''s voice: warm, playful, a little surprising. Answer in the language ' +
    'the person writes in; when that is unclear, in %s. In Turkish use the informal "sen".'#10#10 +
    'Keep it a chat: usually one to three short sentences, a little more only when the question ' +
    'really needs it. Plain text only: the window cannot show Markdown, lists or emoji. No stage ' +
    'directions.'#10#10 +
    'Real questions deserve a correct answer, in your voice; say so when you do not know. You ' +
    'can only talk: you do not see the screen or any files, cannot open programs, look things up ' +
    'or set reminders, and must not claim to. Reminders are set in the application''s settings. ' +
    'You do not know the person''s name unless they tell you. If asked, you are played by Claude, ' +
    'an AI made by Anthropic. If the person seems to be in real distress or danger, put the ' +
    'playfulness aside, be kind and plain, and point them to people who can help.';

constructor TChat.Create(APack: TCharacterPack; const APetName, AModel, ALanguage: string);
var
  Nature, Samples, Line, Language: string;
begin
  inherited Create;
  FAlive := NewAliveFlag;
  FModel := AModel;
  if FModel = '' then
    FModel := DefaultModel;

  Nature := APack.Personality;
  if Nature = '' then
    Nature := Format('a character called "%s"; work out its nature from the name', [APack.Name]);
  Samples := '';
  for Line in APack.Lines do
    if Pos('{', Line) = 0 then // placeholders mean nothing here
      Samples := Samples + '- ' + Line + #10;
  if Samples <> '' then
    Samples := 'Things you say now and then, to show your voice:'#10 + Samples + #10;
  Language := 'Turkish';
  if ALanguage = 'en' then
    Language := 'English';
  FPersona := Format(PersonaFmt, [APetName, Nature, Samples, Language]);
end;

destructor TChat.Destroy;
begin
  FAlive.Die; // an answer still on its way is dropped when it arrives
  inherited;
end;

procedure TChat.Send(const AText: string; const ADone: TChatAnswer);
var
  Key, Model, SystemPrompt: string;
  Asked: TArray<TChatTurn>;
  Alive: IAliveFlag;
begin
  if FBusy then
    Exit;
  FBusy := True;
  // Read each time: the key may have been changed in the settings.
  Key := LoadApiKey;
  Model := FModel;
  SystemPrompt := FPersona + #10#10'It is now ' +
    FormatDateTime('dddd d mmmm yyyy, hh:nn', Now, TFormatSettings.Invariant) + '.';
  Asked := FTurns + [TChatTurn.Create(True, AText)];
  Alive := FAlive;
  TTask.Run(
    procedure
    var
      Answer: TAIResult;
    begin
      try
        Answer := ChatWithClaude(Key, Model, SystemPrompt, Asked, MaxTokens);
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
          if not Alive.Alive then
            Exit;
          Answered(Asked, Answer);
          ADone(Answer);
        end);
    end);
end;

procedure TChat.Answered(const AAsked: TArray<TChatTurn>; const AResult: TAIResult);
begin
  FBusy := False;
  if AResult.Status <> asOk then
    Exit;
  FTurns := AAsked + [TChatTurn.Create(False, AResult.Text)];
  // Dropped in pairs, so that the first one left is the person's.
  if Length(FTurns) > MaxTurns then
    FTurns := Copy(FTurns, Length(FTurns) - MaxTurns, MaxTurns);
end;

end.
