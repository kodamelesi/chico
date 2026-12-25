unit Chico.UI.HintBubble;

interface

uses
  Winapi.Windows, System.Classes, System.Types,
  Chico.UI.LayeredForm, Chico.Graphics.LayeredSurface;

type
  /// Speech bubble shown above the character. Every pixel of it lets the
  /// mouse through, so it never gets in the way of what is underneath.
  TBubbleWindow = class(TLayeredForm)
  private
    FSurface: TLayeredSurface;
    FOffset: TPoint; // of the window from the anchor
    FMinY: Integer;
  public
    constructor Create(AOwner: TComponent); override;
    /// Shows AText in a bubble whose tail points at AAnchor (the top centre
    /// of the character, in screen pixels), kept between AMinX and AMaxX
    /// and below AMinY.
    procedure ShowText(const AText: string; const AAnchor: TPoint; ADpi, AMinX, AMaxX, AMinY: Integer);
    /// Keeps a bubble that is showing with the character as it moves.
    procedure Follow(const AAnchor: TPoint);
    procedure HideBubble;
  end;

implementation

uses
  System.SysUtils, System.Math, Winapi.GDIPAPI, Winapi.GDIPOBJ;

constructor TBubbleWindow.Create(AOwner: TComponent);
begin
  inherited;
  ClickThrough := True;
end;

procedure TBubbleWindow.ShowText(const AText: string; const AAnchor: TPoint;
  ADpi, AMinX, AMaxX, AMinY: Integer);
var
  Scale, MaxTextWidth, Zero, Tall: Single;
  X0, Y0, X1, Y1, Diameter, TailCenter, TailHalf, TailTip: Single;
  Family: TGPFontFamily;
  Font: TGPFont;
  Format: TGPStringFormat;
  Probe: TLayeredSurface;
  View: TGPBitmap;
  Graphics: TGPGraphics;
  Path: TGPGraphicsPath;
  Fill, Ink: TGPSolidBrush;
  Border: TGPPen;
  TextBounds: TGPRectF;
  TextWidth, TextHeight, Pad, TailHeight, TailWidth, Radius: Integer;
  Width, BodyHeight, Height, Left, Top, TailX: Integer;
begin
  Scale := ADpi / 96;
  MaxTextWidth := 240 * Scale;
  Zero := 0;
  Tall := 10000;

  Family := TGPFontFamily.Create('Segoe UI');
  Font := TGPFont.Create(Family, 13 * Scale, FontStyleRegular, UnitPixel);
  Format := TGPStringFormat.Create;
  try
    // Measure first: the surface is made exactly as large as the text needs.
    Probe := TLayeredSurface.Create(1, 1);
    View := Probe.CreateView;
    Graphics := TGPGraphics.Create(View);
    try
      Graphics.SetTextRenderingHint(TextRenderingHintAntiAlias);
      Graphics.MeasureString(AText, -1, Font, MakeRect(Zero, Zero, MaxTextWidth, Tall),
        Format, TextBounds);
    finally
      Graphics.Free;
      View.Free;
      Probe.Free;
    end;

    TextWidth := Ceil(TextBounds.Width);
    TextHeight := Ceil(TextBounds.Height);
    Pad := Round(10 * Scale);
    TailHeight := Round(8 * Scale);
    TailWidth := Round(7 * Scale);
    Radius := Round(9 * Scale);
    Width := TextWidth + 2 * Pad + 2;
    BodyHeight := TextHeight + 2 * Pad;
    Height := BodyHeight + TailHeight + 2;

    // Centred over the character, pushed back inside the screen when it
    // would stick out; the tail keeps pointing at the character.
    Left := AAnchor.X - Width div 2;
    Left := Max(AMinX + 4, Min(Left, AMaxX - Width - 4));
    Top := AAnchor.Y - Height - Round(2 * Scale);
    TailX := AAnchor.X - Left;
    TailX := Max(Radius + TailWidth + 2, Min(TailX, Width - Radius - TailWidth - 2));

    FreeAndNil(FSurface);
    FSurface := TLayeredSurface.Create(Width, Height);
    FSurface.Clear;

    View := FSurface.CreateView;
    Graphics := TGPGraphics.Create(View);
    Path := TGPGraphicsPath.Create;
    Fill := TGPSolidBrush.Create(MakeColor(250, 255, 255, 255));
    Ink := TGPSolidBrush.Create(MakeColor(255, 32, 32, 32));
    Border := TGPPen.Create(MakeColor(255, 120, 120, 120), Max(1, Scale));
    try
      Graphics.SetSmoothingMode(SmoothingModeAntiAlias);
      Graphics.SetTextRenderingHint(TextRenderingHintAntiAlias);

      X0 := 1;
      Y0 := 1;
      X1 := Width - 1;
      Y1 := BodyHeight;
      Diameter := 2 * Radius;
      TailCenter := TailX;
      TailHalf := TailWidth;
      TailTip := Y1 + TailHeight;

      Path.AddArc(X0, Y0, Diameter, Diameter, 180, 90);
      Path.AddArc(X1 - Diameter, Y0, Diameter, Diameter, 270, 90);
      Path.AddArc(X1 - Diameter, Y1 - Diameter, Diameter, Diameter, 0, 90);
      Path.AddLine(TailCenter + TailHalf, Y1, TailCenter, TailTip);
      Path.AddLine(TailCenter, TailTip, TailCenter - TailHalf, Y1);
      Path.AddArc(X0, Y1 - Diameter, Diameter, Diameter, 90, 90);
      Path.CloseFigure;

      Graphics.FillPath(Fill, Path);
      Graphics.DrawPath(Border, Path);

      X0 := Pad + 1;
      Y0 := Pad + 1;
      X1 := TextWidth + 1;
      Y1 := TextHeight + 1;
      Graphics.DrawString(AText, -1, Font, MakeRect(X0, Y0, X1, Y1), Format, Ink);
    finally
      Border.Free;
      Ink.Free;
      Fill.Free;
      Path.Free;
      Graphics.Free;
      View.Free;
    end;
  finally
    Format.Free;
    Font.Free;
    Family.Free;
  end;

  FOffset := Point(Left, Top) - AAnchor;
  FMinY := AMinY;
  PresentSurface(FSurface, Rect(0, 0, Width, Height), Point(Left, Max(Top, FMinY)));
  ShowNoActivate;
end;

procedure TBubbleWindow.Follow(const AAnchor: TPoint);
begin
  if IsShowing then
    SetWindowPos(Handle, 0, AAnchor.X + FOffset.X, Max(AAnchor.Y + FOffset.Y, FMinY), 0, 0,
      SWP_NOSIZE or SWP_NOZORDER or SWP_NOACTIVATE or SWP_NOOWNERZORDER);
end;

procedure TBubbleWindow.HideBubble;
begin
  HideWindow;
  // Freed here, not in the destructor: forms are destroyed after GDI+ has
  // shut down, and the surface must not outlive it.
  FreeAndNil(FSurface);
end;

end.
