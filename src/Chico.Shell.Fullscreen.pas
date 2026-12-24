unit Chico.Shell.Fullscreen;

interface

/// True while the character should stay out of the way: a full-screen
/// application, a game or a presentation is running, or the session is
/// locked or showing the screen saver.
function UserIsBusyOrAway: Boolean;

/// Seconds since the last keyboard or mouse input.
function IdleSeconds: Cardinal;

implementation

uses
  Winapi.Windows;

const
  QUNS_NOT_PRESENT = 1;
  QUNS_BUSY = 2;
  QUNS_RUNNING_D3D_FULL_SCREEN = 3;
  QUNS_PRESENTATION_MODE = 4;

function SHQueryUserNotificationState(out AState: Integer): HRESULT; stdcall;
  external 'shell32.dll';

function UserIsBusyOrAway: Boolean;
var
  State: Integer;
begin
  Result := Succeeded(SHQueryUserNotificationState(State)) and
    (State in [QUNS_NOT_PRESENT, QUNS_BUSY, QUNS_RUNNING_D3D_FULL_SCREEN, QUNS_PRESENTATION_MODE]);
end;

function IdleSeconds: Cardinal;
var
  Info: TLastInputInfo;
begin
  Info.cbSize := SizeOf(Info);
  if GetLastInputInfo(Info) then
    Result := (GetTickCount - Info.dwTime) div 1000
  else
    Result := 0;
end;

end.
