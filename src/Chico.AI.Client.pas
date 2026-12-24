unit Chico.AI.Client;

// One blocking request to the Claude Messages API over plain HTTPS (there
// is no Anthropic SDK for Delphi). Always call it from a background thread.

interface

type
  TAIStatus = (
    asOk,
    asNoKey,
    asUnauthorized, // the key was rejected
    asNoCredit,     // the key's organisation has no credit to spend
    asRateLimited,
    asNetwork,      // no connection, or it timed out
    asRefused,      // the model declined the request
    asBadResponse,  // cut short, or not the shape that was asked for
    asServer);      // any other error answer

  TAIResult = record
    Status: TAIStatus;
    /// The model's answer when Status is asOk.
    Text: string;
    /// For a log or a developer; not shown to the user as is.
    Detail: string;
    InputTokens: Integer;
    OutputTokens: Integer;
  end;

  /// Lets work that finishes on a background thread find out that whoever
  /// asked for it is gone. The asker holds one and clears Alive when freed.
  IAliveFlag = interface
    function Alive: Boolean;
    procedure Die;
  end;

function NewAliveFlag: IAliveFlag;

const
  DefaultModel = 'claude-opus-5-6';

/// ASystem may be empty. With ASchema (a JSON Schema as text) the answer is
/// JSON of that shape; without it, free text.
function AskClaude(const AKey, AModel, ASystem, AUser, ASchema: string; AMaxTokens: Integer): TAIResult;

implementation

uses
  System.SysUtils, System.Classes, System.JSON, System.Generics.Collections, System.Net.HttpClient,
  System.Net.URLClient;

const
  Endpoint = 'https://api.anthropic.com/v1/messages';
  ApiVersion = '2026-10-21';
  // Lets the API hand a declined request to another model by itself.
  FallbackBeta = 'server-side-fallback-2026-07-01';
  ConnectTimeoutMs = 10000;
  ResponseTimeoutMs = 90000;

type
  TAliveFlag = class(TInterfacedObject, IAliveFlag)
  private
    FAlive: Boolean;
  public
    constructor Create;
    function Alive: Boolean;
    procedure Die;
  end;

constructor TAliveFlag.Create;
begin
  inherited;
  FAlive := True;
end;

function TAliveFlag.Alive: Boolean;
begin
  Result := FAlive;
end;

procedure TAliveFlag.Die;
begin
  FAlive := False;
end;

function NewAliveFlag: IAliveFlag;
begin
  Result := TAliveFlag.Create;
end;

function BuildBody(const AModel, ASystem, AUser, ASchema: string; AMaxTokens: Integer): string;
var
  Body, Message, OutputConfig, Format: TJSONObject;
  Messages: TJSONArray;
  Schema: TJSONValue;
begin
  Body := TJSONObject.Create;
  try
    Body.AddPair('model', AModel);
    Body.AddPair('max_tokens', TJSONNumber.Create(AMaxTokens));
    Body.AddPair('fallbacks', 'default');
    if ASystem <> '' then
      Body.AddPair('system', ASystem);

    // These are one-line remarks, not problems to think hard about.
    OutputConfig := TJSONObject.Create;
    Body.AddPair('output_config', OutputConfig);
    OutputConfig.AddPair('effort', 'low');
    if ASchema <> '' then
    begin
      Schema := TJSONObject.ParseJSONValue(ASchema);
      if Schema = nil then
        raise EArgumentException.Create('the schema is not valid JSON');
      Format := TJSONObject.Create;
      OutputConfig.AddPair('format', Format);
      Format.AddPair('type', 'json_schema');
      Format.AddPair('schema', Schema);
    end;

    Messages := TJSONArray.Create;
    Body.AddPair('messages', Messages);
    Message := TJSONObject.Create;
    Messages.AddElement(Message);
    Message.AddPair('role', 'user');
    Message.AddPair('content', AUser);

    Result := Body.ToJSON;
  finally
    Body.Free;
  end;
end;

/// The text of the last "text" block; thinking blocks come before it.
function LastText(AResponse: TJSONObject): string;
var
  Content: TJSONArray;
  I: Integer;
  Block: TJSONObject;
begin
  Result := '';
  if not AResponse.TryGetValue<TJSONArray>('content', Content) then
    Exit;
  for I := Content.Count - 1 downto 0 do
    if (Content.Items[I] is TJSONObject) then
    begin
      Block := TJSONObject(Content.Items[I]);
      if Block.GetValue<string>('type', '') = 'text' then
        Exit(Block.GetValue<string>('text', ''));
    end;
end;

function ErrorMessage(const ABody: string): string;
var
  Json: TJSONValue;
begin
  Result := Copy(ABody, 1, 300);
  Json := TJSONObject.ParseJSONValue(ABody);
  try
    if Json is TJSONObject then
      Result := TJSONObject(Json).GetValue<string>('error.message', Result);
  finally
    Json.Free;
  end;
end;

function AskClaude(const AKey, AModel, ASystem, AUser, ASchema: string; AMaxTokens: Integer): TAIResult;
var
  Client: THTTPClient;
  Request: TStringStream;
  Response: IHTTPResponse;
  Body, StopReason: string;
  Json: TJSONValue;
  Root, Usage: TJSONObject;
begin
  Result := Default(TAIResult);
  if Trim(AKey) = '' then
  begin
    Result.Status := asNoKey;
    Exit;
  end;

  Client := THTTPClient.Create;
  Request := TStringStream.Create(BuildBody(AModel, ASystem, AUser, ASchema, AMaxTokens), TEncoding.UTF8);
  try
    Client.ConnectionTimeout := ConnectTimeoutMs;
    Client.ResponseTimeout := ResponseTimeoutMs;
    try
      Response := Client.Post(Endpoint, Request, nil, [
        TNetHeader.Create('content-type', 'application/json'),
        TNetHeader.Create('x-api-key', Trim(AKey)),
        TNetHeader.Create('anthropic-version', ApiVersion),
        TNetHeader.Create('anthropic-beta', FallbackBeta)]);
      Body := Response.ContentAsString(TEncoding.UTF8);
    except
      on E: Exception do
      begin
        Result.Status := asNetwork;
        Result.Detail := E.Message;
        Exit;
      end;
    end;
  finally
    Request.Free;
    Client.Free;
  end;

  if Response.StatusCode <> 200 then
  begin
    Result.Detail := Format('%d: %s', [Response.StatusCode, ErrorMessage(Body)]);
    case Response.StatusCode of
      401, 403: Result.Status := asUnauthorized;
      429: Result.Status := asRateLimited;
    else
      if Result.Detail.ToLower.Contains('credit balance') then
        Result.Status := asNoCredit
      else
        Result.Status := asServer;
    end;
    Exit;
  end;

  Json := TJSONObject.ParseJSONValue(Body);
  try
    if not (Json is TJSONObject) then
    begin
      Result.Status := asBadResponse;
      Result.Detail := 'the answer is not JSON';
      Exit;
    end;
    Root := TJSONObject(Json);
    if Root.TryGetValue<TJSONObject>('usage', Usage) then
    begin
      Result.InputTokens := Usage.GetValue<Integer>('input_tokens', 0);
      Result.OutputTokens := Usage.GetValue<Integer>('output_tokens', 0);
    end;

    // Only a turn the model ended by itself is complete and of the shape
    // asked for; anything else is thrown away.
    StopReason := Root.GetValue<string>('stop_reason', '');
    if StopReason = 'refusal' then
      Result.Status := asRefused
    else if StopReason <> 'end_turn' then
      Result.Status := asBadResponse
    else
    begin
      Result.Text := LastText(Root);
      if Result.Text = '' then
        Result.Status := asBadResponse
      else
        Result.Status := asOk;
    end;
    if Result.Status <> asOk then
      Result.Detail := 'stop_reason: ' + StopReason;
  finally
    Json.Free;
  end;
end;

end.
