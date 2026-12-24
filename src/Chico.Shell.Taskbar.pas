unit Chico.Shell.Taskbar;

interface

uses
  Winapi.Windows;

type
  /// The line on the primary monitor that the character walks along.
  TGround = record
    Left: Integer;
    Right: Integer;
    Y: Integer;
    Dpi: Integer;
    class operator Equal(const A, B: TGround): Boolean;
    class operator NotEqual(const A, B: TGround): Boolean;
  end;

/// The bottom edge of the primary monitor's work area. With the taskbar at
/// the bottom that is the taskbar's top edge; with an auto-hiding taskbar,
/// or one docked to another side, it is the bottom of the screen.
function QueryGround: TGround;

/// Message Explorer broadcasts after it restarts and rebuilds the taskbar.
function TaskbarCreatedMessage: UINT;

implementation

uses
  Winapi.MultiMon;

function GetDpiForMonitor(AMonitor: HMONITOR; ADpiType: Integer;
  out ADpiX, ADpiY: UINT): HRESULT; stdcall; external 'shcore.dll';

const
  MDT_EFFECTIVE_DPI = 0;

var
  TaskbarCreated: UINT;

class operator TGround.Equal(const A, B: TGround): Boolean;
begin
  Result := (A.Left = B.Left) and (A.Right = B.Right) and (A.Y = B.Y) and (A.Dpi = B.Dpi);
end;

class operator TGround.NotEqual(const A, B: TGround): Boolean;
begin
  Result := not (A = B);
end;

function QueryGround: TGround;
var
  Area: TRect;
  Corner: TPoint;
  DpiX, DpiY: UINT;
begin
  SystemParametersInfo(SPI_GETWORKAREA, 0, @Area, 0);
  Result.Left := Area.Left;
  Result.Right := Area.Right;
  Result.Y := Area.Bottom;

  Corner := Area.TopLeft;
  if Succeeded(GetDpiForMonitor(MonitorFromPoint(Corner, MONITOR_DEFAULTTOPRIMARY),
    MDT_EFFECTIVE_DPI, DpiX, DpiY)) then
    Result.Dpi := DpiX
  else
    Result.Dpi := 96;
end;

function TaskbarCreatedMessage: UINT;
begin
  if TaskbarCreated = 0 then
    TaskbarCreated := RegisterWindowMessage('TaskbarCreated');
  Result := TaskbarCreated;
end;

end.
