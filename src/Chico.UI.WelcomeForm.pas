unit Chico.UI.WelcomeForm;

interface

uses
  Winapi.Windows, System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Winapi.GDIPOBJ, Chico.UI.Theme, Chico.UI.Controls;

type
  /// Shown once, the first time the application runs: the character
  /// introduces itself, asks what to call the user and offers to be renamed.
  TWelcomeWindow = class(TForm)
  private
    FTheme: TTheme;
    FUserName: TChicoEdit;
    FPetName: TChicoEdit;
    FAccepted: Boolean;
    FOnDone: TNotifyEvent;
    function AddLabel(const ACaption: string; ATop, AHeight: Integer; ABold: Boolean): TLabel;
    procedure StartClick(Sender: TObject);
    function GetUserName: string;
    function GetPetName: string;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoShow; override;
    procedure DoClose(var Action: TCloseAction); override;
  public
    /// APicture is not owned and must outlive the window; it may be nil.
    constructor CreateWindow(const APetName: string; APicture: TGPBitmap);
    /// False when the window was closed without pressing the button.
    property Accepted: Boolean read FAccepted;
    property UserName: string read GetUserName;
    property PetName: string read GetPetName;
    /// Fired when the window closes, however that happens.
    property OnDone: TNotifyEvent read FOnDone write FOnDone;
  end;

implementation

uses
  System.SysUtils, Vcl.Graphics, Chico.App.Strings;

const
  Pad = 24;
  InnerWidth = 300;
  PictureSize = 96;
  FieldHeight = 38;
  MaxNameLength = 24;

constructor TWelcomeWindow.CreateWindow(const APetName: string; APicture: TGPBitmap);
var
  Y: Integer;
  Picture: TChicoAvatar;
  Start: TChicoButton;

  procedure Place(AControl: TControl; ALeft, ATop, AWidth, AHeight: Integer);
  begin
    AControl.Parent := Self;
    AControl.SetBounds(UiPx(ALeft), UiPx(ATop), UiPx(AWidth), UiPx(AHeight));
  end;

begin
  CreateNew(nil);
  FTheme := CurrentTheme;
  Scaled := False;
  BorderStyle := bsSingle;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;
  KeyPreview := True;
  Caption := SWelcomeTitle;
  Color := ToVclColor(FTheme.Window);
  Font.Name := 'Segoe UI';
  Font.Size := 9;

  Y := Pad - 4;
  Picture := TChicoAvatar.Create(Self);
  Picture.Image := APicture;
  Picture.Cursor := crDefault;
  Place(Picture, Pad + (InnerWidth - PictureSize) div 2, Y, PictureSize, PictureSize);
  Inc(Y, PictureSize + 14);

  AddLabel(Format(SWelcomeHelloFmt, [APetName]), Y, 26, True).Alignment := taCenter;
  Inc(Y, 30);
  AddLabel(SWelcomeAsk, Y, 20, False).Alignment := taCenter;
  Inc(Y, 28);
  FUserName := TChicoEdit.Create(Self);
  FUserName.MaxLength := MaxNameLength;
  Place(FUserName, Pad, Y, InnerWidth, FieldHeight);
  Inc(Y, FieldHeight + 18);

  AddLabel(SWelcomePetName, Y, 20, False);
  Inc(Y, 24);
  FPetName := TChicoEdit.Create(Self);
  FPetName.MaxLength := MaxNameLength;
  FPetName.Text := APetName;
  Place(FPetName, Pad, Y, InnerWidth, FieldHeight);
  Inc(Y, FieldHeight + 22);

  Start := TChicoButton.Create(Self);
  Start.Caption := SWelcomeStart;
  Start.Accent := True;
  Start.OnClick := StartClick;
  Place(Start, Pad, Y, InnerWidth, FieldHeight);
  Inc(Y, FieldHeight);

  ClientWidth := UiPx(InnerWidth + 2 * Pad);
  ClientHeight := UiPx(Y + Pad);
end;

procedure TWelcomeWindow.CreateParams(var Params: TCreateParams);
begin
  inherited;
  // Not owned by the always-on-top pet window.
  Params.WndParent := 0;
  Params.ExStyle := Params.ExStyle or WS_EX_APPWINDOW;
end;

procedure TWelcomeWindow.CreateWnd;
begin
  inherited;
  ApplyWindowChrome(Handle, FTheme);
end;

function TWelcomeWindow.AddLabel(const ACaption: string; ATop, AHeight: Integer; ABold: Boolean): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.AutoSize := False;
  Result.SetBounds(UiPx(Pad), UiPx(ATop), UiPx(InnerWidth), UiPx(AHeight));
  Result.Caption := ACaption;
  Result.Transparent := True;
  if ABold then
  begin
    Result.Font.Name := 'Segoe UI Semibold';
    Result.Font.Size := 13;
    Result.Font.Color := ToVclColor(FTheme.Text);
  end
  else
    Result.Font.Color := ToVclColor(FTheme.TextDim);
end;

procedure TWelcomeWindow.DoShow;
begin
  inherited;
  FUserName.FocusText;
end;

procedure TWelcomeWindow.StartClick(Sender: TObject);
begin
  FAccepted := True;
  Close;
end;

procedure TWelcomeWindow.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  case Key of
    VK_RETURN: StartClick(Self);
    VK_ESCAPE: Close;
  end;
end;

procedure TWelcomeWindow.DoClose(var Action: TCloseAction);
begin
  Action := caHide;
  inherited;
  if Assigned(FOnDone) then
    FOnDone(Self);
end;

function TWelcomeWindow.GetUserName: string;
begin
  Result := Trim(FUserName.Text);
end;

function TWelcomeWindow.GetPetName: string;
begin
  Result := Trim(FPetName.Text);
end;

end.
