unit Chico.Behavior.StateMachine;

interface

type
  TPetState = (psIdle, psWalk, psSit, psSleep, psDrag, psFall);

  /// Decides what the character does and where it is. Knows nothing about
  /// windows or drawing: X is the left edge of the character and Y the line
  /// its feet stand on, both in screen pixels.
  TPetBehavior = class
  private
    FState: TPetState;
    FX: Double;
    FY: Double;
    FDirection: Integer;
    FMinX: Double;
    FMaxX: Double;
    FGroundY: Double;
    FTimeLeft: Double;
    FVelocityX: Double;    // in the air only
    FVelocityY: Double;
    FWalkSpeed: Double;
    FGravity: Double;
    FActivity: Integer;
    FHeld: Boolean;
    FAsleep: Boolean;
    FHeading: Boolean;     // walking to FTargetX, not just strolling
    FTargetX: Double;
    FPace: Double;
    FFocused: Boolean;
    procedure Enter(AState: TPetState);
    procedure ChooseNext;
    procedure SetAsleep(AValue: Boolean);
    procedure SetActivity(AValue: Integer);
    procedure SetFocused(AValue: Boolean);
    function GetRising: Boolean;
  public
    constructor Create;
    /// The strip the character may walk on. Called again whenever the
    /// taskbar, the resolution or the character's size changes.
    procedure SetGround(AMinX, AMaxX, AGroundY: Double);
    /// Moves the character along with what it stands on. SetGround follows
    /// with the new place of the ground.
    procedure Carry(ADeltaX, ADeltaY: Double);
    /// Puts the character on the ground at a random spot.
    procedure PlaceRandomly;
    procedure Update(ADelta: Double);
    procedure BeginDrag;
    procedure DragTo(AX, AY: Double);
    procedure EndDrag;
    /// A small jump on the spot, AHeight pixels high. Returns False when the
    /// character is not standing on the ground or is asleep.
    function Hop(AHeight: Double): Boolean;
    /// Leaps in an arc that comes down at AX, AY, rising AClearance above
    /// the higher of the two ends. Where it lands is up to SetGround, which
    /// may be called on the way. Returns False when it cannot jump now.
    function LeapTo(AX, AY, AClearance: Double): Boolean;
    /// Ends a fall or a leap at once, on the ground.
    procedure Land;
    /// Walks to AX at APace times its usual speed and stops there. Ignored
    /// while it is asleep, held, dragged or in the air.
    procedure WalkTo(AX, APace: Double);
    /// Turns to face right (1) or left (-1) while standing or sitting.
    procedure Face(ADirection: Integer);
    /// True while the position changes every frame.
    function IsMoving: Boolean;
    property State: TPetState read FState;
    /// In the air and still on the way up.
    property Rising: Boolean read GetRising;
    property X: Double read FX;
    property Y: Double read FY;
    /// 1 when facing right, -1 when facing left.
    property Direction: Integer read FDirection;
    /// True while it is on its way to the spot given to WalkTo.
    property Heading: Boolean read FHeading;
    property WalkSpeed: Double read FWalkSpeed write FWalkSpeed;
    property Gravity: Double read FGravity write FGravity;
    /// How often it goes for a walk: 0 rarely, 1 normally, 2 often.
    property Activity: Integer read FActivity write SetActivity;
    /// While held the character stands still and stays in its state; used
    /// while the mouse is over it or it is saying something.
    property Held: Boolean read FHeld write FHeld;
    /// Stops walking and looks the given way (1 right, -1 left).
    procedure StopAndFace(ADirection: Integer);
    /// While focused it sits and waits instead of wandering about; used
    /// while the user is working against the clock.
    property Focused: Boolean read FFocused write SetFocused;
    /// While asleep the character sleeps until woken; used for "pause".
    property Asleep: Boolean read FAsleep write SetAsleep;
  end;

implementation

uses
  System.Math;

const
  WalkChance: array[0..2] of Double = (0.20, 0.45, 0.75);
  IdleMin: array[0..2] of Double = (8, 3, 1.5);
  IdleMax: array[0..2] of Double = (20, 9, 4);
  SitChance = 0.25;
  SleepAfterSitChance = 0.35;

function RandomBetween(AMin, AMax: Double): Double;
begin
  Result := AMin + Random * (AMax - AMin);
end;

constructor TPetBehavior.Create;
begin
  inherited;
  FDirection := 1;
  FActivity := 1;
  FWalkSpeed := 60;
  FGravity := 2400;
  Enter(psIdle);
end;

procedure TPetBehavior.SetActivity(AValue: Integer);
begin
  FActivity := EnsureRange(AValue, 0, 2);
end;

procedure TPetBehavior.SetAsleep(AValue: Boolean);
begin
  if FAsleep = AValue then
    Exit;
  FAsleep := AValue;
  if FAsleep then
  begin
    if FState in [psIdle, psWalk, psSit] then
      Enter(psSleep);
  end
  else if FState = psSleep then
    if FFocused then
      Enter(psSit)
    else
      Enter(psIdle);
end;

procedure TPetBehavior.SetFocused(AValue: Boolean);
begin
  if FFocused = AValue then
    Exit;
  FFocused := AValue;
  if FAsleep then
    Exit;
  if FFocused then
  begin
    if FState in [psIdle, psWalk] then
      Enter(psSit);
  end
  else if FState = psSit then
    Enter(psWalk); // stretches its legs
end;

procedure TPetBehavior.SetGround(AMinX, AMaxX, AGroundY: Double);
begin
  FMinX := AMinX;
  FMaxX := Max(AMinX, AMaxX);
  FGroundY := AGroundY;
  FTargetX := EnsureRange(FTargetX, FMinX, FMaxX);
  if FState = psDrag then
    Exit;
  FX := EnsureRange(FX, FMinX, FMaxX);
  if GetRising then
    Exit; // a leap starts below the ground it is meant for
  if FY > FGroundY then
    FY := FGroundY // the ground rose: step up onto it
  else if (FY < FGroundY) and (FState <> psFall) then
    Enter(psFall); // the ground dropped away
end;

procedure TPetBehavior.Carry(ADeltaX, ADeltaY: Double);
begin
  if FState = psDrag then
    Exit;
  FX := FX + ADeltaX;
  FY := FY + ADeltaY;
  FTargetX := FTargetX + ADeltaX;
end;

procedure TPetBehavior.PlaceRandomly;
begin
  FX := RandomBetween(FMinX, FMaxX);
  FY := FGroundY;
  Enter(psIdle);
end;

procedure TPetBehavior.Enter(AState: TPetState);
var
  Margin: Double;
begin
  FState := AState;
  FHeading := False;
  case AState of
    psIdle:
      FTimeLeft := RandomBetween(IdleMin[FActivity], IdleMax[FActivity]);
    psWalk:
      begin
        FTimeLeft := RandomBetween(2, 6);
        // Near an edge it walks back towards the middle.
        Margin := (FMaxX - FMinX) * 0.15;
        if FX < FMinX + Margin then
          FDirection := 1
        else if FX > FMaxX - Margin then
          FDirection := -1
        else if Random < 0.5 then
          FDirection := 1
        else
          FDirection := -1;
      end;
    psSit:
      FTimeLeft := RandomBetween(6, 15);
    psSleep:
      FTimeLeft := RandomBetween(20, 60);
    psFall:
      begin
        FVelocityX := 0;
        FVelocityY := 0;
      end;
  end;
end;

procedure TPetBehavior.ChooseNext;
var
  Roll: Double;
begin
  if FFocused then
  begin
    Enter(psSit);
    Exit;
  end;
  case FState of
    psIdle:
      begin
        Roll := Random;
        if Roll < WalkChance[FActivity] then
          Enter(psWalk)
        else if Roll < WalkChance[FActivity] + SitChance then
          Enter(psSit)
        else
          Enter(psIdle);
      end;
    psSit:
      if Random < SleepAfterSitChance then
        Enter(psSleep)
      else
        Enter(psIdle);
  else
    Enter(psIdle);
  end;
end;

procedure TPetBehavior.Update(ADelta: Double);
var
  Step: Double;
begin
  case FState of
    psDrag:
      Exit;
    psFall:
      begin
        FVelocityY := FVelocityY + FGravity * ADelta;
        FX := FX + FVelocityX * ADelta;
        FY := FY + FVelocityY * ADelta;
        if (FY >= FGroundY) and (FVelocityY >= 0) then
          Land;
        Exit;
      end;
  end;

  if FAsleep then
    Exit;

  if FHeld then
  begin
    if FState = psWalk then
      Enter(psIdle);
    Exit;
  end;

  if (FState = psWalk) and FHeading then
  begin
    Step := FWalkSpeed * FPace * ADelta;
    if Abs(FTargetX - FX) <= Step then
    begin
      FX := FTargetX;
      Enter(psIdle);
      Exit;
    end;
    FDirection := Sign(FTargetX - FX);
    FX := FX + FDirection * Step;
  end
  else if FState = psWalk then
  begin
    FX := FX + FDirection * FWalkSpeed * ADelta;
    if FX <= FMinX then
    begin
      FX := FMinX;
      FDirection := 1;
    end
    else if FX >= FMaxX then
    begin
      FX := FMaxX;
      FDirection := -1;
    end;
  end;

  FTimeLeft := FTimeLeft - ADelta;
  if FTimeLeft <= 0 then
    ChooseNext;
end;

procedure TPetBehavior.BeginDrag;
begin
  FState := psDrag;
end;

procedure TPetBehavior.DragTo(AX, AY: Double);
begin
  if FState <> psDrag then
    Exit;
  FX := AX;
  FY := AY;
end;

procedure TPetBehavior.EndDrag;
begin
  if FState <> psDrag then
    Exit;
  FX := EnsureRange(FX, FMinX, FMaxX);
  if FY >= FGroundY then
  begin
    FY := FGroundY;
    if FAsleep then
      Enter(psSleep)
    else
      Enter(psIdle);
  end
  else
    Enter(psFall);
end;

procedure TPetBehavior.WalkTo(AX, APace: Double);
begin
  if not (FState in [psIdle, psWalk, psSit]) or FAsleep or FHeld then
    Exit;
  AX := EnsureRange(AX, FMinX, FMaxX);
  if Abs(AX - FX) < 1 then
    Exit;
  if not FHeading then
  begin
    FState := psWalk;
    FTimeLeft := 8; // gives up if it never gets there
  end;
  FHeading := True;
  FTargetX := AX;
  FPace := Max(APace, 0.1);
  FDirection := Sign(AX - FX);
end;

procedure TPetBehavior.StopAndFace(ADirection: Integer);
begin
  if FState = psWalk then
    Enter(psIdle);
  Face(ADirection);
end;

procedure TPetBehavior.Face(ADirection: Integer);
begin
  if (FState in [psIdle, psSit]) and not FAsleep and (ADirection <> 0) then
    FDirection := Sign(ADirection);
end;

function TPetBehavior.Hop(AHeight: Double): Boolean;
begin
  Result := (FState in [psIdle, psWalk, psSit]) and not FAsleep and (AHeight > 0) and (FGravity > 0);
  if not Result then
    Exit;
  Enter(psFall);
  FVelocityY := -Sqrt(2 * FGravity * AHeight);
end;

function TPetBehavior.LeapTo(AX, AY, AClearance: Double): Boolean;
var
  Apex, Rise, Drop: Double;
begin
  Result := (FState in [psIdle, psWalk, psSit]) and not FAsleep and not FHeld and
    (AClearance > 0) and (FGravity > 0);
  if not Result then
    Exit;
  Apex := Min(FY, AY) - AClearance;
  Rise := Sqrt(2 * (FY - Apex) / FGravity);
  Drop := Sqrt(2 * (AY - Apex) / FGravity);
  if Abs(AX - FX) >= 1 then
    FDirection := Sign(AX - FX);
  Enter(psFall);
  FVelocityY := -FGravity * Rise;
  FVelocityX := (AX - FX) / (Rise + Drop);
end;

procedure TPetBehavior.Land;
begin
  if FState <> psFall then
    Exit;
  FX := EnsureRange(FX, FMinX, FMaxX);
  FY := FGroundY;
  if FAsleep then
    Enter(psSleep)
  else
    Enter(psIdle);
end;

function TPetBehavior.GetRising: Boolean;
begin
  Result := (FState = psFall) and (FVelocityY < 0);
end;

function TPetBehavior.IsMoving: Boolean;
begin
  Result := FState in [psWalk, psDrag, psFall];
end;

end.
