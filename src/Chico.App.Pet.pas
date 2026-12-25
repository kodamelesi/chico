unit Chico.App.Pet;

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils, System.Types,
  Chico.App.Settings, Chico.Characters.Pack, Chico.Graphics.SpriteSheet,
  Chico.Graphics.Animator, Chico.Behavior.StateMachine, Chico.Hints.Provider,
  Chico.Shell.Taskbar, Chico.UI.PetWindow, Chico.UI.HintBubble;

type
  TPet = class;
  TPetTextEvent = function: string of object;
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
    procedure Wake;
    procedure UpdateBounds;
    procedure RebuildSheet;
    procedure SyncAnimation;
    procedure Render;
    procedure WatchCursor(ADelta: Double);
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
begin
  if Assigned(FSheet) then
    FBehavior.SetGround(FGround.Left, FGround.Right - FSheet.CellWidth, FGround.Y);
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

  FWaitLeft := Max(0, FWaitLeft - ADelta);
  // The character stands still while it has the user's attention, or
  // another character's.
  FBehavior.Held := FHovering or FBubble.IsShowing or (FWaitLeft > 0);
  WatchCursor(ADelta);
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
  if FBehavior.IsMoving then
    Exit(MotionInterval);
  Result := FAnimator.FrameInterval;
  if Result = 0 then
    Result := RestInterval;
  if FCursorZone > 0 then
    Result := Min(Result, WatchInterval);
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

procedure TPet.Say(const AText: string; ASeconds: Double);
var
  Anchor: TPoint;
begin
  if (AText = '') or not FShownValid then
    Exit;
  Anchor := Point(FShownPos.X + FSheet.CellWidth div 2, FShownPos.Y + FTopInset);
  FBubble.ShowText(AText, Anchor, FGround.Dpi, FGround.Left, FGround.Right);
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
