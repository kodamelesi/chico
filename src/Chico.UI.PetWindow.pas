unit Chico.UI.PetWindow;

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, System.Types,
  Vcl.Controls, Vcl.Forms,
  Chico.UI.LayeredForm;

type
  TScreenPointEvent = procedure(const AScreenPos: TPoint) of object;
  THoverEvent = procedure(AHovering: Boolean) of object;

  /// The character's window. It only turns mouse and system messages into
  /// events; what is drawn and where is decided by the controller.
  TPetWindow = class(TLayeredForm)
  private
    FPressed: Boolean;
    FDragging: Boolean;
    FTracking: Boolean;
    FHovering: Boolean;
    FPressPos: TPoint;
    FOnDragBegin: TScreenPointEvent;
    FOnDragMove: TScreenPointEvent;
    FOnDragEnd: TNotifyEvent;
    FOnHover: THoverEvent;
    FOnTap: TNotifyEvent;
    FOnContextMenu: TScreenPointEvent;
    FOnEnvironmentChanged: TNotifyEvent;
    procedure EndDrag;
    procedure SetHovering(AValue: Boolean);
    procedure WMMouseHover(var Message: TMessage); message WM_MOUSEHOVER;
    procedure WMMouseLeave(var Message: TMessage); message WM_MOUSELEAVE;
    procedure WMCaptureChanged(var Message: TMessage); message WM_CAPTURECHANGED;
    procedure WMLButtonUp(var Message: TWMLButtonUp); message WM_LBUTTONUP;
  protected
    procedure WndProc(var Message: TMessage); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// The left button went down on the character and the mouse then moved
    /// far enough to count as a drag. The point is where it was pressed.
    property OnDragBegin: TScreenPointEvent read FOnDragBegin write FOnDragBegin;
    property OnDragMove: TScreenPointEvent read FOnDragMove write FOnDragMove;
    property OnDragEnd: TNotifyEvent read FOnDragEnd write FOnDragEnd;
    /// The mouse came to rest on the character, or left it.
    property OnHover: THoverEvent read FOnHover write FOnHover;
    /// The left button was pressed and let go without a drag in between.
    property OnTap: TNotifyEvent read FOnTap write FOnTap;
    property OnContextMenu: TScreenPointEvent read FOnContextMenu write FOnContextMenu;
    /// The taskbar, the resolution or the display scale may have changed.
    property OnEnvironmentChanged: TNotifyEvent read FOnEnvironmentChanged write FOnEnvironmentChanged;
  end;

var
  PetWindow: TPetWindow;

implementation

uses
  Chico.Shell.Taskbar;

const
  DragThreshold = 4;

constructor TPetWindow.Create(AOwner: TComponent);
begin
  inherited;
  Cursor := crHandPoint;
end;

procedure TPetWindow.WndProc(var Message: TMessage);
begin
  if (Message.Msg = WM_SETTINGCHANGE) or (Message.Msg = WM_DISPLAYCHANGE) or
    (Message.Msg = WM_DPICHANGED) or (Message.Msg = TaskbarCreatedMessage) then
    if Assigned(FOnEnvironmentChanged) then
      FOnEnvironmentChanged(Self);
  inherited;
end;

procedure TPetWindow.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button = mbLeft then
  begin
    FPressed := True;
    FPressPos := ClientToScreen(Point(X, Y));
    MouseCapture := True;
  end;
end;

procedure TPetWindow.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  ScreenPos: TPoint;
  Track: TTrackMouseEvent;
begin
  inherited;
  ScreenPos := ClientToScreen(Point(X, Y));

  if FPressed and not FDragging and
    ((Abs(ScreenPos.X - FPressPos.X) > DragThreshold) or (Abs(ScreenPos.Y - FPressPos.Y) > DragThreshold)) then
  begin
    FDragging := True;
    SetHovering(False);
    if Assigned(FOnDragBegin) then
      FOnDragBegin(FPressPos);
  end;

  if FDragging then
  begin
    if Assigned(FOnDragMove) then
      FOnDragMove(ScreenPos);
  end
  else if not FTracking then
  begin
    Track.cbSize := SizeOf(Track);
    Track.dwFlags := TME_HOVER or TME_LEAVE;
    Track.hwndTrack := Handle;
    Track.dwHoverTime := HOVER_DEFAULT;
    FTracking := TrackMouseEvent(Track);
  end;
end;

procedure TPetWindow.WMLButtonUp(var Message: TWMLButtonUp);
var
  Tapped: Boolean;
begin
  // Decided before the button is handled: letting go of the mouse capture
  // clears FPressed on the way.
  Tapped := FPressed and not FDragging;
  inherited;
  if Tapped and Assigned(FOnTap) then
    FOnTap(Self);
end;

procedure TPetWindow.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  case Button of
    mbLeft:
      begin
        FPressed := False;
        MouseCapture := False;
        EndDrag;
      end;
    mbRight:
      if not FDragging and Assigned(FOnContextMenu) then
        FOnContextMenu(ClientToScreen(Point(X, Y)));
  end;
end;

procedure TPetWindow.EndDrag;
begin
  if not FDragging then
    Exit;
  FDragging := False;
  if Assigned(FOnDragEnd) then
    FOnDragEnd(Self);
end;

procedure TPetWindow.SetHovering(AValue: Boolean);
begin
  if FHovering = AValue then
    Exit;
  FHovering := AValue;
  if Assigned(FOnHover) then
    FOnHover(AValue);
end;

procedure TPetWindow.WMMouseHover(var Message: TMessage);
begin
  inherited;
  if not FDragging then
    SetHovering(True);
end;

procedure TPetWindow.WMMouseLeave(var Message: TMessage);
begin
  inherited;
  FTracking := False;
  SetHovering(False);
end;

procedure TPetWindow.WMCaptureChanged(var Message: TMessage);
begin
  inherited;
  // Capture was taken away (Alt+Tab, a system dialog): the drag is over.
  if HWND(Message.LParam) <> Handle then
  begin
    FPressed := False;
    EndDrag;
  end;
end;

end.
