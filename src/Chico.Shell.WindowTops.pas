unit Chico.Shell.WindowTops;

interface

uses
  Winapi.Windows, System.Types;

type
  /// A visible stretch of another application's window top that a character
  /// can walk along. A window partly covered by others yields several.
  TLedge = record
    Window: HWND;
    Left: Integer;
    Right: Integer;
    Y: Integer;
  end;

/// The ledges on the primary monitor, the frontmost window's first.
/// AMinWidth leaves out stretches too narrow to walk on; AHeadroom leaves
/// out tops so close to the top of the screen (maximized windows above
/// all) that the character would not fit above them.
function QueryLedges(AMinWidth, AHeadroom: Integer): TArray<TLedge>;

/// Where AWindow is seen on screen. False once it is closed, minimized or
/// on another virtual desktop. Much cheaper than QueryLedges.
function QueryWindowBounds(AWindow: HWND; out ABounds: TRect): Boolean;

implementation

uses
  Winapi.DwmApi;

const
  DWMWA_CLOAKED = 14;

type
  TSpan = record
    Left, Right: Integer;
  end;

  TScan = record
    Area: TRect;
    MinWidth: Integer;
    Headroom: Integer;
    Covers: TArray<TRect>; // the windows in front of the current one
    Ledges: TArray<TLedge>;
  end;
  PScan = ^TScan;

/// Takes ALeft..ARight out of the spans, splitting those it falls inside.
function CutSpans(const ASpans: TArray<TSpan>; ALeft, ARight: Integer): TArray<TSpan>;
var
  Span, Part: TSpan;
begin
  Result := nil;
  for Span in ASpans do
  begin
    if (ARight <= Span.Left) or (ALeft >= Span.Right) then
    begin
      Result := Result + [Span];
      Continue;
    end;
    if ALeft > Span.Left then
    begin
      Part.Left := Span.Left;
      Part.Right := ALeft;
      Result := Result + [Part];
    end;
    if ARight < Span.Right then
    begin
      Part.Left := ARight;
      Part.Right := Span.Right;
      Result := Result + [Part];
    end;
  end;
end;

function IsCloaked(AWindow: HWND): Boolean;
var
  Cloaked: DWORD;
begin
  // Suspended Store apps and windows on other virtual desktops count as
  // visible, but are not on screen.
  Cloaked := 0;
  Result := Succeeded(DwmGetWindowAttribute(AWindow, DWMWA_CLOAKED, @Cloaked, SizeOf(Cloaked)))
    and (Cloaked <> 0);
end;

function IsSeeThrough(AWindow: HWND; AExStyle: NativeInt): Boolean;
var
  Key: COLORREF;
  Alpha: Byte;
  Flags: DWORD;
begin
  if AExStyle and WS_EX_LAYERED = 0 then
    Exit(False);
  // Click-through overlays, which often span the whole screen.
  if AExStyle and WS_EX_TRANSPARENT <> 0 then
    Exit(True);
  Result := GetLayeredWindowAttributes(AWindow, Key, Alpha, Flags) and
    (Flags and LWA_ALPHA <> 0) and (Alpha = 0);
end;

function IsDesktop(AWindow: HWND): Boolean;
var
  Name: array[0..63] of Char;
begin
  Result := (GetClassName(AWindow, Name, Length(Name)) > 0) and
    ((lstrcmp(Name, 'Progman') = 0) or (lstrcmp(Name, 'WorkerW') = 0));
end;

/// The window as it is seen: GetWindowRect includes the invisible resize
/// borders on the sides and at the bottom.
function VisibleBounds(AWindow: HWND; out ABounds: TRect): Boolean;
begin
  Result := Succeeded(DwmGetWindowAttribute(AWindow, DWMWA_EXTENDED_FRAME_BOUNDS,
    @ABounds, SizeOf(ABounds))) or GetWindowRect(AWindow, ABounds);
  Result := Result and not ABounds.IsEmpty;
end;

function QueryWindowBounds(AWindow: HWND; out ABounds: TRect): Boolean;
begin
  Result := IsWindowVisible(AWindow) and not IsIconic(AWindow) and not IsCloaked(AWindow) and
    VisibleBounds(AWindow, ABounds);
end;

/// An ordinary application window, not a menu, tooltip or tool palette.
function IsWalkable(AStyle, AExStyle: NativeInt): Boolean;
begin
  Result := ((AStyle and WS_CAPTION = WS_CAPTION) or (AStyle and WS_THICKFRAME <> 0)) and
    (AExStyle and (WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE) = 0);
end;

procedure AddLedges(var AScan: TScan; AWindow: HWND; const ABounds: TRect);
var
  Spans: TArray<TSpan>;
  Span: TSpan;
  Cover: TRect;
  Ledge: TLedge;
begin
  if (ABounds.Top - AScan.Area.Top < AScan.Headroom) or (ABounds.Top >= AScan.Area.Bottom) then
    Exit;

  SetLength(Spans, 1);
  Spans[0].Left := ABounds.Left;
  Spans[0].Right := ABounds.Right;
  // What sticks out of the work area cannot be walked on either.
  Spans := CutSpans(Spans, Low(Integer), AScan.Area.Left);
  Spans := CutSpans(Spans, AScan.Area.Right, High(Integer));
  for Cover in AScan.Covers do
    if (Cover.Top <= ABounds.Top) and (Cover.Bottom > ABounds.Top) then
      Spans := CutSpans(Spans, Cover.Left, Cover.Right);

  for Span in Spans do
    if Span.Right - Span.Left >= AScan.MinWidth then
    begin
      Ledge.Window := AWindow;
      Ledge.Left := Span.Left;
      Ledge.Right := Span.Right;
      Ledge.Y := ABounds.Top;
      AScan.Ledges := AScan.Ledges + [Ledge];
    end;
end;

function ScanWindow(AWindow: HWND; AParam: LPARAM): BOOL; stdcall;
var
  Scan: PScan;
  ProcessId: DWORD;
  Style, ExStyle: NativeInt;
  Bounds: TRect;
begin
  Result := True;
  Scan := PScan(AParam);
  if not IsWindowVisible(AWindow) or IsIconic(AWindow) then
    Exit;
  // The characters themselves, their bubbles and Chico's own dialogs.
  GetWindowThreadProcessId(AWindow, ProcessId);
  if ProcessId = GetCurrentProcessId then
    Exit;

  Style := GetWindowLongPtr(AWindow, GWL_STYLE);
  ExStyle := GetWindowLongPtr(AWindow, GWL_EXSTYLE);
  if IsSeeThrough(AWindow, ExStyle) or IsCloaked(AWindow) or IsDesktop(AWindow) or
    not VisibleBounds(AWindow, Bounds) then
    Exit;

  if IsWalkable(Style, ExStyle) then
    AddLedges(Scan^, AWindow, Bounds);
  Scan^.Covers := Scan^.Covers + [Bounds];
end;

function QueryLedges(AMinWidth, AHeadroom: Integer): TArray<TLedge>;
var
  Scan: TScan;
begin
  Scan := Default(TScan);
  SystemParametersInfo(SPI_GETWORKAREA, 0, @Scan.Area, 0);
  Scan.MinWidth := AMinWidth;
  Scan.Headroom := AHeadroom;
  // Goes from the front to the back, so whatever may cover a window has
  // been seen before it.
  EnumWindows(@ScanWindow, LPARAM(@Scan));
  Result := Scan.Ledges;
end;

end.
