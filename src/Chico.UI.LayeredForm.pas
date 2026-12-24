unit Chico.UI.LayeredForm;

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, System.Types,
  Vcl.Controls, Vcl.Forms,
  Chico.Graphics.LayeredSurface;

type
  /// Borderless window whose whole content is a per-pixel transparent
  /// bitmap. It stays on top, is absent from the taskbar and Alt+Tab, and
  /// never takes focus. Shown and hidden with its own methods, not Visible.
  TLayeredForm = class(TForm)
  private
    FShowing: Boolean;
    FClickThrough: Boolean;
    FOnHandleRecreated: TNotifyEvent;
    procedure WMMouseActivate(var Message: TWMMouseActivate); message WM_MOUSEACTIVATE;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure PresentSurface(ASurface: TLayeredSurface; const ASource: TRect; const APosition: TPoint);
    procedure ShowNoActivate;
    procedure HideWindow;
    /// Puts the window back above other topmost windows, such as the
    /// taskbar after it has been clicked.
    procedure BringToTop;
    /// When set before the window is created, even the opaque pixels let
    /// the mouse through.
    property ClickThrough: Boolean read FClickThrough write FClickThrough;
    property IsShowing: Boolean read FShowing;
    /// The window lost its bitmap because the VCL recreated its handle.
    property OnHandleRecreated: TNotifyEvent read FOnHandleRecreated write FOnHandleRecreated;
  end;

implementation

constructor TLayeredForm.Create(AOwner: TComponent);
begin
  // There is no DFM for these forms, so skip the resource lookup.
  CreateNew(AOwner);
  BorderStyle := bsNone;
  Scaled := False;
end;

procedure TLayeredForm.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := WS_POPUP;
  Params.ExStyle := WS_EX_LAYERED or WS_EX_TOOLWINDOW or WS_EX_NOACTIVATE or WS_EX_TOPMOST;
  if FClickThrough then
    Params.ExStyle := Params.ExStyle or WS_EX_TRANSPARENT;
end;

procedure TLayeredForm.CreateWnd;
begin
  inherited;
  // The VCL strips WS_EX_LAYERED from any form whose AlphaBlend is False.
  // AlphaBlend itself cannot be used: it calls SetLayeredWindowAttributes,
  // which rules out per-pixel alpha through UpdateLayeredWindow.
  SetWindowLong(Handle, GWL_EXSTYLE, GetWindowLong(Handle, GWL_EXSTYLE) or WS_EX_LAYERED);
  if Assigned(FOnHandleRecreated) then
    FOnHandleRecreated(Self);
end;

procedure TLayeredForm.PresentSurface(ASurface: TLayeredSurface; const ASource: TRect;
  const APosition: TPoint);
begin
  ASurface.Present(Handle, APosition, ASource);
end;

procedure TLayeredForm.ShowNoActivate;
begin
  ShowWindow(Handle, SW_SHOWNOACTIVATE);
  FShowing := True;
end;

procedure TLayeredForm.HideWindow;
begin
  if HandleAllocated then
    ShowWindow(Handle, SW_HIDE);
  FShowing := False;
end;

procedure TLayeredForm.BringToTop;
begin
  if FShowing then
    SetWindowPos(Handle, HWND_TOPMOST, 0, 0, 0, 0,
      SWP_NOMOVE or SWP_NOSIZE or SWP_NOACTIVATE or SWP_NOOWNERZORDER);
end;

procedure TLayeredForm.WMMouseActivate(var Message: TWMMouseActivate);
begin
  Message.Result := MA_NOACTIVATE;
end;

end.
