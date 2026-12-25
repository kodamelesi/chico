unit Chico.UI.QuickPanel;

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, System.Types,
  Vcl.Controls, Vcl.Forms, Vcl.ExtCtrls,
  Chico.App.Settings, Chico.Characters.Pack, Chico.Characters.Thumbnails, Chico.UI.Theme,
  Chico.UI.Controls, Chico.App.Strings;

type
  TCharacterEvent = procedure(const AId: string) of object;

  /// The card that opens when the character or the tray icon is clicked:
  /// pick a character, talk with it, pause, switch reminders, open settings, quit. It
  /// closes by itself as soon as the user clicks anywhere else.
  TQuickPanel = class(TForm)
  private
    FTheme: TTheme;
    FIds: TArray<string>;
    FAvatars: TArray<TChicoAvatar>;
    FPause: TChicoToggle;
    FReminders: TChicoToggle;
    FPomodoro: TChicoToggle;
    FOnTogglePomodoro: TNotifyEvent;
    FLanguage: TChicoSegmented;
    FOnLanguage: TNotifyEvent;
    FWatch: TTimer;
    FOpenedAt: Cardinal;
    FWasForeground: Boolean;
    FOnSelectCharacter: TCharacterEvent;
    FOnTogglePause: TNotifyEvent;
    FOnToggleReminders: TNotifyEvent;
    FHasChat: Boolean;
    FOnChat: TNotifyEvent;
    FOnSettings: TNotifyEvent;
    FOnExit: TNotifyEvent;
    procedure AvatarClick(Sender: TObject);
    procedure PauseChange(Sender: TObject);
    procedure RemindersChange(Sender: TObject);
    procedure PomodoroChange(Sender: TObject);
    procedure LanguageChange(Sender: TObject);
    function GetLanguage: TLanguage;
    procedure ChatClick(Sender: TObject);
    procedure SettingsClick(Sender: TObject);
    procedure ExitClick(Sender: TObject);
    procedure WatchUser(Sender: TObject);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure DoShow; override;
    procedure DoHide; override;
  public
    /// AShown: the characters offered here, a handful at most; the full
    /// list is in the settings window. AHasChat: offer to talk with it.
    constructor CreatePanel(ASettings: TSettings; const AShown: TArray<TCharacterPack>;
      AThumbnails: TCharacterThumbnails; AHasChat: Boolean);
    /// APomodoro: what the pomodoro row says; APomodoroOn: whether it runs.
    procedure SetState(const ACharacterId: string; APaused, AReminders: Boolean; const APomodoro: string;
      APomodoroOn: Boolean);
    /// Opens next to AScreenPos, kept inside that monitor's work area.
    procedure PopupAt(const AScreenPos: TPoint);
    property OnSelectCharacter: TCharacterEvent read FOnSelectCharacter write FOnSelectCharacter;
    property OnTogglePause: TNotifyEvent read FOnTogglePause write FOnTogglePause;
    property OnToggleReminders: TNotifyEvent read FOnToggleReminders write FOnToggleReminders;
    property OnTogglePomodoro: TNotifyEvent read FOnTogglePomodoro write FOnTogglePomodoro;
    /// The language picked in the panel; OnLanguage fires when it changes.
    property Language: TLanguage read GetLanguage;
    property OnLanguage: TNotifyEvent read FOnLanguage write FOnLanguage;
    property HasChat: Boolean read FHasChat;
    property OnChat: TNotifyEvent read FOnChat write FOnChat;
    property OnSettings: TNotifyEvent read FOnSettings write FOnSettings;
    property OnExit: TNotifyEvent read FOnExit write FOnExit;
  end;

implementation

uses
  System.SysUtils, System.Math;

const
  Pad = 12;
  Gap = 8;
  AvatarWidth = 72;
  AvatarHeight = 88;
  AvatarsPerRow = 4;
  RowHeight = 36;
  ButtonHeight = 34;
  MinInnerWidth = 232;
  IgnoreClicksMs = 200;

constructor TQuickPanel.CreatePanel(ASettings: TSettings; const AShown: TArray<TCharacterPack>;
  AThumbnails: TCharacterThumbnails; AHasChat: Boolean);
var
  I, Columns, Rows, InnerWidth, Y, Half: Integer;
  Chat, Settings, Quit: TChicoButton;

  procedure Place(AControl: TControl; ALeft, ATop, AWidth, AHeight: Integer);
  begin
    AControl.Parent := Self;
    AControl.SetBounds(UiPx(ALeft), UiPx(ATop), UiPx(AWidth), UiPx(AHeight));
  end;

begin
  CreateNew(nil);
  FHasChat := AHasChat;
  FTheme := CurrentTheme;
  Scaled := False;
  BorderStyle := bsNone;
  Position := poDesigned;
  Color := ToVclColor(FTheme.Window);

  FWatch := TTimer.Create(Self);
  FWatch.Enabled := False;
  FWatch.Interval := 50;
  FWatch.OnTimer := WatchUser;

  Columns := EnsureRange(Length(AShown), 1, AvatarsPerRow);
  Rows := (Length(AShown) + AvatarsPerRow - 1) div AvatarsPerRow;
  InnerWidth := Max(MinInnerWidth, Columns * AvatarWidth + (Columns - 1) * Gap);

  SetLength(FIds, Length(AShown));
  SetLength(FAvatars, Length(AShown));
  for I := 0 to High(AShown) do
  begin
    FIds[I] := AShown[I].Id;
    FAvatars[I] := TChicoAvatar.Create(Self);
    FAvatars[I].Caption := ASettings.PetName(AShown[I].Id, AShown[I].Name);
    FAvatars[I].Image := AThumbnails.Get(AShown[I]);
    FAvatars[I].Tag := I;
    FAvatars[I].OnClick := AvatarClick;
    // The grid is centred when it is narrower than the rows below it.
    Place(FAvatars[I],
      Pad + (InnerWidth - (Columns * AvatarWidth + (Columns - 1) * Gap)) div 2 +
        (I mod AvatarsPerRow) * (AvatarWidth + Gap),
      Pad + (I div AvatarsPerRow) * (AvatarHeight + Gap), AvatarWidth, AvatarHeight);
  end;
  Y := Pad + Rows * (AvatarHeight + Gap) + 2;

  if FHasChat then
  begin
    Chat := TChicoButton.Create(Self);
    Chat.Caption := SChat;
    Chat.Accent := True;
    Chat.OnClick := ChatClick;
    Place(Chat, Pad, Y, InnerWidth, ButtonHeight);
    Inc(Y, ButtonHeight + Gap);
  end;

  FPause := TChicoToggle.Create(Self);
  FPause.Caption := SMenuPause;
  FPause.OnChange := PauseChange;
  Place(FPause, Pad, Y, InnerWidth, RowHeight);
  Inc(Y, RowHeight);

  FReminders := TChicoToggle.Create(Self);
  FReminders.Caption := SMenuReminders;
  FReminders.OnChange := RemindersChange;
  Place(FReminders, Pad, Y, InnerWidth, RowHeight);
  Inc(Y, RowHeight);

  FPomodoro := TChicoToggle.Create(Self);
  FPomodoro.Caption := SPomodoro;
  FPomodoro.OnChange := PomodoroChange;
  Place(FPomodoro, Pad, Y, InnerWidth, RowHeight);
  Inc(Y, RowHeight + Gap);

  FLanguage := TChicoSegmented.Create(Self);
  FLanguage.Items := [LanguageNames[lgTurkish], LanguageNames[lgEnglish]];
  FLanguage.ItemIndex := Ord(CurrentLanguage);
  FLanguage.OnChange := LanguageChange;
  Place(FLanguage, Pad, Y, InnerWidth, ButtonHeight);
  Inc(Y, ButtonHeight + Gap);

  Half := (InnerWidth - Gap) div 2;
  Settings := TChicoButton.Create(Self);
  Settings.Caption := SMenuSettings;
  Settings.OnClick := SettingsClick;
  Place(Settings, Pad, Y, Half, ButtonHeight);

  Quit := TChicoButton.Create(Self);
  Quit.Caption := SMenuExit;
  Quit.OnClick := ExitClick;
  Place(Quit, Pad + Half + Gap, Y, InnerWidth - Half - Gap, ButtonHeight);
  Inc(Y, ButtonHeight);

  ClientWidth := UiPx(InnerWidth + 2 * Pad);
  ClientHeight := UiPx(Y + Pad);
end;

procedure TQuickPanel.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.Style := WS_POPUP;
  Params.ExStyle := WS_EX_TOOLWINDOW or WS_EX_TOPMOST;
  Params.WindowClass.style := Params.WindowClass.style or CS_DROPSHADOW;
end;

procedure TQuickPanel.CreateWnd;
begin
  inherited;
  ApplyWindowChrome(Handle, FTheme);
end;

procedure TQuickPanel.PomodoroChange(Sender: TObject);
begin
  if Assigned(FOnTogglePomodoro) then
    FOnTogglePomodoro(Self);
end;

procedure TQuickPanel.SetState(const ACharacterId: string; APaused, AReminders: Boolean; const APomodoro: string;
  APomodoroOn: Boolean);
var
  I: Integer;
begin
  for I := 0 to High(FAvatars) do
    FAvatars[I].Selected := SameText(FIds[I], ACharacterId);
  FPause.Checked := APaused;
  FReminders.Checked := AReminders;
  FPomodoro.Caption := APomodoro;
  FPomodoro.Checked := APomodoroOn;
end;

procedure TQuickPanel.PopupAt(const AScreenPos: TPoint);
var
  Area: TRect;
  X, Y: Integer;
begin
  Area := Screen.MonitorFromPoint(AScreenPos).WorkareaRect;
  // Above and centred on the click, like a menu growing out of the taskbar.
  X := AScreenPos.X - Width div 2;
  Y := AScreenPos.Y - Height - UiPx(12);
  if Y < Area.Top then
    Y := AScreenPos.Y + UiPx(12);
  X := Max(Area.Left + UiPx(8), Min(X, Area.Right - Width - UiPx(8)));
  Y := Max(Area.Top + UiPx(8), Min(Y, Area.Bottom - Height - UiPx(8)));
  SetBounds(X, Y, Width, Height);

  FWasForeground := False;
  FOpenedAt := GetTickCount;
  Show;
  SetForegroundWindow(Handle);
end;

procedure TQuickPanel.DoShow;
begin
  inherited;
  FWatch.Enabled := True;
end;

procedure TQuickPanel.DoHide;
begin
  FWatch.Enabled := False;
  inherited;
end;

procedure TQuickPanel.WatchUser(Sender: TObject);
var
  Cursor: TPoint;
  ButtonDown: Boolean;
begin
  // The panel closes by watching what the user does instead of listening
  // for deactivation: Windows does not always make it the foreground
  // window, and then it would never be told that the user went elsewhere.
  if GetForegroundWindow = Handle then
    FWasForeground := True
  else if FWasForeground then
  begin
    Hide; // switched to another window
    Exit;
  end;

  if GetAsyncKeyState(VK_ESCAPE) < 0 then
  begin
    Hide;
    Exit;
  end;

  if GetTickCount - FOpenedAt < IgnoreClicksMs then
    Exit; // the click that opened the panel may still be down
  ButtonDown := (GetAsyncKeyState(VK_LBUTTON) < 0) or (GetAsyncKeyState(VK_RBUTTON) < 0) or
    (GetAsyncKeyState(VK_MBUTTON) < 0);
  if ButtonDown and GetCursorPos(Cursor) and not BoundsRect.Contains(Cursor) then
    Hide;
end;

procedure TQuickPanel.AvatarClick(Sender: TObject);
begin
  if Assigned(FOnSelectCharacter) then
    FOnSelectCharacter(FIds[(Sender as TControl).Tag]);
end;

procedure TQuickPanel.PauseChange(Sender: TObject);
begin
  if Assigned(FOnTogglePause) then
    FOnTogglePause(Self);
end;

procedure TQuickPanel.RemindersChange(Sender: TObject);
begin
  if Assigned(FOnToggleReminders) then
    FOnToggleReminders(Self);
end;

procedure TQuickPanel.LanguageChange(Sender: TObject);
begin
  if Assigned(FOnLanguage) then
    FOnLanguage(Self);
end;

function TQuickPanel.GetLanguage: TLanguage;
begin
  Result := TLanguage(FLanguage.ItemIndex);
end;

procedure TQuickPanel.ChatClick(Sender: TObject);
begin
  Hide;
  if Assigned(FOnChat) then
    FOnChat(Self);
end;

procedure TQuickPanel.SettingsClick(Sender: TObject);
begin
  Hide;
  if Assigned(FOnSettings) then
    FOnSettings(Self);
end;

procedure TQuickPanel.ExitClick(Sender: TObject);
begin
  Hide;
  if Assigned(FOnExit) then
    FOnExit(Self);
end;

end.
