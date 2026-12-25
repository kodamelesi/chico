unit Chico.App.Pet;

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils, System.Types,
  Chico.App.Settings, Chico.Characters.Pack, Chico.Graphics.SpriteSheet,
  Chico.Graphics.Animator, Chico.Behavior.StateMachine, Chico.Hints.Provider,
  Chico.Shell.Taskbar, Chico.Shell.WindowTops, Chico.UI.PetWindow, Chico.UI.HintBubble;

type
  TPet = class;
  TPetTextEvent = function: string of object;
  TPetCountEvent = function(APet: TPet; AWindow: HWND): Integer of object;
  TPetPointEvent = procedure(APet: TPet; const AScreenPos: TPoint) of object;

  /// One character on screen: its window and bubble, its drawings, how it
  /// moves and what it says. The controller tells it about the world (the
  /// ground, whether the user is there, the clock) and it does the rest.
  TPet = class
  private
    FWindow: TPetWindow;
    FOwnsWindow: Boolean;
    FBubble: TBubbleWindow;
    FSettings: TSettings;
    FPack: TCharacterPack;
    FSheet: TSpriteSheet;
    FAnimator: TAnimator;
    FBehavior: TPetBehavior;
    FHints: THintProvider;
    FGround: TGround;
    FPerch: TLedge;        // the window top it is on, or falling onto; Window is 0 on the taskbar
    FPerchBounds: TRect;   // that window, when it was last looked at
    FPerchAge: Double;     // seconds since its top was last looked at
    FPerchHidden: Double;  // seconds the spot it stands on has been covered
    FRideLeft: Double;     // the window moved just now: follow it closely
    FDropping: Boolean;    // in free fall: lands on the first thing below
    FLeapWait: Double;     // seconds until it wants to be somewhere else
    FLeapPlanned: Boolean; // walking to where it will leap from
    FLeapLeft: Double;     // seconds until it gives that up
    FLeapFromX: Double;
    FLeapToX: Double;
    FLeapTo: HWND;         // the window it is going to; 0 for the taskbar
    FLeftBehind: HWND;     // the window it leapt off, not landed on again
    FScale: Double;
    FTopInset: Integer;
    FAppliedSize: Integer;
    FAppeared: Boolean;
    FAway: Boolean;
    FResting: Boolean;
    FFocused: Boolean;
    FHovering: Boolean;
    FDragging: Boolean;
    FTapped: Boolean;      // hopping after a click; speaks when it lands
    FCursor: TPoint;       // where the mouse was on the last update
    FCursorKnown: Boolean;
    FCursorZone: Integer;  // 0 far away, 1 in sight, 2 close
    FFollowing: Boolean;
    FFollowLeft: Double;
    FCursorRest: Double;   // seconds until it may follow or run again
    FBubbleTimed: Boolean;
    FBubbleTimeLeft: Double;
    FWaitLeft: Double;     // stands still this long, listening to another
    FVisiting: Boolean;    // walking over to another character
    FSinceTalk: Double;
    FNextTalk: Double;
    FDragOffset: TPoint;
    FShownPos: TPoint;
    FShownSource: TRect;
    FShownValid: Boolean;
    FOnWake: TNotifyEvent;
    FOnLook: TNotifyEvent;
    FOnContextMenu: TPetPointEvent;
    FOnEnvironmentChanged: TNotifyEvent;
    FOnHoverText: TPetTextEvent;
    FOnCountOthers: TPetCountEvent;
    procedure Wake;
    procedure UpdateBounds;
    procedure RebuildSheet;
    procedure SyncAnimation;
    procedure Render;
    procedure WatchCursor(ADelta: Double);
    procedure WatchPerch(ADelta: Double);
    function PerchRange(const ALedge: TLedge; out AMin, AMax: Double): Boolean;
    function VisibleLedges: TArray<TLedge>;
    function RefreshPerch: Boolean;
    procedure CatchPerch(ATolerance: Double);
    procedure LosePerch;
    procedure Settle;
    procedure Wander(ADelta: Double);
    function LeapPause: Double;
    function PlanLeap: Boolean;
    procedure Leap;
    function BubbleAnchor: TPoint;
    function TalkPause: Double;
    function GetSpeaking: Boolean;
    function GetFalling: Boolean;
    function GetMiddle: Double;
    function GetWidth: Integer;
    procedure SetAway(AValue: Boolean);
    procedure SetResting(AValue: Boolean);
    procedure SetFocused(AValue: Boolean);
    // Window events
    procedure WindowDragBegin(const AScreenPos: TPoint);
    procedure WindowDragMove(const AScreenPos: TPoint);
    procedure WindowDragEnd(Sender: TObject);
    procedure WindowHover(AHovering: Boolean);
    procedure WindowTap(Sender: TObject);
    procedure WindowContextMenu(const AScreenPos: TPoint);
    procedure WindowEnvironmentChanged(Sender: TObject);
    procedure WindowHandleRecreated(Sender: TObject);
  public
    /// A character in the application's main window, which is not owned.
    constructor Create(AWindow: TPetWindow; ASettings: TSettings);
    /// A character in a window of its own. The settings are never owned.
    constructor CreateBeside(ASettings: TSettings);
    destructor Destroy; override;
    /// The line it walks along. A change of display scale redraws it.
    procedure SetGround(const AGround: TGround);
    /// Becomes this character. Raises, and stays what it was, when the
    /// character's drawings cannot be used.
    procedure SetPack(APack: TCharacterPack);
    /// Lets go of the character it is, whose pack is about to be freed;
    /// SetPack must follow.
    procedure DropPack;
    /// Puts it on screen for the first time, somewhere along the ground.
    procedure Appear;
    /// One step of time. Not called while the user is away.
    procedure Update(ADelta: Double);
    /// Milliseconds until the next step is worth taking.
    function NextInterval: Integer;
    /// Counts towards its next remark of its own and makes it when due.
    procedure Chatter(AElapsed: Double);
    procedure ResetTalk;
    /// Shows a bubble; for ASeconds, or until hidden when that is zero.
    procedure Say(const AText: string; ASeconds: Double);
    procedure Hush;
    /// Free to stop for another character: on the ground, awake and not
    /// busy with the user or with something it is saying.
    function CanMeet: Boolean;
    /// On the same taskbar or the same window as AOther.
    function StandsWith(AOther: TPet): Boolean;
    /// On AWindow, or on its way there.
    function UsesWindow(AWindow: HWND): Boolean;
    /// Walks over to AOther, to stand beside it.
    procedure Visit(AOther: TPet);
    /// Turns to AOther and stands there for ASeconds.
    procedure TurnTo(AOther: TPet; ASeconds: Double);
    /// The size and liveliness in the settings have changed.
    procedure ApplySettings;
    /// The names in the settings have changed.
    procedure ApplyNames;
    function DisplayName: string;
    /// An icon of the character; zero when there is none. The caller owns it.
    function CreateIcon(ASize: Integer): HICON;
    procedure BringToTop;

    property Pack: TCharacterPack read FPack;
    property Hints: THintProvider read FHints;
    /// The user is busy with something full screen, or gone: nothing is shown.
    property Away: Boolean read FAway write SetAway;
    /// Asleep, because it was paused or nobody is at the computer.
    property Resting: Boolean read FResting write SetResting;
    /// Sits and keeps quiet while the user works against the clock.
    property Focused: Boolean read FFocused write SetFocused;
    property Dragging: Boolean read FDragging;
    property Hovering: Boolean read FHovering;
    property Tapped: Boolean read FTapped;
    property Speaking: Boolean read GetSpeaking;
    property Falling: Boolean read GetFalling;
    /// It has been drawn, so there is a place for a bubble to point at.
    property Shown: Boolean read FShownValid;
    /// Where it stands, in screen pixels.
    property Middle: Double read GetMiddle;
    property Width: Integer read GetWidth;

    /// Something changed that needs the next step soon.
    property OnWake: TNotifyEvent read FOnWake write FOnWake;
    /// It looks different: another character, or another size.
    property OnLook: TNotifyEvent read FOnLook write FOnLook;
    property OnContextMenu: TPetPointEvent read FOnContextMenu write FOnContextMenu;
    property OnEnvironmentChanged: TNotifyEvent read FOnEnvironmentChanged write FOnEnvironmentChanged;
    /// What to say when the mouse rests on it; empty for a line of its own.
    property OnHoverText: TPetTextEvent read FOnHoverText write FOnHoverText;
    /// How many other characters use a window; it leaves crowded ones alone.
    property OnCountOthers: TPetCountEvent read FOnCountOthers write FOnCountOthers;
  end;

const
  TimedBubbleSeconds = 8.0;

implementation

uses
  System.Math, Vcl.Forms;

const
  MotionInterval = 16;
  RestInterval = 1000;
  // Seconds between the character's own remarks, by activity setting.
  TalkMin: array[0..2] of Double = (20 * 60, 8 * 60, 3 * 60);
  TalkMax: array[0..2] of Double = (35 * 60, 15 * 60, 7 * 60);
  HopHeight = 0.45; // of the character's own height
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
  VisitWidths = 0.9;    // stops this far from a character it walks over to
  VisitPace = 1.2;
  GravityAt100Percent = 2400.0;
  // Standing on another application's window.
  PerchMinWidths = 1.5;     // the least room to walk, in character widths
  PerchOverhang = 0.25;     // how much of its drawing may stick out at the ends
  PerchDropTolerance = 0.3; // dropped this far below the edge, in heights, still counts
  PerchScanSeconds = 0.1;
  PerchHiddenSeconds = 0.4; // a menu or tooltip passing over does not topple it
  PerchRideSeconds = 0.5;
  PerchInterval = 50;
  // Leaping from one to another, or to the taskbar and back.
  LeapMin: array[0..2] of Double = (120, 45, 15); // seconds, by activity setting
  LeapMax: array[0..2] of Double = (300, 120, 45);
  LeapRetrySeconds = 5.0;
  LeapPlanSeconds = 30.0;
  LeapDownChance = 0.4;    // to the taskbar, when there are windows to go to as well
  LeapClearance = 0.35;    // height of the arc above the higher end, in heights
  LeapAcrossWidths = 4.0;  // the farthest it leaps sideways
  LeapRunWidths = 1.5;     // how far to the side it likes to start
  LeapPace = 1.3;

constructor TPet.Create(AWindow: TPetWindow; ASettings: TSettings);
begin
  inherited Create;
  FWindow := AWindow;
  FSettings := ASettings;
  FWindow.OnDragBegin := WindowDragBegin;
  FWindow.OnDragMove := WindowDragMove;
  FWindow.OnDragEnd := WindowDragEnd;
  FWindow.OnHover := WindowHover;
  FWindow.OnTap := WindowTap;
  FWindow.OnContextMenu := WindowContextMenu;
  FWindow.OnEnvironmentChanged := WindowEnvironmentChanged;
  FWindow.OnHandleRecreated := WindowHandleRecreated;

  FBubble := TBubbleWindow.Create(Application);
  FAnimator := TAnimator.Create;
  FBehavior := TPetBehavior.Create;
  FHints := THintProvider.Create;
end;

constructor TPet.CreateBeside(ASettings: TSettings);
begin
  Create(TPetWindow.Create(Application), ASettings);
  FOwnsWindow := True;
end;

destructor TPet.Destroy;
begin
  FWindow.OnHandleRecreated := nil;
  FWindow.OnEnvironmentChanged := nil;
  FWindow.OnHover := nil;
  FWindow.OnTap := nil;
  FWindow.OnDragBegin := nil;
  FWindow.OnDragMove := nil;
  FWindow.OnDragEnd := nil;
  FWindow.OnContextMenu := nil;
  // The main window belongs to Application and outlives GDI+, so
  // everything drawn with GDI+ is released here.
  FBubble.HideBubble;
  if FOwnsWindow then
  begin
    FBubble.Free;
    FWindow.Free;
  end;
  FSheet.Free;
  FHints.Free;
  FBehavior.Free;
  FAnimator.Free;
  inherited;
end;

procedure TPet.Wake;
begin
  if Assigned(FOnWake) then
    FOnWake(Self);
end;

{ The world }

procedure TPet.SetGround(const AGround: TGround);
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

procedure TPet.UpdateBounds;
var
  MinX, MaxX: Double;
begin
  if not Assigned(FSheet) then
    Exit;
  if (FPerch.Window <> 0) and PerchRange(FPerch, MinX, MaxX) then
    FBehavior.SetGround(MinX, MaxX, FPerch.Y)
  else
    FBehavior.SetGround(FGround.Left, FGround.Right - FSheet.CellWidth, FGround.Y);
end;

{ Standing on windows }

/// Where the character can be on a ledge. Its drawing has empty space on
/// both sides, so it may stick out a little.
function TPet.PerchRange(const ALedge: TLedge; out AMin, AMax: Double): Boolean;
var
  Width: Integer;
begin
  Width := FSheet.CellWidth;
  AMin := Max(FGround.Left, ALedge.Left - PerchOverhang * Width);
  AMax := Min(FGround.Right - Width, ALedge.Right - (1 - PerchOverhang) * Width);
  Result := AMin <= AMax;
end;

function TPet.VisibleLedges: TArray<TLedge>;
begin
  if not FSettings.OnWindows then
    Exit(nil);
  Result := QueryLedges(Round(PerchMinWidths * FSheet.CellWidth), FSheet.CellHeight - FTopInset);
end;

/// Lands on the highest window top below the feet, or on the taskbar when
/// there is none.
procedure TPet.CatchPerch(ATolerance: Double);
var
  Ledge: TLedge;
  MinX, MaxX: Double;
begin
  FPerch := Default(TLedge);
  for Ledge in VisibleLedges do
    if (Ledge.Window <> FLeftBehind) and (Ledge.Y >= FBehavior.Y - ATolerance) and (Ledge.Y < FGround.Y) and
      PerchRange(Ledge, MinX, MaxX) and (FBehavior.X >= MinX) and (FBehavior.X <= MaxX) and
      ((FPerch.Window = 0) or (Ledge.Y < FPerch.Y)) then
      FPerch := Ledge;
  if (FPerch.Window <> 0) and not QueryWindowBounds(FPerch.Window, FPerchBounds) then
    FPerch := Default(TLedge);
  FPerchAge := 0;
  FPerchHidden := 0;
  UpdateBounds;
end;

procedure TPet.LosePerch;
begin
  FDropping := True;
  CatchPerch(0);
  // The window may have gone full screen: have that looked at now.
  if Assigned(FOnEnvironmentChanged) then
    FOnEnvironmentChanged(Self);
end;

/// After a time out of sight: whatever happened to its window meanwhile,
/// it is found standing somewhere, not falling out of the sky.
procedure TPet.Settle;
begin
  if FDragging or not Assigned(FSheet) then
    Exit;
  FPerchAge := PerchScanSeconds;
  FPerchHidden := PerchHiddenSeconds;
  WatchPerch(0);
  if FBehavior.State = psFall then
  begin
    if FDropping then
      CatchPerch(0);
    FBehavior.Land;
  end;
  SyncAnimation;
end;

/// Looks up the stretch of its window the character is on. At the end of
/// one that has become shorter it is pushed along; False when there is
/// nothing left to stand on.
function TPet.RefreshPerch: Boolean;
var
  Ledge, Best: TLedge;
  MinX, MaxX, Distance, BestDistance: Double;
begin
  Best := Default(TLedge);
  BestDistance := FSheet.CellWidth / 2;
  for Ledge in VisibleLedges do
    if (Ledge.Window = FPerch.Window) and PerchRange(Ledge, MinX, MaxX) then
    begin
      Distance := Max(0, Max(MinX - FBehavior.X, FBehavior.X - MaxX));
      if Distance < BestDistance then
      begin
        Best := Ledge;
        BestDistance := Distance;
      end;
    end;
  Result := Best.Window <> 0;
  if Result then
  begin
    FPerch := Best;
    UpdateBounds;
  end;
end;

procedure TPet.WatchPerch(ADelta: Double);
var
  Bounds: TRect;
  Shift: TPoint;
  Moved, Gone: Boolean;
begin
  FRideLeft := Max(0, FRideLeft - ADelta);
  if FDragging then
    Exit;
  if FDropping then
  begin
    if FBehavior.State = psFall then
    begin
      // Windows may come and go below it while it falls.
      if not FBehavior.Rising then
        CatchPerch(0);
      Exit;
    end;
    FDropping := False;
    FLeftBehind := 0;
  end;
  if FPerch.Window = 0 then
    Exit;

  if not QueryWindowBounds(FPerch.Window, Bounds) then
  begin
    LosePerch;
    Exit;
  end;
  FPerchAge := FPerchAge + ADelta;
  Moved := Bounds <> FPerchBounds;
  if not Moved and (FPerchAge < PerchScanSeconds) then
    Exit;

  Gone := False;
  if Moved then
  begin
    // Rides along when the window is moved; when it is resized only the
    // height of its top matters.
    Shift := Bounds.TopLeft - FPerchBounds.TopLeft;
    if Bounds.Width <> FPerchBounds.Width then
      Shift.X := 0;
    FBehavior.Carry(Shift.X, Shift.Y);
    FPerch.Left := FPerch.Left + Shift.X;
    FPerch.Right := FPerch.Right + Shift.X;
    FPerch.Y := Bounds.Top;
    // Maximized, pulled out from under it, or moved where there is no room.
    Gone := (Bounds.Width <> FPerchBounds.Width) or (Bounds.Top >= FGround.Y) or
      (Bounds.Top - Screen.WorkAreaTop < FSheet.CellHeight - FTopInset) or
      (FPerch.Right <= FGround.Left) or (FPerch.Left >= FGround.Right);
    FPerchBounds := Bounds;
    FRideLeft := PerchRideSeconds;
  end;

  if RefreshPerch then
    FPerchHidden := 0
  else
  begin
    FPerchHidden := FPerchHidden + FPerchAge;
    if Gone or (FPerchHidden >= PerchHiddenSeconds) then
      LosePerch
    else
      UpdateBounds;
  end;
  FPerchAge := 0;
end;

function TPet.LeapPause: Double;
var
  Pace: Integer;
begin
  Pace := EnsureRange(FSettings.Activity, 0, 2);
  Result := LeapMin[Pace] + Random * (LeapMax[Pace] - LeapMin[Pace]);
end;

/// Now and then goes from the taskbar to a window, from one window to
/// another, or back down.
procedure TPet.Wander(ADelta: Double);
begin
  if FLeapWait = 0 then
    FLeapWait := LeapPause;
  FLeapWait := Max(0.001, FLeapWait - ADelta);

  if FResting or FFocused or FDragging or FDropping or FTapped or FFollowing or FVisiting or
    FBehavior.Held or not (FBehavior.State in [psIdle, psWalk, psSit]) then
  begin
    FLeapPlanned := False;
    Exit;
  end;

  if not FLeapPlanned then
  begin
    // Running from the mouse comes first.
    if (FLeapWait > 0.001) or FBehavior.Heading then
      Exit;
    if not PlanLeap then
    begin
      FLeapWait := LeapRetrySeconds;
      Exit;
    end;
  end;

  FLeapLeft := FLeapLeft - ADelta;
  if Abs(FBehavior.X - FLeapFromX) < 2 then
    Leap
  else if FLeapLeft <= 0 then
  begin
    FLeapPlanned := False;
    FLeapWait := LeapRetrySeconds;
  end
  else if not FBehavior.Heading then
    FBehavior.WalkTo(FLeapFromX, LeapPace);
end;

/// Picks somewhere else to be, a spot to land on there and one to leap from.
function TPet.PlanLeap: Boolean;
var
  Ledge: TLedge;
  Targets: TArray<TLedge>;
  Target: TLedge;
  HereMin, HereMax, MinX, MaxX, Reach, Run: Double;
  Others: Integer;
begin
  Result := False;
  if (FPerch.Window = 0) or not PerchRange(FPerch, HereMin, HereMax) then
  begin
    HereMin := FGround.Left;
    HereMax := FGround.Right - FSheet.CellWidth;
  end;
  Reach := LeapAcrossWidths * FSheet.CellWidth;

  Targets := nil;
  for Ledge in VisibleLedges do
    if (Ledge.Window <> FPerch.Window) and (Ledge.Y < FGround.Y) and PerchRange(Ledge, MinX, MaxX) and
      (MinX <= HereMax + Reach) and (MaxX >= HereMin - Reach) then
    begin
      Others := 0;
      if Assigned(FOnCountOthers) then
        Others := FOnCountOthers(Self, Ledge.Window);
      if Ledge.Right - Ledge.Left >= (Others + 1) * PerchMinWidths * FSheet.CellWidth then
        Targets := Targets + [Ledge];
    end;

  if (FPerch.Window <> 0) and ((Targets = nil) or (Random < LeapDownChance)) then
  begin
    Target := Default(TLedge);
    MinX := FGround.Left;
    MaxX := FGround.Right - FSheet.CellWidth;
  end
  else if Targets <> nil then
  begin
    Target := Targets[Random(Length(Targets))];
    PerchRange(Target, MinX, MaxX);
  end
  else
    Exit;

  MinX := Max(MinX, HereMin - Reach);
  MaxX := Min(MaxX, HereMax + Reach);
  // Not on the very edge, where the slightest movement would make it miss.
  Run := (MaxX - MinX) * 0.15;
  FLeapToX := MinX + Run + Random * (MaxX - MinX - 2 * Run);
  Run := LeapRunWidths * FSheet.CellWidth;
  if FLeapToX < FBehavior.X then
    Run := -Run;
  FLeapFromX := EnsureRange(FLeapToX - Run, HereMin, HereMax);
  FLeapTo := Target.Window;
  FLeapLeft := LeapPlanSeconds;
  FLeapPlanned := True;
  Result := True;
end;

procedure TPet.Leap;
var
  Ledge: TLedge;
  MinX, MaxX: Double;
  Y: Integer;
  Found: Boolean;
begin
  FLeapPlanned := False;
  FLeapWait := LeapRetrySeconds;
  // The window may have been moved or closed since it set off.
  Y := FGround.Y;
  Found := FLeapTo = 0;
  if not Found then
    for Ledge in VisibleLedges do
      if (Ledge.Window = FLeapTo) and PerchRange(Ledge, MinX, MaxX) and
        (FLeapToX >= MinX) and (FLeapToX <= MaxX) then
      begin
        Y := Ledge.Y;
        Found := True;
      end;
  if not Found or not FBehavior.LeapTo(FLeapToX, Y, LeapClearance * (FSheet.CellHeight - FTopInset)) then
    Exit;

  FLeapWait := LeapPause;
  FLeftBehind := FPerch.Window;
  FPerch := Default(TLedge);
  FDropping := True;
  UpdateBounds;
end;

function TPet.UsesWindow(AWindow: HWND): Boolean;
begin
  Result := (FPerch.Window = AWindow) or
    ((FLeapPlanned or FDropping) and (FLeapTo = AWindow));
end;

function TPet.StandsWith(AOther: TPet): Boolean;
begin
  Result := FPerch.Window = AOther.FPerch.Window;
end;

procedure TPet.SetAway(AValue: Boolean);
begin
  FAway := AValue;
  if FAway then
  begin
    Hush;
    FWindow.HideWindow;
  end
  else
  begin
    Settle;
    FShownValid := False;
    Render;
    FWindow.ShowNoActivate;
  end;
end;

procedure TPet.SetResting(AValue: Boolean);
begin
  FResting := AValue;
  FBehavior.Asleep := AValue;
end;

procedure TPet.SetFocused(AValue: Boolean);
begin
  FFocused := AValue;
  FBehavior.Focused := AValue;
end;

procedure TPet.BringToTop;
begin
  FWindow.BringToTop;
end;

{ Character }

procedure TPet.RebuildSheet;
var
  Idle: TAnimDef;
  UserScale: Double;
begin
  Hush;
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
  if Assigned(FOnLook) then
    FOnLook(Self);
end;

procedure TPet.SetPack(APack: TCharacterPack);
var
  Previous: TCharacterPack;
begin
  Previous := FPack;
  FPack := APack;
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
end;

procedure TPet.DropPack;
begin
  FPack := nil;
end;

procedure TPet.Appear;
begin
  FBehavior.Activity := FSettings.Activity;
  FBehavior.PlaceRandomly;
  SyncAnimation;
  Render;
  FWindow.ShowNoActivate;
  FAppeared := True;
end;

procedure TPet.ApplySettings;
begin
  FBehavior.Activity := FSettings.Activity;
  if FSettings.SizePercent <> FAppliedSize then
    RebuildSheet;
  if not FSettings.OnWindows then
  begin
    FLeapPlanned := False;
    if FPerch.Window <> 0 then
      LosePerch;
  end;
end;

function TPet.DisplayName: string;
begin
  Result := FSettings.PetName(FPack.Id, FPack.Name);
end;

procedure TPet.ApplyNames;
begin
  FHints.UserName := FSettings.UserName;
  FHints.PetName := DisplayName;
end;

function TPet.CreateIcon(ASize: Integer): HICON;
begin
  Result := FSheet.CreateIcon(FPack.Animation(akIdle).Row, 0, ASize);
end;

{ Time }

procedure TPet.Update(ADelta: Double);
begin
  if FBubble.IsShowing and FBubbleTimed then
  begin
    FBubbleTimeLeft := FBubbleTimeLeft - ADelta;
    if FBubbleTimeLeft <= 0 then
      Hush;
  end;

  WatchPerch(ADelta);
  FWaitLeft := Max(0, FWaitLeft - ADelta);
  // The character stands still while it has the user's attention, or
  // another character's.
  FBehavior.Held := FHovering or FBubble.IsShowing or (FWaitLeft > 0);
  WatchCursor(ADelta);
  Wander(ADelta);
  FBehavior.Update(ADelta);
  if not FBehavior.Heading then
    FVisiting := False;
  SyncAnimation;
  FAnimator.Advance(ADelta);
  Render;

  // Back on the ground after a click: now it says its line.
  if FTapped and (FBehavior.State <> psFall) then
  begin
    FTapped := False;
    FSinceTalk := 0;
    if FHovering then
      Say(FHints.NextHoverText, 0)
    else
      Say(FHints.NextHoverText, TimedBubbleSeconds);
  end;
end;

function TPet.NextInterval: Integer;
begin
  // Fast only while something on screen is changing; a resting character
  // costs a wake-up per animation frame at most.
  if FBehavior.IsMoving or (FRideLeft > 0) then
    Exit(MotionInterval);
  Result := FAnimator.FrameInterval;
  if Result = 0 then
    Result := RestInterval;
  if FCursorZone > 0 then
    Result := Min(Result, WatchInterval);
  // The window under it may be moved at any time.
  if FPerch.Window <> 0 then
    Result := Min(Result, PerchInterval);
  if (FBubble.IsShowing and FBubbleTimed) or (FWaitLeft > 0) then
    Result := Min(Result, 250);
  Result := EnsureRange(Result, MotionInterval, RestInterval);
end;

procedure TPet.WatchCursor(ADelta: Double);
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

  if FResting or FDragging or FTapped or FBehavior.Held or FFocused or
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
        FLeapPlanned := False;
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

{ Talking }

function TPet.TalkPause: Double;
var
  Pace: Integer;
begin
  if FSettings.TalkSeconds > 0 then
    Exit(FSettings.TalkSeconds);
  Pace := EnsureRange(FSettings.Activity, 0, 2);
  Result := TalkMin[Pace] + Random * (TalkMax[Pace] - TalkMin[Pace]);
end;

procedure TPet.Chatter(AElapsed: Double);
begin
  if FNextTalk = 0 then
    FNextTalk := TalkPause;
  FSinceTalk := FSinceTalk + AElapsed;
  if (FSinceTalk >= FNextTalk) and not FAway and not FDragging and (FBehavior.State <> psFall) and
    not FBubble.IsShowing and not FHovering then
  begin
    FSinceTalk := 0;
    FNextTalk := TalkPause;
    Say(FHints.NextSpokenText, TimedBubbleSeconds);
  end;
end;

procedure TPet.ResetTalk;
begin
  FSinceTalk := 0;
end;

function TPet.BubbleAnchor: TPoint;
begin
  Result := Point(FShownPos.X + FSheet.CellWidth div 2, FShownPos.Y + FTopInset);
end;

procedure TPet.Say(const AText: string; ASeconds: Double);
begin
  if (AText = '') or not FShownValid then
    Exit;
  FBubble.ShowText(AText, BubbleAnchor, FGround.Dpi, FGround.Left, FGround.Right, Screen.WorkAreaTop);
  FBubbleTimed := ASeconds > 0;
  FBubbleTimeLeft := ASeconds;
  Wake;
end;

procedure TPet.Hush;
begin
  FBubble.HideBubble;
  FBubbleTimed := False;
end;

function TPet.CanMeet: Boolean;
begin
  Result := FShownValid and not FAway and not FResting and not FFocused and not FDragging and
    not FTapped and not FHovering and not FFollowing and not FBubble.IsShowing and (FWaitLeft <= 0) and
    (FBehavior.State in [psIdle, psWalk, psSit]) and (FVisiting or not FBehavior.Heading);
end;

procedure TPet.Visit(AOther: TPet);
var
  Side: Integer;
begin
  Side := Sign(AOther.Middle - Middle);
  if Side = 0 then
    Exit;
  FBehavior.WalkTo(AOther.Middle - Side * VisitWidths * FSheet.CellWidth - FSheet.CellWidth / 2, VisitPace);
  FVisiting := FBehavior.Heading;
end;

procedure TPet.TurnTo(AOther: TPet; ASeconds: Double);
begin
  FVisiting := False;
  FBehavior.StopAndFace(Sign(AOther.Middle - Middle));
  FWaitLeft := ASeconds;
  FBehavior.Held := True;
  Wake;
end;

function TPet.GetMiddle: Double;
begin
  Result := FBehavior.X + FSheet.CellWidth / 2;
end;

function TPet.GetWidth: Integer;
begin
  Result := FSheet.CellWidth;
end;

function TPet.GetSpeaking: Boolean;
begin
  Result := FBubble.IsShowing;
end;

function TPet.GetFalling: Boolean;
begin
  Result := FBehavior.State = psFall;
end;

{ Drawing }

procedure TPet.SyncAnimation;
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

procedure TPet.Render;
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
  if FBubble.IsShowing and (Position <> FShownPos) then
  begin
    FShownPos := Position;
    FBubble.Follow(BubbleAnchor);
  end;
  FShownPos := Position;
  FShownSource := Source;
  FShownValid := True;
end;

{ Window events }

procedure TPet.WindowDragBegin(const AScreenPos: TPoint);
begin
  FDragging := True;
  FTapped := False;
  FHovering := False;
  Hush;
  FDragOffset := AScreenPos - FShownPos;
  FBehavior.BeginDrag;
  FDropping := False;
  FLeapPlanned := False;
  FLeftBehind := 0;
  FPerch := Default(TLedge);
  UpdateBounds;
  Wake;
end;

procedure TPet.WindowDragMove(const AScreenPos: TPoint);
begin
  // Drawn at once, not on the next step, so the character keeps up with
  // the mouse.
  FBehavior.DragTo(AScreenPos.X - FDragOffset.X,
    AScreenPos.Y - FDragOffset.Y + FSheet.CellHeight - Round(FPack.FootOffset * FScale));
  SyncAnimation;
  Render;
end;

procedure TPet.WindowDragEnd(Sender: TObject);
begin
  FDragging := False;
  FBehavior.EndDrag;
  if FBehavior.State = psFall then
  begin
    FDropping := True;
    CatchPerch(PerchDropTolerance * FSheet.CellHeight);
  end;
  Wake;
end;

procedure TPet.WindowHover(AHovering: Boolean);
var
  Text: string;
begin
  FHovering := AHovering and not FDragging;
  if FHovering then
  begin
    // A reminder that is already up is left alone.
    if not FBubble.IsShowing and (FBehavior.State <> psFall) and not FTapped then
    begin
      Text := '';
      if Assigned(FOnHoverText) then
        Text := FOnHoverText;
      if Text = '' then
        Text := FHints.NextHoverText;
      Say(Text, 0);
    end;
  end
  else if FBubble.IsShowing and not FBubbleTimed then
    Hush;
  Wake;
end;

procedure TPet.WindowTap(Sender: TObject);
begin
  // A click makes it hop; the line follows when it lands, so the bubble
  // is not in the way of the jump.
  if FAway or FDragging or not FShownValid then
    Exit;
  if not FBehavior.Hop((FSheet.CellHeight - FTopInset) * HopHeight) then
    Exit;
  FTapped := True;
  Hush;
  Wake;
end;

procedure TPet.WindowContextMenu(const AScreenPos: TPoint);
begin
  if Assigned(FOnContextMenu) then
    FOnContextMenu(Self, AScreenPos);
end;

procedure TPet.WindowEnvironmentChanged(Sender: TObject);
begin
  if Assigned(FOnEnvironmentChanged) then
    FOnEnvironmentChanged(Self);
end;

procedure TPet.WindowHandleRecreated(Sender: TObject);
begin
  FShownValid := False;
  if Assigned(FSheet) and FAppeared then
    Render;
end;

end.
