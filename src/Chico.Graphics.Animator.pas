unit Chico.Graphics.Animator;

interface

uses
  Chico.Characters.Pack;

type
  /// Steps through the frames of one animation as time passes.
  TAnimator = class
  private
    FAnimation: TAnimDef;
    FFrame: Integer;
    FElapsed: Double;
    FPlaying: Boolean;
  public
    /// Starts AAnimation from its first frame. Asking for the animation
    /// that is already playing leaves it running.
    procedure Play(const AAnimation: TAnimDef);
    procedure Reset;
    procedure Advance(ADelta: Double);
    /// Milliseconds between frames, or 0 when the animation stands still.
    function FrameInterval: Integer;
    property Animation: TAnimDef read FAnimation;
    property Frame: Integer read FFrame;
  end;

implementation

procedure TAnimator.Play(const AAnimation: TAnimDef);
begin
  if FPlaying and (AAnimation.Row = FAnimation.Row) then
    Exit;
  FAnimation := AAnimation;
  FFrame := 0;
  FElapsed := 0;
  FPlaying := True;
end;

procedure TAnimator.Reset;
begin
  FPlaying := False;
  FFrame := 0;
  FElapsed := 0;
end;

procedure TAnimator.Advance(ADelta: Double);
var
  FrameTime: Double;
begin
  if not FPlaying or (FAnimation.Frames < 2) or (FAnimation.Fps <= 0) then
    Exit;
  FrameTime := 1 / FAnimation.Fps;
  FElapsed := FElapsed + ADelta;
  while FElapsed >= FrameTime do
  begin
    FElapsed := FElapsed - FrameTime;
    FFrame := (FFrame + 1) mod FAnimation.Frames;
  end;
end;

function TAnimator.FrameInterval: Integer;
begin
  if not FPlaying or (FAnimation.Frames < 2) or (FAnimation.Fps <= 0) then
    Exit(0);
  Result := Round(1000 / FAnimation.Fps);
end;

end.
