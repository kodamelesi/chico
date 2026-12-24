unit Chico.Shell.Autostart;

interface

/// Whether this executable is registered to start with Windows for the
/// current user.
function IsAutostartEnabled: Boolean;
procedure SetAutostart(AEnabled: Boolean);

implementation

uses
  Winapi.Windows, System.SysUtils, System.Win.Registry;

const
  RunKey = 'Software\Microsoft\Windows\CurrentVersion\Run';
  ValueName = 'Chico';

function Command: string;
begin
  Result := '"' + ParamStr(0) + '"';
end;

function IsAutostartEnabled: Boolean;
var
  Registry: TRegistry;
begin
  Registry := TRegistry.Create(KEY_READ);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    Result := Registry.OpenKeyReadOnly(RunKey) and Registry.ValueExists(ValueName) and
      SameText(Registry.ReadString(ValueName), Command);
  finally
    Registry.Free;
  end;
end;

procedure SetAutostart(AEnabled: Boolean);
var
  Registry: TRegistry;
begin
  Registry := TRegistry.Create(KEY_READ or KEY_WRITE);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if not Registry.OpenKey(RunKey, True) then
      Exit;
    if AEnabled then
      Registry.WriteString(ValueName, Command)
    else if Registry.ValueExists(ValueName) then
      Registry.DeleteValue(ValueName);
  finally
    Registry.Free;
  end;
end;

end.
