unit Chico.App.Controller;

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils, System.Types, System.Diagnostics,
  Vcl.ExtCtrls,
  Chico.App.Settings, Chico.Characters.Pack, Chico.Graphics.SpriteSheet,
  Chico.Graphics.Animator, Chico.Behavior.StateMachine, Chico.Hints.Provider,
  Chico.Characters.Thumbnails, Chico.Characters.Importer, Chico.Shell.Taskbar, Chico.Shell.Tray,
  Chico.UI.PetWindow, Chico.UI.HintBubble, Chico.UI.QuickPanel, Chico.UI.SettingsForm,
  Chico.UI.WelcomeForm, Chico.UI.StoreForm, Chico.AI.LineGenerator, Chico.AI.Client, Chico.App.Updater;

type
  /// Ties everything together: owns the character's state and, on a timer,
  /// advances it and shows the result in the pet window.
  TAppController = class
  private
    FWindow: TPetWindow;
    FBubble: TBubbleWindow;
    FSettings: TSettings;
    FCatalog: TCharacterCatalog;
    FPack: TCharacterPack;
    FSheet: TSpriteSheet;
    FAnimator: TAnimator;
    FBehavior: TPetBehavior;
    FHints: THintProvider;
    FTray: TTray;
    FThumbnails: TCharacterThumbnails;
    FPanel: TQuickPanel;
    FSettingsWindow: TSettingsWindow;
    FStoreWindow: TStoreWindow;
    FWelcome: TWelcomeWindow;
    FPanelPos: TPoint;
    FImporter: TCharacterImporter;
    FGenerator: TLineGenerator;
    FSinceStart: Double;
    FGreeted: Boolean;
    FCatalogSignature: string;
    FSinceScan: Double;
    FAppliedSize: Integer;
    FAppliedReminders: Integer;
    FTimer: TTimer;
    FClock: TStopwatch;
    FGround: TGround;
    FScale: Double;
    FTopInset: Integer;
    FAway: Boolean;
    FPaused: Boolean;      // paused by the user; stays until they undo it
    FIdlePaused: Boolean;  // paused because nobody is at the computer
    FHovering: Boolean;
    FDragging: Boolean;
    FTapped: Boolean;      // hopping after a click; speaks when it lands
    FPomodoro: Boolean;    // the pomodoro clock is running
    FPomodoroWork: Boolean; // in a round of work, not a break
    FPomodoroEnds: TDateTime;
    FCursor: TPoint;       // where the mouse was on the last tick
    FCursorKnown: Boolean;
    FCursorZone: Integer;  // 0 far away, 1 in sight, 2 close
    FFollowing: Boolean;
    FFollowLeft: Double;
    FCursorRest: Double;   // seconds until it may follow or run again
    FBubbleTimed: Boolean;
    FBubbleTimeLeft: Double;
    FSinceHousekeeping: Double;
    FSinceReminder: Double;
    FSinceTalk: Double;
    FNextTalk: Double;
    FAlive: IAliveFlag;
    FUpdate: TUpdateInfo;
    FUpdateFound: Boolean;
    FUpdateBusy: Boolean;
    FUpdateAsked: Boolean;
    FUpdateText: string;
    FDragOffset: TPoint;
    FShownPos: TPoint;
    FShownSource: TRect;
    FShownValid: Boolean;
    procedure Tick(Sender: TObject);
    procedure Housekeep(AElapsed: Double);
    procedure WatchCursor(ADelta: Double);
    procedure PomodoroPhase(AWork: Boolean; const ATextFmt: string);
    function PomodoroMinutesLeft: Integer;
    function PomodoroStatus: string;
    function PomodoroCaption: string;
    function Focusing: Boolean;
    procedure PanelTogglePomodoro(Sender: TObject);
    procedure ApplyGround(const AGround: TGround);
    procedure UpdateBounds;
    procedure RebuildSheet;
    procedure SelectCharacter(const AId: string);
    procedure SyncAnimation;
    procedure Render;
    function NextInterval: Integer;
    procedure WakeTimer;
    procedure SetAway(AValue: Boolean);
    procedure ShowBubble(const AText: string; ASeconds: Double);
    procedure HideBubble;
    procedure RefreshUI;
    procedure UpdateSettingsIcon;
    procedure ShowPanel(const AScreenPos: TPoint);
    function ReminderKey: Integer;
    function DisplayName(APack: TCharacterPack): string;
    procedure ApplyNames;
    function CatalogSignature: string;
    procedure ScanCharacters;
    procedure ReloadCatalog;
    procedure ShowWelcome;
    procedure WelcomeDone(Sender: TObject);
    procedure SettingsMoreCharacters(Sender: TObject);
    function PanelCharacters: TArray<TCharacterPack>;
    procedure GreetOncePerDay;
    function TalkPause: Double;
    procedure CheckForUpdate(AManual: Boolean);
    procedure UpdateChecked(AManual, AFound, AFailed: Boolean; const AInfo: TUpdateInfo);
    procedure InstallUpdate;
    procedure UpdateDownloaded(const AFile: string);
    procedure ShowUpdateState;
    procedure SettingsUpdateClick(Sender: TObject);
    procedure ApplyLanguage;
    procedure RebuildWindows;
    procedure UseLanguage(const ACode: string);
    procedure PanelLanguage(Sender: TObject);
    procedure WelcomeLanguage(Sender: TObject);
    // Pet window events
    procedure WindowDragBegin(const AScreenPos: TPoint);
    procedure WindowDragMove(const AScreenPos: TPoint);
    procedure WindowDragEnd(Sender: TObject);
    procedure WindowHover(AHovering: Boolean);
    procedure WindowTap(Sender: TObject);
    procedure WindowContextMenu(const AScreenPos: TPoint);
    procedure WindowEnvironmentChanged(Sender: TObject);
    procedure WindowHandleRecreated(Sender: TObject);
    // Panel and settings window events
    procedure PanelSelectCharacter(const AId: string);
    procedure PanelTogglePause(Sender: TObject);
    procedure PanelToggleReminders(Sender: TObject);
    procedure PanelSettings(Sender: TObject);
    procedure PanelExit(Sender: TObject);
    procedure SettingsChanged(Sender: TObject);
  public
    constructor Create(AWindow: TPetWindow);
    destructor Destroy; override;
    /// Loads the settings and characters and puts the character on screen.
    procedure Start;
  end;

implementation

uses
  System.Math, System.IOUtils, System.Threading, System.DateUtils, Vcl.Forms,
  Chico.App.Paths, Chico.App.Strings, Chico.Shell.Fullscreen, Chico.Characters.Store;

const
  MotionInterval = 16;
  RestInterval = 1000;
  HousekeepingSeconds = 1.0;
  ScanSeconds = 3.0; // how often the characters folder is looked at
  GreetAfterSeconds = 4.0;
  UpdateCheckAfterSeconds = 30.0;
  // Seconds between the character's own remarks, by activity setting.
  TalkMin: array[0..2] of Double = (20 * 60, 8 * 60, 3 * 60);
  TalkMax: array[0..2] of Double = (35 * 60, 15 * 60, 7 * 60);
  PanelCharacterCount = 4; // one row of the panel
  IdlePauseSeconds = 60; // without keyboard or mouse, the character rests
  MaxDeltaSeconds = 2.0; // after sleep or a stalled message loop
  TimedBubbleSeconds = 8.0;
  OwnReminderSeconds = 20.0; // the user's own reminders stay up longer
  HopHeight = 0.45; // of the character's own height
  DefaultCharacter = 'cat';
  // The mouse, measured in character widths from the character's middle.
  SightWidths = 7.0;    // may walk over to the mouse from this far
  CloseWidths = 2.5;    // turns to look at it
  BesideWidths = 0.9;   // stops this far from it
  FleeWidths = 5.0;     // how far it runs when startled
  FollowChance = 0.4;
  FleeChance = 0.5;
  FollowSeconds = 8.0;
  FollowPace = 1.3;
  FleePace = 2.4;
  StartleSpeed = 1500.0; // mouse speed that startles it, pixels a second at 100%
  CursorRestSeconds = 12.0;
  WatchInterval = 80;
  GravityAt100Percent = 2400.0;

constructor TAppController.Create(AWindow: TPetWindow);
begin
  inherited Create;
  FWindow := AWindow;
  FWindow.OnDragBegin := WindowDragBegin;
  FWindow.OnDragMove := WindowDragMove;
  FWindow.OnDragEnd := WindowDragEnd;
  FWindow.OnHover := WindowHover;
  FWindow.OnTap := WindowTap;
  FWindow.OnContextMenu := WindowContextMenu;
  FWindow.OnEnvironmentChanged := WindowEnvironmentChanged;
  FWindow.OnHandleRecreated := WindowHandleRecreated;

  FBubble := TBubbleWindow.Create(Application);
  FSettings := TSettings.Create(SettingsFile);
  FAnimator := TAnimator.Create;
  FBehavior := TPetBehavior.Create;
  FHints := THintProvider.Create;
  FGenerator := TLineGenerator.Create;
  FAlive := NewAliveFlag;

  FThumbnails := TCharacterThumbnails.Create;
  FImporter := TCharacterImporter.Create(CharactersDir);
  FTray := TTray.Create;
  FTray.OnClick := ShowPanel;

  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.OnTimer := Tick;
end;

destructor TAppController.Destroy;
begin
  FTimer.Free;
  FWindow.OnHandleRecreated := nil;
  FWindow.OnEnvironmentChanged := nil;
  FWindow.OnHover := nil;
  FWindow.OnTap := nil;
  FWindow.OnDragBegin := nil;
  FWindow.OnDragMove := nil;
  FWindow.OnDragEnd := nil;
  FWindow.OnContextMenu := nil;
  // The windows themselves belong to Application and outlive GDI+, so
  // everything drawn with GDI+ is released here.
  FBubble.HideBubble;
  FWelcome.Free;
  FStoreWindow.Free;
  FSettingsWindow.Free;
  FPanel.Free;
  FThumbnails.Free;
  FImporter.Free;
  FTray.Free;
  FSheet.Free;
  FHints.Free;
  FAlive.Die; // an update check still running reports to nobody
  FGenerator.Free;
  FBehavior.Free;
  FAnimator.Free;
  FCatalog.Free;
  FSettings.Free;
  inherited;
end;

procedure TAppController.Start;
begin
  FSettings.Load;
  ApplyLanguage;
  // A folder holding only a source drawing becomes a character first.
  FImporter.Scan;
  FCatalog := TCharacterCatalog.Create(CharacterRoots);
  FCatalogSignature := CatalogSignature;
  if FCatalog.Count = 0 then
    raise Exception.Create(SNoCharacters + sLineBreak + FCatalog.Errors.Text);

  FBehavior.Activity := FSettings.Activity;
  FAppliedReminders := ReminderKey;
  FGround := QueryGround;

  // Until the user picks one, the character of the application's icon.
  if (FSettings.CharacterId = '') and (FCatalog.Find(DefaultCharacter) <> nil) then
    FSettings.CharacterId := DefaultCharacter;
  SelectCharacter(FSettings.CharacterId);
  FBehavior.PlaceRandomly;

  SyncAnimation;
  Render;
  FWindow.ShowNoActivate;

  FClock := TStopwatch.StartNew;
  FTimer.Interval := MotionInterval;
  FTimer.Enabled := True;

  if not FSettings.NameAsked then
    ShowWelcome;
end;

{ Timer }

procedure TAppController.Tick(Sender: TObject);
var
  Delta: Double;
begin
  // Left disabled if anything below raises, so a fault is reported once
  // instead of on every tick.
  FTimer.Enabled := False;

  Delta := Min(FClock.Elapsed.TotalSeconds, MaxDeltaSeconds);
  FClock := TStopwatch.StartNew;

  FSinceHousekeeping := FSinceHousekeeping + Delta;
  if FSinceHousekeeping >= HousekeepingSeconds then
  begin
    Housekeep(FSinceHousekeeping);
    FSinceHousekeeping := 0;
  end;

  if not FAway then
  begin
    if FBubble.IsShowing and FBubbleTimed then
    begin
      FBubbleTimeLeft := FBubbleTimeLeft - Delta;
      if FBubbleTimeLeft <= 0 then
        HideBubble;
    end;

    // The character stands still while it has the user's attention.
    FBehavior.Held := FHovering or FBubble.IsShowing;
    WatchCursor(Delta);
    FBehavior.Update(Delta);
    SyncAnimation;
    FAnimator.Advance(Delta);
    Render;

    // Back on the ground after a click: now it says its line.
    if FTapped and (FBehavior.State <> psFall) then
    begin
      FTapped := False;
      FSinceTalk := 0;
      if FHovering then
        ShowBubble(FHints.NextHoverText, 0)
      else
        ShowBubble(FHints.NextHoverText, TimedBubbleSeconds);
    end;
  end;

  FTimer.Interval := NextInterval;
  FTimer.Enabled := True;
end;

procedure TAppController.WatchCursor(ADelta: Double);
var
  Cursor: TPoint;
  Width, Height, Middle, Across, Above, Speed: Double;
  Zone, Side: Integer;
begin
  if not GetCursorPos(Cursor) then
    Exit;
  Speed := 0;
  if FCursorKnown and (ADelta > 0) then
    Speed := Cursor.Distance(FCursor) / ADelta;
  FCursor := Cursor;
  FCursorKnown := True;
  FCursorRest := Max(0, FCursorRest - ADelta);

  Width := FSheet.CellWidth;
  Height := FSheet.CellHeight;
  Middle := FBehavior.X + Width / 2;
  Across := Cursor.X - Middle;
  Above := FBehavior.Y - Cursor.Y;
  Side := Sign(Across);

  // Only a mouse down by the taskbar counts, not one anywhere above it.
  Zone := 0;
  if (Above > -1.5 * Height) and (Above < 2.5 * Height) then
    if Abs(Across) < CloseWidths * Width then
      Zone := 2
    else if Abs(Across) < SightWidths * Width then
      Zone := 1;

  if FPaused or FIdlePaused or FDragging or FTapped or FBehavior.Held or Focusing or
    not (FBehavior.State in [psIdle, psWalk, psSit]) then
  begin
    FFollowing := False;
    FCursorZone := Zone;
    Exit;
  end;

  if (Zone > FCursorZone) and (FCursorRest = 0) and not FFollowing then
    if (Zone = 2) and (Speed > StartleSpeed * FGround.Dpi / 96) then
    begin
      // The mouse came rushing at it.
      if Random < FleeChance then
      begin
        FBehavior.WalkTo(FBehavior.X - Side * FleeWidths * Width, FleePace);
        FCursorRest := CursorRestSeconds;
      end;
    end
    else if (FCursorZone = 0) and (Random < FollowChance) then
    begin
      FFollowing := True;
      FFollowLeft := FollowSeconds;
    end;
  FCursorZone := Zone;

  if FFollowing then
  begin
    FFollowLeft := FFollowLeft - ADelta;
    if (Zone = 0) or (FFollowLeft <= 0) then
    begin
      FFollowing := False;
      FCursorRest := CursorRestSeconds;
    end
    else if Abs(Across) > BesideWidths * Width * 1.3 then
      FBehavior.WalkTo(Cursor.X - Side * BesideWidths * Width - Width / 2, FollowPace);
  end;

  // Looks at a mouse that is close by.
  if (Zone = 2) and not FBehavior.Heading and (Abs(Across) > Width * 0.3) then
    FBehavior.Face(Side);
end;

procedure TAppController.Housekeep(AElapsed: Double);
var
  Ground: TGround;
  Away: Boolean;
  Due: Integer;
  Own: TOwnReminder;
  Quiet: Boolean;
begin
  // Polled as well as event-driven: not every taskbar change is announced.
  Ground := QueryGround;
  if Ground <> FGround then
    ApplyGround(Ground);

  Away := UserIsBusyOrAway;
  if Away <> FAway then
    SetAway(Away);

  FHints.NoteIdle(IdleSeconds);

  // Rests while nobody is there and carries on at the first key or mouse
  // move. A pause the user asked for is not touched by this.
  if (IdleSeconds >= IdlePauseSeconds) <> FIdlePaused then
  begin
    FIdlePaused := not FIdlePaused;
    FBehavior.Asleep := FPaused or FIdlePaused;
    if FIdlePaused then
      HideBubble;
    WakeTimer;
  end;

  // Lines from Claude: the pack that came with the character is always
  // used; while the setting is on, fresh ones are ordered in the
  // background and said first.
  FHints.Generator := FGenerator;
  FGenerator.Live := FSettings.AIEnabled;
  if FSettings.AIEnabled then
    FGenerator.Maintain(FPack, FSettings.AIModel);

  FSinceStart := FSinceStart + AElapsed;
  if not FGreeted and (FSinceStart >= GreetAfterSeconds) then
    GreetOncePerDay;

  FSinceScan := FSinceScan + AElapsed;
  if FSinceScan >= ScanSeconds then
  begin
    FSinceScan := 0;
    ScanCharacters;
  end;

  if not FAway then
    FWindow.BringToTop;

  if not FUpdateAsked and (FSinceStart >= UpdateCheckAfterSeconds) then
  begin
    FUpdateAsked := True;
    // The installer that brought this version, if there was one, is done by now.
    if not FUpdateBusy then
      ClearDownloads;
    if FSettings.UpdateAuto and (FSettings.UpdateChecked <> FormatDateTime('yyyy-mm-dd', Date)) then
      CheckForUpdate(False);
  end;

  // The pomodoro clock: work, break, work, ... until it is switched off.
  if FPomodoro and (Now >= FPomodoroEnds) then
    if FPomodoroWork then
      PomodoroPhase(False, SPomoBreak)
    else
      PomodoroPhase(True, SPomoBack);

  // Now and then it says something without being asked; not in the quiet
  // hours and not while the user is working against the clock.
  Quiet := Focusing or FSettings.IsQuiet(Now);
  if not FPaused and not FIdlePaused and not Quiet then
  begin
    if FNextTalk = 0 then
      FNextTalk := TalkPause;
    FSinceTalk := FSinceTalk + AElapsed;
    if (FSinceTalk >= FNextTalk) and not FAway and not FDragging and (FBehavior.State <> psFall) and
      not FBubble.IsShowing and not FHovering then
    begin
      FSinceTalk := 0;
      FNextTalk := TalkPause;
      ShowBubble(FHints.NextSpokenText, TimedBubbleSeconds);
    end;
  end;

  if FSettings.RemindersEnabled and not FPaused and not FIdlePaused and not Quiet then
  begin
    FSinceReminder := FSinceReminder + AElapsed;
    if (FSinceReminder >= FSettings.ReminderMinutes * 60) and not FAway and not FDragging and
      (FBehavior.State <> psFall) and not FBubble.IsShowing then
    begin
      FSinceReminder := 0;
      ShowBubble(FHints.NextTimedText, TimedBubbleSeconds);
    end;
  end;

  // What the user asked to be reminded of. It waits until they are there
  // to see it, and is said even while the character is paused.
  if not FAway and not FIdlePaused and not FDragging and not FTapped and FShownValid and
    (FBehavior.State <> psFall) then
  begin
    Due := FSettings.DueOwnReminder(Now);
    if Due >= 0 then
    begin
      Own := FSettings.OwnReminders[Due];
      FSettings.OwnReminderShown(Due, Now);
      FSettings.Save;
      ShowBubble(Own.TimeText + ' '#$00B7' ' + Own.Text, OwnReminderSeconds);
      RefreshUI;
    end;
  end;
end;

function TAppController.TalkPause: Double;
var
  Pace: Integer;
begin
  if FSettings.TalkSeconds > 0 then
    Exit(FSettings.TalkSeconds);
  Pace := EnsureRange(FSettings.Activity, 0, 2);
  Result := TalkMin[Pace] + Random * (TalkMax[Pace] - TalkMin[Pace]);
end;

{ Updates }

procedure TAppController.ShowUpdateState;
var
  Button: string;
begin
  if FUpdateText = '' then
    FUpdateText := Format(SUpdateVersionFmt, [AppVersion]);
  if not FUpdateFound then
    Button := SUpdateCheck
  else if FUpdate.CanInstall then
    Button := SUpdateInstall
  else
    Button := SUpdateOpenPage;
  if Assigned(FSettingsWindow) then
    FSettingsWindow.SetUpdateState(FUpdateText, Button, not FUpdateBusy);
end;

procedure TAppController.CheckForUpdate(AManual: Boolean);
var
  Source: string;
  Alive: IAliveFlag;
begin
  if FUpdateBusy then
    Exit;
  FUpdateBusy := True;
  FUpdateText := SUpdateChecking;
  ShowUpdateState;
  Source := FSettings.UpdateSource;
  Alive := FAlive;
  TTask.Run(
    procedure
    var
      Info: TUpdateInfo;
      Found, Failed: Boolean;
    begin
      Found := False;
      Failed := False;
      try
        Found := FindUpdate(Source, Info);
      except
        Failed := True;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            UpdateChecked(AManual, Found, Failed, Info);
        end);
    end);
end;

procedure TAppController.UpdateChecked(AManual, AFound, AFailed: Boolean; const AInfo: TUpdateInfo);
begin
  FUpdateBusy := False;
  if AFailed then
    FUpdateText := SUpdateFailed
  else
  begin
    FSettings.UpdateChecked := FormatDateTime('yyyy-mm-dd', Date);
    FSettings.Save;
    FUpdateFound := AFound;
    if AFound then
    begin
      FUpdate := AInfo;
      FUpdateText := Format(SUpdateFoundFmt, [AInfo.Version]);
      // Found while the user was not looking: the character mentions it.
      if not AManual then
        ShowBubble(Format(SUpdateBubbleFmt, [AInfo.Version]), TimedBubbleSeconds);
    end
    else
      FUpdateText := Format(SUpdateNoneFmt, [AppVersion]);
  end;
  ShowUpdateState;
end;

procedure TAppController.InstallUpdate;
var
  Info: TUpdateInfo;
  Alive: IAliveFlag;
begin
  FUpdateBusy := True;
  FUpdateText := SUpdateDownloading;
  ShowUpdateState;
  Info := FUpdate;
  Alive := FAlive;
  TTask.Run(
    procedure
    var
      Installer: string;
    begin
      try
        Installer := DownloadInstaller(Info);
      except
        Installer := '';
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            UpdateDownloaded(Installer);
        end);
    end);
end;

procedure TAppController.UpdateDownloaded(const AFile: string);
begin
  FUpdateBusy := False;
  try
    if AFile = '' then
      raise EUpdate.Create('nothing was downloaded');
    RunInstaller(AFile);
  except
    FUpdateText := SUpdateDownloadFailed;
    ShowUpdateState;
    Exit;
  end;
  // The installer replaces the program and starts it again.
  FWindow.Close;
end;

procedure TAppController.SettingsUpdateClick(Sender: TObject);
begin
  if FUpdateBusy then
    Exit;
  if not FUpdateFound then
    CheckForUpdate(True)
  else if FUpdate.CanInstall then
    InstallUpdate
  else
    OpenUpdatePage(FUpdate);
end;

function TAppController.NextInterval: Integer;
begin
  // The timer only runs fast while something on screen is changing; a
  // resting character costs a wake-up per animation frame at most.
  if FAway then
    Exit(RestInterval);
  if FBehavior.IsMoving then
    Exit(MotionInterval);
  Result := FAnimator.FrameInterval;
  if Result = 0 then
    Result := RestInterval;
  if FCursorZone > 0 then
    Result := Min(Result, WatchInterval);
  if FBubble.IsShowing and FBubbleTimed then
    Result := Min(Result, 250);
  Result := EnsureRange(Result, MotionInterval, RestInterval);
end;

procedure TAppController.WakeTimer;
begin
  if FTimer.Enabled then
    FTimer.Interval := MotionInterval;
end;

{ Environment }

procedure TAppController.ApplyGround(const AGround: TGround);
var
  DpiChanged: Boolean;
begin
  DpiChanged := AGround.Dpi <> FGround.Dpi;
  FGround := AGround;
  if DpiChanged and Assigned(FPack) then
    RebuildSheet
  else
    UpdateBounds;
end;

procedure TAppController.UpdateBounds;
begin
  if Assigned(FSheet) then
    FBehavior.SetGround(FGround.Left, FGround.Right - FSheet.CellWidth, FGround.Y);
end;

procedure TAppController.SetAway(AValue: Boolean);
begin
  FAway := AValue;
  if FAway then
  begin
    HideBubble;
    FWindow.HideWindow;
  end
  else
  begin
    FShownValid := False;
    Render;
    FWindow.ShowNoActivate;
  end;
end;

{ Character }

procedure TAppController.RebuildSheet;
var
  Idle: TAnimDef;
  UserScale: Double;
begin
  HideBubble;
  FreeAndNil(FSheet);
  // The pack's own scale only says how large its drawings are; speeds are
  // given for the size the character ends up on screen.
  UserScale := FGround.Dpi / 96 * FSettings.SizePercent / 100;
  FScale := UserScale * FPack.Scale;
  FAppliedSize := FSettings.SizePercent;
  FSheet := TSpriteSheet.Create(FPack.SheetFile, FPack.FrameWidth, FPack.FrameHeight,
    FScale, FPack.PixelArt);

  Idle := FPack.Animation(akIdle);
  if (Idle.Row >= FSheet.Rows) or (FPack.Animation(akWalk).Row >= FSheet.Rows) then
    raise ECharacterPack.Create('the sprite sheet has fewer rows than pet.ini refers to');

  FTopInset := FSheet.TopInset(Idle.Row, 0);
  FBehavior.WalkSpeed := FPack.WalkSpeed * UserScale;
  FBehavior.Gravity := GravityAt100Percent * UserScale;
  UpdateBounds;

  FAnimator.Reset;
  FShownValid := False;
  FTray.SetIcon(FSheet.CreateIcon(Idle.Row, 0, GetSystemMetrics(SM_CXSMICON)),
    SAppName + ' - ' + DisplayName(FPack));
  UpdateSettingsIcon;
end;

procedure TAppController.SelectCharacter(const AId: string);
var
  Previous, Chosen: TCharacterPack;
begin
  Chosen := FCatalog.Find(AId);
  if Chosen = nil then
    Chosen := FCatalog[0];

  Previous := FPack;
  FPack := Chosen;
  try
    RebuildSheet;
  except
    // A pack that passes pet.ini checks can still have an unusable image.
    // Go back to the character that was working.
    FPack := Previous;
    if Assigned(FPack) then
      RebuildSheet;
    raise;
  end;

  FHints.SetPack(FPack);
  ApplyNames;
  if not SameText(FSettings.CharacterId, FPack.Id) then
  begin
    FSettings.CharacterId := FPack.Id;
    FSettings.NoteRecent(FPack.Id);
    FSettings.Save;
  end;
  RefreshUI;
end;

procedure TAppController.RefreshUI;
begin
  if Assigned(FPanel) then
    FPanel.SetState(FPack.Id, FPaused, FSettings.RemindersEnabled, PomodoroCaption, FPomodoro);
  if Assigned(FSettingsWindow) then
    FSettingsWindow.Sync(FPack.Id);
end;

procedure TAppController.UpdateSettingsIcon;
var
  Icon: HICON;
begin
  if not Assigned(FSettingsWindow) then
    Exit;
  Icon := FSheet.CreateIcon(FPack.Animation(akIdle).Row, 0, GetSystemMetrics(SM_CXICON));
  if Icon <> 0 then
    FSettingsWindow.Icon.Handle := Icon;
end;

function TAppController.DisplayName(APack: TCharacterPack): string;
begin
  Result := FSettings.PetName(APack.Id, APack.Name);
end;

procedure TAppController.ApplyNames;
begin
  FHints.UserName := FSettings.UserName;
  FHints.PetName := DisplayName(FPack);
  FTray.SetIcon(0, SAppName + ' - ' + DisplayName(FPack));
  // The panel is rebuilt with the new names the next time it opens.
  if Assigned(FPanel) and not FPanel.Visible then
    FreeAndNil(FPanel);
end;

{ Characters folder }

function TAppController.CatalogSignature: string;
var
  Root, Folder, Name: string;
  Builder: TStringBuilder;
  Age: TDateTime;
begin
  // Changes whenever a character is added, removed or edited.
  Builder := TStringBuilder.Create;
  try
    for Root in CharacterRoots do
      if TDirectory.Exists(Root) then
    for Folder in TDirectory.GetDirectories(Root) do
    begin
      Builder.Append(ExtractFileName(Folder));
      for Name in TArray<string>.Create('pet.ini', 'sheet.png') do
        if FileAge(TPath.Combine(Folder, Name), Age) then
          Builder.Append('|').Append(FloatToStr(Age));
      Builder.Append(';');
    end;
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

procedure TAppController.ScanCharacters;
var
  Signature, Problem: string;
begin
  // Not while the user is in the middle of something that shows the
  // current characters.
  if FDragging or (Assigned(FPanel) and FPanel.Visible) or (Assigned(FWelcome) and FWelcome.Visible) then
    Exit;

  FImporter.Scan;
  if (FImporter.Errors.Count > 0) and not FBubble.IsShowing and not FAway then
  begin
    Problem := FImporter.Errors[0];
    ShowBubble(Format(SImportFailedFmt, [Copy(Problem, 1, Pos(':', Problem) - 1)]), TimedBubbleSeconds);
  end;

  Signature := CatalogSignature;
  if Signature <> FCatalogSignature then
  begin
    FCatalogSignature := Signature;
    ReloadCatalog;
  end;
end;

procedure TAppController.ReloadCatalog;
var
  Fresh, Old: TCharacterCatalog;
  Current, Arrived: string;
  SettingsWereOpen: Boolean;
  I: Integer;
begin
  Fresh := TCharacterCatalog.Create(CharacterRoots);
  if Fresh.Count = 0 then
  begin
    Fresh.Free; // keep what is working
    Exit;
  end;

  Arrived := '';
  for I := 0 to Fresh.Count - 1 do
    if FCatalog.Find(Fresh[I].Id) = nil then
      Arrived := FSettings.PetName(Fresh[I].Id, Fresh[I].Name);

  // Everything that holds on to the old packs or their pictures goes first.
  SettingsWereOpen := Assigned(FSettingsWindow) and FSettingsWindow.Visible;
  FreeAndNil(FSettingsWindow);
  FreeAndNil(FPanel);
  FThumbnails.Clear;

  Current := FPack.Id;
  Old := FCatalog;
  FCatalog := Fresh;
  FPack := nil;
  try
    try
      SelectCharacter(Current);
    except
      // The character on screen was the one that changed, and for the worse.
      SelectCharacter(FCatalog[0].Id);
    end;
  finally
    Old.Free;
  end;

  if SettingsWereOpen then
    PanelSettings(Self);
  // A download is what brought the new character; the user is still there.
  if Assigned(FStoreWindow) and FStoreWindow.Visible then
    SetForegroundWindow(FStoreWindow.Handle);
  if (Arrived <> '') and not FAway then
    ShowBubble(Format(SNewCharacterFmt, [Arrived]), TimedBubbleSeconds);
  WakeTimer;
end;

{ First run }

procedure TAppController.ShowWelcome;
var
  Source: string;
begin
  if not Assigned(FWelcome) then
  begin
    Source := FSettings.StoreIndex;
    if Source = '' then
      Source := DefaultStoreIndex;
    FWelcome := TWelcomeWindow.CreateWindow(FSettings, FCatalog, FThumbnails, FPack.Id, Source, UserCharactersDir);
    FWelcome.OnLanguage := WelcomeLanguage;
    FWelcome.OnDone := WelcomeDone;
  end;
  FWelcome.Show;
  SetForegroundWindow(FWelcome.Handle);
end;

procedure TAppController.WelcomeDone(Sender: TObject);
begin
  FSettings.NameAsked := True;
  // From here on the language is the user's choice, not Windows'.
  FSettings.Language := LanguageCodes[CurrentLanguage];
  if FWelcome.Accepted then
  begin
    try
      // One picked from the catalog has just been downloaded.
      if FCatalog.Find(FWelcome.CharacterId) = nil then
      begin
        FCatalogSignature := CatalogSignature;
        ReloadCatalog;
      end;
      SelectCharacter(FWelcome.CharacterId);
    except
      on E: Exception do
        MessageBox(0, PChar(Format(SCharacterFailedFmt, [FWelcome.CharacterId, E.Message])), PChar(SAppName),
          MB_OK or MB_ICONWARNING);
    end;
    FSettings.UserName := FWelcome.UserName;
    FSettings.SetPetName(FPack.Id, FWelcome.PetName, FPack.Name);
  end;
  FSettings.Save;
  ApplyNames;
  RefreshUI;
  if FWelcome.Accepted and not FAway then
  begin
    // This is the day's greeting.
    FGreeted := True;
    FSettings.LastGreeting := FormatDateTime('yyyy-mm-dd', Date);
    FSettings.Save;
    ShowBubble(FHints.Personalize(SNiceToMeetYou), TimedBubbleSeconds);
  end;
end;

procedure TAppController.GreetOncePerDay;
var
  Today: string;
begin
  // Put off while the user is being asked their name or is busy with the
  // character; tried again on the next pass.
  if FAway or FDragging or FBubble.IsShowing or not FSettings.NameAsked or FSettings.IsQuiet(Now) or
    (Assigned(FWelcome) and FWelcome.Visible) or (Assigned(FPanel) and FPanel.Visible) then
    Exit;
  FGreeted := True;
  Today := FormatDateTime('yyyy-mm-dd', Date);
  if FSettings.LastGreeting = Today then
    Exit;
  FSettings.LastGreeting := Today;
  FSettings.Save;
  ShowBubble(FHints.Greeting, TimedBubbleSeconds);
end;

function TAppController.ReminderKey: Integer;
begin
  Result := FSettings.ReminderMinutes;
  if not FSettings.RemindersEnabled then
    Result := -Result;
end;

function TAppController.PanelCharacters: TArray<TCharacterPack>;
var
  Wanted: TArray<string>;
  Id: string;
  I: Integer;

  function IsWanted(const AId: string): Boolean;
  var
    Entry: string;
  begin
    Result := False;
    for Entry in Wanted do
      if SameText(Entry, AId) then
        Result := True;
  end;

begin
  // The panel is for switching quickly: the character on screen and the
  // ones used lately, topped up from the start of the list. They keep the
  // order of the full list, so each stays where the user last saw it.
  Wanted := [FPack.Id];
  for Id in FSettings.Recent do
    if (Length(Wanted) < PanelCharacterCount) and not IsWanted(Id) and Assigned(FCatalog.Find(Id)) then
      Wanted := Wanted + [Id];
  for I := 0 to FCatalog.Count - 1 do
    if (Length(Wanted) < PanelCharacterCount) and not IsWanted(FCatalog[I].Id) then
      Wanted := Wanted + [FCatalog[I].Id];
  Result := nil;
  for I := 0 to FCatalog.Count - 1 do
    if IsWanted(FCatalog[I].Id) then
      Result := Result + [FCatalog[I]];
end;

procedure TAppController.ShowPanel(const AScreenPos: TPoint);
begin
  HideBubble;
  if not Assigned(FPanel) then
  begin
    FPanel := TQuickPanel.CreatePanel(FSettings, PanelCharacters, FThumbnails);
    FPanel.OnSelectCharacter := PanelSelectCharacter;
    FPanel.OnTogglePause := PanelTogglePause;
    FPanel.OnToggleReminders := PanelToggleReminders;
    FPanel.OnTogglePomodoro := PanelTogglePomodoro;
    FPanel.OnLanguage := PanelLanguage;
    FPanel.OnSettings := PanelSettings;
    FPanel.OnExit := PanelExit;
  end;
  RefreshUI;
  FPanelPos := AScreenPos;
  FPanel.PopupAt(AScreenPos);
end;

{ Drawing }

procedure TAppController.SyncAnimation;
const
  KindOf: array[TPetState] of TAnimKind = (akIdle, akWalk, akSit, akSleep, akDrag, akFall);
var
  Animation: TAnimDef;
begin
  Animation := FPack.Animation(KindOf[FBehavior.State]);
  // Rows and frame counts come from pet.ini; never read outside the sheet.
  if Animation.Row >= FSheet.Rows then
    Animation := FPack.Animation(akIdle);
  Animation.Frames := Min(Animation.Frames, FSheet.Columns);
  FAnimator.Play(Animation);
end;

procedure TAppController.Render;
var
  Source: TRect;
  Position: TPoint;
  Mirrored: Boolean;
begin
  Mirrored := (FBehavior.Direction < 0) <> FPack.FacesLeft;
  Source := FSheet.FrameRect(FAnimator.Animation.Row, FAnimator.Frame, Mirrored);
  Position.X := Round(FBehavior.X);
  Position.Y := Round(FBehavior.Y) - FSheet.CellHeight + Round(FPack.FootOffset * FScale);

  if FShownValid and (Position = FShownPos) and (Source = FShownSource) then
    Exit;
  FWindow.PresentSurface(FSheet.Atlas, Source, Position);
  FShownPos := Position;
  FShownSource := Source;
  FShownValid := True;
end;

procedure TAppController.ShowBubble(const AText: string; ASeconds: Double);
var
  Anchor: TPoint;
begin
  if (AText = '') or not FShownValid then
    Exit;
  Anchor := Point(FShownPos.X + FSheet.CellWidth div 2, FShownPos.Y + FTopInset);
  FBubble.ShowText(AText, Anchor, FGround.Dpi, FGround.Left, FGround.Right);
  FBubbleTimed := ASeconds > 0;
  FBubbleTimeLeft := ASeconds;
  WakeTimer;
end;

procedure TAppController.HideBubble;
begin
  FBubble.HideBubble;
  FBubbleTimed := False;
end;

{ Pet window events }

procedure TAppController.WindowDragBegin(const AScreenPos: TPoint);
begin
  FDragging := True;
  FTapped := False;
  FHovering := False;
  HideBubble;
  FDragOffset := AScreenPos - FShownPos;
  FBehavior.BeginDrag;
  WakeTimer;
end;

procedure TAppController.WindowDragMove(const AScreenPos: TPoint);
begin
  // Drawn at once, not on the next tick, so the character keeps up with
  // the mouse.
  FBehavior.DragTo(AScreenPos.X - FDragOffset.X,
    AScreenPos.Y - FDragOffset.Y + FSheet.CellHeight - Round(FPack.FootOffset * FScale));
  SyncAnimation;
  Render;
end;

procedure TAppController.WindowDragEnd(Sender: TObject);
begin
  FDragging := False;
  FBehavior.EndDrag;
  WakeTimer;
end;

procedure TAppController.WindowHover(AHovering: Boolean);
begin
  FHovering := AHovering and not FDragging;
  if FHovering then
  begin
    // A reminder that is already up is left alone.
    if not FBubble.IsShowing and (FBehavior.State <> psFall) and not FTapped then
      if FPomodoro then
        ShowBubble(PomodoroStatus, 0)
      else
        ShowBubble(FHints.NextHoverText, 0);
  end
  else if FBubble.IsShowing and not FBubbleTimed then
    HideBubble;
  WakeTimer;
end;

procedure TAppController.WindowTap(Sender: TObject);
begin
  // A click makes it hop; the line follows when it lands, so the bubble
  // is not in the way of the jump.
  if FAway or FDragging or not FShownValid then
    Exit;
  if not FBehavior.Hop((FSheet.CellHeight - FTopInset) * HopHeight) then
    Exit;
  FTapped := True;
  HideBubble;
  WakeTimer;
end;

procedure TAppController.WindowContextMenu(const AScreenPos: TPoint);
begin
  ShowPanel(AScreenPos);
end;

procedure TAppController.WindowEnvironmentChanged(Sender: TObject);
begin
  // The new work area is not always in place when the message arrives, so
  // it is picked up by the next housekeeping pass, brought forward to now.
  FSinceHousekeeping := HousekeepingSeconds;
  WakeTimer;
end;

procedure TAppController.WindowHandleRecreated(Sender: TObject);
begin
  FShownValid := False;
  if Assigned(FSheet) and FTimer.Enabled then
    Render;
end;

{ Panel and settings window events }

procedure TAppController.PanelSelectCharacter(const AId: string);
begin
  try
    SelectCharacter(AId);
  except
    on E: Exception do
      MessageBox(0, PChar(Format(SCharacterFailedFmt, [AId, E.Message])), PChar(SAppName),
        MB_OK or MB_ICONWARNING or MB_SETFOREGROUND);
  end;
  WakeTimer;
end;

procedure TAppController.PanelTogglePause(Sender: TObject);
begin
  FPaused := not FPaused;
  FBehavior.Asleep := FPaused or FIdlePaused;
  if FPaused then
    HideBubble;
  FSinceReminder := 0;
  RefreshUI;
  WakeTimer;
end;

{ Pomodoro }

function TAppController.Focusing: Boolean;
begin
  Result := FPomodoro and FPomodoroWork;
end;

procedure TAppController.PomodoroPhase(AWork: Boolean; const ATextFmt: string);
var
  Minutes: Integer;
begin
  FPomodoroWork := AWork;
  if AWork then
    Minutes := FSettings.PomodoroWork
  else
    Minutes := FSettings.PomodoroBreak;
  FPomodoroEnds := IncMinute(Now, Minutes);
  // Sits and waits through the work, wanders about in the break.
  FBehavior.Focused := AWork;
  FSinceTalk := 0;
  if not FAway then
    ShowBubble(Format(ATextFmt, [Minutes]), OwnReminderSeconds);
  RefreshUI;
  WakeTimer;
end;

function TAppController.PomodoroMinutesLeft: Integer;
begin
  Result := Max(1, Ceil(SecondSpan(Now, FPomodoroEnds) / 60));
  if Now >= FPomodoroEnds then
    Result := 0;
end;

function TAppController.PomodoroStatus: string;
begin
  if FPomodoroWork then
    Result := Format(SPomoWorkLeft, [PomodoroMinutesLeft])
  else
    Result := Format(SPomoBreakLeft, [PomodoroMinutesLeft]);
end;

function TAppController.PomodoroCaption: string;
begin
  Result := SPomodoro;
  if FPomodoro then
    Result := Result + ' '#$00B7' ' + Format(SMinutesFmt, [PomodoroMinutesLeft]);
end;

procedure TAppController.PanelTogglePomodoro(Sender: TObject);
begin
  FPomodoro := not FPomodoro;
  if FPomodoro then
    PomodoroPhase(True, SPomoStart)
  else
  begin
    FBehavior.Focused := False;
    HideBubble;
    RefreshUI;
    WakeTimer;
  end;
end;

procedure TAppController.PanelToggleReminders(Sender: TObject);
begin
  FSettings.RemindersEnabled := not FSettings.RemindersEnabled;
  SettingsChanged(Sender);
end;

procedure TAppController.PanelSettings(Sender: TObject);
begin
  if not Assigned(FSettingsWindow) then
  begin
    FSettingsWindow := TSettingsWindow.CreateWindow(FSettings, FCatalog, FThumbnails);
    FSettingsWindow.OnSelectCharacter := PanelSelectCharacter;
    FSettingsWindow.OnChanged := SettingsChanged;
    FSettingsWindow.OnMoreCharacters := SettingsMoreCharacters;
    FSettingsWindow.OnUpdateClick := SettingsUpdateClick;
    ShowUpdateState;
    UpdateSettingsIcon;
  end;
  RefreshUI;
  FSettingsWindow.WindowState := wsNormal;
  FSettingsWindow.Show;
  SetForegroundWindow(FSettingsWindow.Handle);
end;

procedure TAppController.SettingsMoreCharacters(Sender: TObject);
var
  Source: string;
  Installed: TArray<string>;
  I: Integer;
begin
  Source := FSettings.StoreIndex;
  if Source = '' then
    Source := DefaultStoreIndex;
  for I := 0 to FCatalog.Count - 1 do
    Installed := Installed + [FCatalog[I].Id];
  // Made anew each time, so it shows what is missing now.
  FreeAndNil(FStoreWindow);
  FStoreWindow := TStoreWindow.CreateWindow(Source, UserCharactersDir, Installed);
  FStoreWindow.Show;
  SetForegroundWindow(FStoreWindow.Handle);
end;

procedure TAppController.PanelExit(Sender: TObject);
begin
  FWindow.Close;
end;

procedure TAppController.ApplyLanguage;
begin
  SetLanguage(LanguageFromCode(FSettings.Language));
  if CurrentLanguage = lgEnglish then
    PackLanguage := 'en'
  else
    PackLanguage := '';
  FGenerator.Language := LanguageCodes[CurrentLanguage];
  FUpdateText := '';
end;

procedure TAppController.UseLanguage(const ACode: string);
begin
  FSettings.Language := ACode;
  FSettings.Save;
  ApplyLanguage;
  FHints.SetPack(FPack);
  HideBubble;
  ApplyNames;
end;

procedure TAppController.PanelLanguage(Sender: TObject);
begin
  UseLanguage(LanguageCodes[FPanel.Language]);
  // The panel is made again in the new language and put back where it
  // was; not from inside its own event.
  TThread.ForceQueue(nil,
    procedure
    begin
      RebuildWindows;
      ShowPanel(FPanelPos);
    end);
end;

procedure TAppController.WelcomeLanguage(Sender: TObject);
begin
  UseLanguage(FSettings.Language);
  RebuildWindows;
end;

procedure TAppController.RebuildWindows;
var
  Tab: Integer;
  Open: Boolean;
begin
  // Windows read their texts when they are made, so they are made again.
  FreeAndNil(FPanel);
  FreeAndNil(FStoreWindow);
  Open := Assigned(FSettingsWindow) and FSettingsWindow.Visible;
  Tab := 0;
  if Assigned(FSettingsWindow) then
    Tab := FSettingsWindow.ActiveTab;
  FreeAndNil(FSettingsWindow);
  if Open then
  begin
    PanelSettings(nil);
    FSettingsWindow.ActiveTab := Tab;
  end;
end;

procedure TAppController.SettingsChanged(Sender: TObject);
begin
  // The settings object already holds the new values; put them to work.
  FSettings.Save;
  if LanguageFromCode(FSettings.Language) <> CurrentLanguage then
  begin
    ApplyLanguage;
    FHints.SetPack(FPack);
    HideBubble;
    // Not from inside an event of the window that is about to be freed.
    TThread.ForceQueue(nil, RebuildWindows);
  end;
  ApplyNames;
  FBehavior.Activity := FSettings.Activity;
  if FSettings.SizePercent <> FAppliedSize then
    RebuildSheet;
  if ReminderKey <> FAppliedReminders then
  begin
    FAppliedReminders := ReminderKey;
    FSinceReminder := 0;
  end;
  RefreshUI;
  WakeTimer;
end;

end.
