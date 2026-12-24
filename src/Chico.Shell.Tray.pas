unit Chico.Shell.Tray;

interface

uses
  Winapi.Windows, System.Classes, System.Types, Vcl.Controls, Vcl.ExtCtrls;

type
  TTrayClickEvent = procedure(const AScreenPos: TPoint) of object;

  /// The notification-area icon. Clicking it with either button asks the
  /// application to open its panel.
  TTray = class
  private
    FIcon: TTrayIcon;
    FOnClick: TTrayClickEvent;
    procedure IconMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
  public
    constructor Create;
    destructor Destroy; override;
    /// Takes ownership of AIcon.
    procedure SetIcon(AIcon: HICON; const AHint: string);
    property OnClick: TTrayClickEvent read FOnClick write FOnClick;
  end;

implementation

uses
  Chico.App.Strings;

constructor TTray.Create;
begin
  inherited;
  FIcon := TTrayIcon.Create(nil);
  FIcon.Hint := SAppName;
  FIcon.OnMouseUp := IconMouseUp;
end;

destructor TTray.Destroy;
begin
  FIcon.Free;
  inherited;
end;

procedure TTray.SetIcon(AIcon: HICON; const AHint: string);
begin
  FIcon.Hint := AHint;
  if AIcon <> 0 then
    FIcon.Icon.Handle := AIcon;
  FIcon.Visible := True;
end;

procedure TTray.IconMouseUp(Sender: TObject; Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Cursor: TPoint;
begin
  if (Button in [mbLeft, mbRight]) and Assigned(FOnClick) and GetCursorPos(Cursor) then
    FOnClick(Cursor);
end;

end.
