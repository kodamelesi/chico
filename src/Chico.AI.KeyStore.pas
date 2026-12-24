unit Chico.AI.KeyStore;

// The user's Claude API key, kept in %APPDATA%\Chico\api.key encrypted
// with Windows DPAPI: only the same Windows user on the same machine can
// read it back. It is never written to settings.ini or to any log.
//
// Without a stored key, the CHICO_API_KEY environment variable is used.

interface

function HasApiKey: Boolean;
/// Empty when there is no key or it cannot be decrypted.
function LoadApiKey: string;
/// An empty key deletes the stored one.
procedure SaveApiKey(const AKey: string);

implementation

uses
  Winapi.Windows, System.SysUtils, System.Classes, System.IOUtils, System.Win.Registry;

type
  TDataBlob = record
    Size: DWORD;
    Data: PByte;
  end;

function CryptProtectData(const ADataIn: TDataBlob; ADescription: PWideChar; AEntropy, AReserved,
  APrompt: Pointer; AFlags: DWORD; out ADataOut: TDataBlob): BOOL; stdcall;
  external 'crypt32.dll' name 'CryptProtectData';
function CryptUnprotectData(const ADataIn: TDataBlob; ADescription, AEntropy, AReserved,
  APrompt: Pointer; AFlags: DWORD; out ADataOut: TDataBlob): BOOL; stdcall;
  external 'crypt32.dll' name 'CryptUnprotectData';

const
  CRYPTPROTECT_UI_FORBIDDEN = 1;

function KeyFile: string;
begin
  Result := TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Chico\api.key');
end;

function KeyFromEnvironment: string;
const
  VariableName = 'CHICO_API_KEY';
var
  Registry: TRegistry;
begin
  Result := Trim(GetEnvironmentVariable(VariableName));
  if Result <> '' then
    Exit;
  // A variable set after this process's parent started is not in the
  // process environment yet; the user's own variables are read directly.
  Registry := TRegistry.Create(KEY_READ);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if Registry.OpenKeyReadOnly('Environment') and Registry.ValueExists(VariableName) then
      Result := Trim(Registry.ReadString(VariableName));
  finally
    Registry.Free;
  end;
end;

function HasApiKey: Boolean;
begin
  Result := FileExists(KeyFile) or (KeyFromEnvironment <> '');
end;

function LoadApiKey: string;
var
  Stored: TBytes;
  Input, Output: TDataBlob;
  Plain: TBytes;
begin
  Result := '';
  if not FileExists(KeyFile) then
    Exit(KeyFromEnvironment);
  try
    Stored := TFile.ReadAllBytes(KeyFile);
  except
    Exit;
  end;
  if Length(Stored) = 0 then
    Exit;
  Input.Size := Length(Stored);
  Input.Data := @Stored[0];
  if not CryptUnprotectData(Input, nil, nil, nil, nil, CRYPTPROTECT_UI_FORBIDDEN, Output) then
    Exit;
  try
    SetLength(Plain, Output.Size);
    if Output.Size > 0 then
      Move(Output.Data^, Plain[0], Output.Size);
    Result := TEncoding.UTF8.GetString(Plain);
  finally
    LocalFree(HLOCAL(Output.Data));
  end;
end;

procedure SaveApiKey(const AKey: string);
var
  Plain, Stored: TBytes;
  Input, Output: TDataBlob;
begin
  if Trim(AKey) = '' then
  begin
    System.SysUtils.DeleteFile(KeyFile);
    Exit;
  end;
  Plain := TEncoding.UTF8.GetBytes(Trim(AKey));
  Input.Size := Length(Plain);
  Input.Data := @Plain[0];
  if not CryptProtectData(Input, nil, nil, nil, nil, CRYPTPROTECT_UI_FORBIDDEN, Output) then
    RaiseLastOSError;
  try
    SetLength(Stored, Output.Size);
    Move(Output.Data^, Stored[0], Output.Size);
  finally
    LocalFree(HLOCAL(Output.Data));
  end;
  ForceDirectories(ExtractFileDir(KeyFile));
  TFile.WriteAllBytes(KeyFile, Stored);
end;

end.
