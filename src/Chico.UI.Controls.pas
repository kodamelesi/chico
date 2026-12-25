unit Chico.UI.Controls;

// The few controls the panel and the settings window are built from. They
// are drawn with GDI+ in the colours of a TTheme instead of using the
// classic Windows look.

interface

uses
  Winapi.Windows, Winapi.Messages, System.Classes, System.SysUtils, System.Types, System.UITypes,
  Vcl.Controls, Vcl.StdCtrls, Vcl.ExtCtrls, Winapi.GDIPAPI, Winapi.GDIPOBJ,
  Chico.UI.Theme;

type
  TPaintedControl = class(TCustomControl)
  private
    FTheme: TTheme;
    FHot: Boolean;
    procedure SetTheme(const AValue: TTheme);
    procedure CMMouseEnter(var Message: TMessage); message CM_MOUSEENTER;
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
    procedure CMEnabledChanged(var Message: TMessage); message CM_ENABLEDCHANGED;
    procedure CMTextChanged(var Message: TMessage); message CM_TEXTCHANGED;
    procedure WMEraseBkgnd(var Message: TWMEraseBkgnd); message WM_ERASEBKGND;
  protected
    procedure Paint; override;
    procedure Draw(AGraphics: TGPGraphics); virtual; abstract;
    function Px(AValue: Single): Single;
    function Area: TGPRectF;
    procedure FillRound(AGraphics: TGPGraphics; const ARect: TGPRectF; ARadius: Single; AColor: TArgb);
    procedure StrokeRound(AGraphics: TGPGraphics; const ARect: TGPRectF; ARadius, AWidth: Single; AColor: TArgb);
    procedure DrawLabel(AGraphics: TGPGraphics; const AText: string; const ARect: TGPRectF;
      AColor: TArgb; AAlign: TStringAlignment; ASize: Single = 13; ABold: Boolean = False);
    property Hot: Boolean read FHot;
  public
    constructor Create(AOwner: TComponent); override;
    property Theme: TTheme read FTheme write SetTheme;
    property OnClick;
  end;

  TChicoButton = class(TPaintedControl)
  private
    FAccent: Boolean;
  protected
    procedure Draw(AGraphics: TGPGraphics); override;
  public
    property Caption;
    /// Filled with the accent colour: the main action of a window.
    property Accent: Boolean read FAccent write FAccent;
  end;

  /// A caption with an on/off switch; clicking anywhere on the row flips it.
  TChicoToggle = class(TPaintedControl)
  private
    FChecked: Boolean;
    FOnChange: TNotifyEvent;
    procedure SetChecked(AValue: Boolean);
  protected
    procedure Draw(AGraphics: TGPGraphics); override;
    procedure Click; override;
  public
    property Caption;
    /// Setting it from code does not fire OnChange.
    property Checked: Boolean read FChecked write SetChecked;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  /// A row of choices of which exactly one is selected.
  TChicoSegmented = class(TPaintedControl)
  private
    FItems: TArray<string>;
    FItemIndex: Integer;
    FHotIndex: Integer;
    FUnderlined: Boolean;
    FOnChange: TNotifyEvent;
    function IndexAt(X: Integer): Integer;
    procedure SetItems(const AValue: TArray<string>);
    procedure SetItemIndex(AValue: Integer);
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure Draw(AGraphics: TGPGraphics); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    property Items: TArray<string> read FItems write SetItems;
    property ItemIndex: Integer read FItemIndex write SetItemIndex;
    /// Drawn as page tabs: plain words on a thin line, the chosen one
    /// marked by a bar under it. For moving between pages, where the
    /// filled look is kept for choosing a value.
    property Underlined: Boolean read FUnderlined write FUnderlined;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  /// Small rounded labels of which exactly one is selected: a filter. Each
  /// is as wide as its text, and they wrap to further rows when one row is
  /// not enough, so any number of them fits.
  TChicoChips = class(TPaintedControl)
  private
    FItems: TArray<string>;
    FItemIndex: Integer;
    FHotIndex: Integer;
    FOnChange: TNotifyEvent;
    function Arrange(AWidth: Integer; out ARects: TArray<TRect>): Integer;
    function IndexAt(X, Y: Integer): Integer;
    procedure SetItems(const AValue: TArray<string>);
    procedure SetItemIndex(AValue: Integer);
    procedure CMMouseLeave(var Message: TMessage); message CM_MOUSELEAVE;
  protected
    procedure Draw(AGraphics: TGPGraphics); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// The height, in pixels, the labels need when laid out AWidth pixels wide.
    function HeightFor(AWidth: Integer): Integer;
    property Items: TArray<string> read FItems write SetItems;
    property ItemIndex: Integer read FItemIndex write SetItemIndex;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  TChicoSlider = class(TPaintedControl)
  private
    FMin: Integer;
    FMax: Integer;
    FStep: Integer;
    FValue: Integer;
    FSliding: Boolean;
    FOnChange: TNotifyEvent;
    procedure SetValue(AValue: Integer);
    procedure SlideTo(X: Integer);
    function ThumbRadius: Single;
  protected
    procedure Draw(AGraphics: TGPGraphics); override;
    procedure MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
    procedure MouseMove(Shift: TShiftState; X, Y: Integer); override;
    procedure MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer); override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure SetRange(AMin, AMax, AStep: Integer);
    property Value: Integer read FValue write SetValue;
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
  end;

  /// A character's picture on a card, with its name underneath.
  TChicoAvatar = class(TPaintedControl)
  private
    FImage: TGPBitmap;
    FSelected: Boolean;
    FBadge: string;
    procedure SetSelected(AValue: Boolean);
    procedure SetBadge(const AValue: string);
  protected
    procedure Draw(AGraphics: TGPGraphics); override;
  public
    property Caption;
    /// A sign in the top right corner, a character or two; empty for none.
    property Badge: string read FBadge write SetBadge;
    /// Not owned; must outlive the control.
    property Image: TGPBitmap read FImage write FImage;
    property Selected: Boolean read FSelected write SetSelected;
  end;

  /// A ring that turns while something is being waited for. It shows only
  /// while Active.
  TChicoSpinner = class(TPaintedControl)
  private
    FTimer: TTimer;
    FAngle: Single;
    procedure Turn(Sender: TObject);
    function GetActive: Boolean;
    procedure SetActive(AValue: Boolean);
  protected
    procedure Draw(AGraphics: TGPGraphics); override;
  public
    constructor Create(AOwner: TComponent); override;
    property Active: Boolean read GetActive write SetActive;
  end;

  /// A one-line text box on a rounded card.
  TChicoEdit = class(TPaintedControl)
  private
    FEdit: TEdit;
    FOnChange: TNotifyEvent;
    FOnSubmit: TNotifyEvent;
    procedure EditChange(Sender: TObject);
    procedure EditKeyPress(Sender: TObject; var Key: Char);
    function GetText: string;
    procedure SetText(const AValue: string);
    function GetMaxLength: Integer;
    procedure SetMaxLength(AValue: Integer);
  protected
    procedure Draw(AGraphics: TGPGraphics); override;
    procedure Resize; override;
    procedure Click; override;
  public
    constructor Create(AOwner: TComponent); override;
    procedure FocusText;
    /// Setting it from code does not fire OnChange.
    property Text: string read GetText write SetText;
    property MaxLength: Integer read GetMaxLength write SetMaxLength;
    /// Shows dots instead of what is typed.
    procedure HideTyping;
    /// Grey text shown while the box is empty.
    procedure SetPlaceholder(const AText: string);
    property OnChange: TNotifyEvent read FOnChange write FOnChange;
    /// Enter was pressed.
    property OnSubmit: TNotifyEvent read FOnSubmit write FOnSubmit;
  end;

implementation

uses
  System.Math, Vcl.Forms, Vcl.Graphics;

function RectF(AX, AY, AWidth, AHeight: Single): TGPRectF;
begin
  Result.X := AX;
  Result.Y := AY;
  Result.Width := AWidth;
  Result.Height := AHeight;
end;

function Pick(ACondition: Boolean; AWhenTrue, AWhenFalse: TArgb): TArgb;
begin
  if ACondition then
    Result := AWhenTrue
  else
    Result := AWhenFalse;
end;

function RoundedPath(const ARect: TGPRectF; ARadius: Single): TGPGraphicsPath;
var
  D: Single;
begin
  Result := TGPGraphicsPath.Create;
  D := Min(ARadius * 2, Min(ARect.Width, ARect.Height));
  Result.AddArc(ARect.X, ARect.Y, D, D, 180, 90);
  Result.AddArc(ARect.X + ARect.Width - D, ARect.Y, D, D, 270, 90);
  Result.AddArc(ARect.X + ARect.Width - D, ARect.Y + ARect.Height - D, D, D, 0, 90);
  Result.AddArc(ARect.X, ARect.Y + ARect.Height - D, D, D, 90, 90);
  Result.CloseFigure;
end;

{ TPaintedControl }

constructor TPaintedControl.Create(AOwner: TComponent);
begin
  inherited;
  ControlStyle := ControlStyle + [csOpaque] - [csSetCaption];
  DoubleBuffered := True;
  Cursor := crHandPoint;
  FTheme := CurrentTheme;
end;

procedure TPaintedControl.SetTheme(const AValue: TTheme);
begin
  FTheme := AValue;
  Invalidate;
end;

procedure TPaintedControl.CMMouseEnter(var Message: TMessage);
begin
  inherited;
  FHot := True;
  Invalidate;
end;

procedure TPaintedControl.CMMouseLeave(var Message: TMessage);
begin
  inherited;
  FHot := False;
  Invalidate;
end;

procedure TPaintedControl.CMEnabledChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TPaintedControl.CMTextChanged(var Message: TMessage);
begin
  inherited;
  Invalidate;
end;

procedure TPaintedControl.WMEraseBkgnd(var Message: TWMEraseBkgnd);
begin
  Message.Result := 1; // Paint covers every pixel
end;

procedure TPaintedControl.Paint;
var
  Graphics: TGPGraphics;
begin
  Graphics := TGPGraphics.Create(Canvas.Handle);
  try
    Graphics.SetSmoothingMode(SmoothingModeAntiAlias);
    Graphics.SetTextRenderingHint(TextRenderingHintClearTypeGridFit);
    Graphics.Clear(FTheme.Window);
    Draw(Graphics);
  finally
    Graphics.Free;
  end;
end;

function TPaintedControl.Px(AValue: Single): Single;
begin
  Result := AValue * Screen.PixelsPerInch / 96;
end;

function TPaintedControl.Area: TGPRectF;
begin
  Result := RectF(0, 0, Width, Height);
end;

procedure TPaintedControl.FillRound(AGraphics: TGPGraphics; const ARect: TGPRectF;
  ARadius: Single; AColor: TArgb);
var
  Path: TGPGraphicsPath;
  Brush: TGPSolidBrush;
begin
  Path := RoundedPath(ARect, ARadius);
  Brush := TGPSolidBrush.Create(AColor);
  try
    AGraphics.FillPath(Brush, Path);
  finally
    Brush.Free;
    Path.Free;
  end;
end;

procedure TPaintedControl.StrokeRound(AGraphics: TGPGraphics; const ARect: TGPRectF;
  ARadius, AWidth: Single; AColor: TArgb);
var
  Path: TGPGraphicsPath;
  Pen: TGPPen;
  Inner: TGPRectF;
begin
  // Inset by half the pen so the stroke stays inside the rectangle.
  Inner := RectF(ARect.X + AWidth / 2, ARect.Y + AWidth / 2, ARect.Width - AWidth, ARect.Height - AWidth);
  Path := RoundedPath(Inner, ARadius - AWidth / 2);
  Pen := TGPPen.Create(AColor, AWidth);
  try
    AGraphics.DrawPath(Pen, Path);
  finally
    Pen.Free;
    Path.Free;
  end;
end;

procedure TPaintedControl.DrawLabel(AGraphics: TGPGraphics; const AText: string;
  const ARect: TGPRectF; AColor: TArgb; AAlign: TStringAlignment; ASize: Single; ABold: Boolean);
var
  Font: TGPFont;
  Format: TGPStringFormat;
  Brush: TGPSolidBrush;
  Style: Integer;
begin
  if ABold then
    Style := FontStyleBold
  else
    Style := FontStyleRegular;
  Font := TGPFont.Create('Segoe UI', Px(ASize), Style, UnitPixel);
  Format := TGPStringFormat.Create;
  Brush := TGPSolidBrush.Create(AColor);
  try
    Format.SetAlignment(AAlign);
    Format.SetLineAlignment(StringAlignmentCenter);
    Format.SetFormatFlags(StringFormatFlagsNoWrap);
    Format.SetTrimming(StringTrimmingEllipsisCharacter);
    AGraphics.DrawString(AText, -1, Font, ARect, Format, Brush);
  finally
    Brush.Free;
    Format.Free;
    Font.Free;
  end;
end;

{ TChicoButton }

procedure TChicoButton.Draw(AGraphics: TGPGraphics);
var
  Fill, Ink: TArgb;
begin
  if FAccent then
  begin
    Fill := Pick(Hot, FTheme.AccentHover, FTheme.Accent);
    Ink := FTheme.OnAccent;
  end
  else
  begin
    Fill := Pick(Hot, FTheme.CardHover, FTheme.Card);
    Ink := FTheme.Text;
  end;
  // Greyed out while there is nothing for it to do.
  if not Enabled then
  begin
    Fill := FTheme.Card;
    Ink := FTheme.TextDim;
  end;
  FillRound(AGraphics, Area, Px(8), Fill);
  DrawLabel(AGraphics, Caption, Area, Ink, StringAlignmentCenter, 13, FAccent);
end;

{ TChicoToggle }

procedure TChicoToggle.SetChecked(AValue: Boolean);
begin
  if FChecked = AValue then
    Exit;
  FChecked := AValue;
  Invalidate;
end;

procedure TChicoToggle.Click;
begin
  FChecked := not FChecked;
  Invalidate;
  if Assigned(FOnChange) then
    FOnChange(Self);
  inherited;
end;

procedure TChicoToggle.Draw(AGraphics: TGPGraphics);
var
  SwitchRect: TGPRectF;
  Knob: TGPSolidBrush;
  KnobSize, KnobX: Single;
begin
  if Hot then
    FillRound(AGraphics, Area, Px(8), FTheme.Card);

  DrawLabel(AGraphics, Caption, RectF(Px(10), 0, Width - Px(70), Height), FTheme.Text, StringAlignmentNear);

  SwitchRect := RectF(Width - Px(10) - Px(40), (Height - Px(22)) / 2, Px(40), Px(22));
  FillRound(AGraphics, SwitchRect, Px(11), Pick(FChecked, FTheme.Accent, FTheme.Track));

  KnobSize := Px(16);
  if FChecked then
    KnobX := SwitchRect.X + SwitchRect.Width - KnobSize - Px(3)
  else
    KnobX := SwitchRect.X + Px(3);
  Knob := TGPSolidBrush.Create($FFFFFFFF);
  try
    AGraphics.FillEllipse(Knob, KnobX, SwitchRect.Y + Px(3), KnobSize, KnobSize);
  finally
    Knob.Free;
  end;
end;

{ TChicoSegmented }

constructor TChicoSegmented.Create(AOwner: TComponent);
begin
  inherited;
  FHotIndex := -1;
end;

procedure TChicoSegmented.SetItems(const AValue: TArray<string>);
begin
  FItems := AValue;
  Invalidate;
end;

procedure TChicoSegmented.SetItemIndex(AValue: Integer);
begin
  if FItemIndex = AValue then
    Exit;
  FItemIndex := AValue;
  Invalidate;
end;

function TChicoSegmented.IndexAt(X: Integer): Integer;
begin
  if (Length(FItems) = 0) or (Width = 0) then
    Exit(-1);
  Result := EnsureRange(X * Length(FItems) div Width, 0, High(FItems));
end;

procedure TChicoSegmented.CMMouseLeave(var Message: TMessage);
begin
  FHotIndex := -1;
  inherited;
end;

procedure TChicoSegmented.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
begin
  inherited;
  Index := IndexAt(X);
  if Index <> FHotIndex then
  begin
    FHotIndex := Index;
    Invalidate;
  end;
end;

procedure TChicoSegmented.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
begin
  inherited;
  Index := IndexAt(X);
  if (Button <> mbLeft) or (Index < 0) or (Index = FItemIndex) then
    Exit;
  FItemIndex := Index;
  Invalidate;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TChicoSegmented.Draw(AGraphics: TGPGraphics);
var
  I: Integer;
  Cell, Pill: TGPRectF;
  CellWidth, Gap: Single;
  Ink: TArgb;
  Bar: Single;
begin
  if FUnderlined then
  begin
    if Length(FItems) = 0 then
      Exit;
    CellWidth := Width / Length(FItems);
    Bar := Px(3);
    FillRound(AGraphics, RectF(0, Height - Px(1), Width, Px(1)), 0, FTheme.Track);
    for I := 0 to High(FItems) do
    begin
      Cell := RectF(I * CellWidth, 0, CellWidth, Height - Bar);
      Ink := FTheme.TextDim;
      if (I = FItemIndex) or (I = FHotIndex) then
        Ink := FTheme.Text;
      if I = FItemIndex then
        FillRound(AGraphics, RectF(Cell.X + CellWidth * 0.2, Height - Bar, CellWidth * 0.6, Bar), Bar / 2,
          FTheme.Accent);
      DrawLabel(AGraphics, FItems[I], Cell, Ink, StringAlignmentCenter, 14, I = FItemIndex);
    end;
    Exit;
  end;

  FillRound(AGraphics, Area, Px(8), FTheme.Card);
  if Length(FItems) = 0 then
    Exit;

  Gap := Px(3);
  CellWidth := Width / Length(FItems);
  for I := 0 to High(FItems) do
  begin
    Cell := RectF(I * CellWidth, 0, CellWidth, Height);
    Pill := RectF(Cell.X + Gap, Gap, CellWidth - 2 * Gap, Height - 2 * Gap);
    Ink := FTheme.Text;
    if not Enabled then
      Ink := FTheme.TextDim;

    if I = FItemIndex then
    begin
      if Enabled then
      begin
        FillRound(AGraphics, Pill, Px(6), FTheme.Accent);
        Ink := FTheme.OnAccent;
      end
      else
        FillRound(AGraphics, Pill, Px(6), FTheme.Track);
    end
    else if Enabled and (I = FHotIndex) then
      FillRound(AGraphics, Pill, Px(6), FTheme.CardHover);

    DrawLabel(AGraphics, FItems[I], Cell, Ink, StringAlignmentCenter, 13, I = FItemIndex);
  end;
end;

{ TChicoChips }

constructor TChicoChips.Create(AOwner: TComponent);
begin
  inherited;
  FHotIndex := -1;
end;

procedure TChicoChips.SetItems(const AValue: TArray<string>);
begin
  FItems := AValue;
  Invalidate;
end;

procedure TChicoChips.SetItemIndex(AValue: Integer);
begin
  if FItemIndex = AValue then
    Exit;
  FItemIndex := AValue;
  Invalidate;
end;

function TChicoChips.Arrange(AWidth: Integer; out ARects: TArray<TRect>): Integer;
var
  Measure: TBitmap;
  I, X, Y, W, ChipHeight, Space, Inset: Integer;
begin
  ChipHeight := Round(Px(28));
  Space := Round(Px(6));
  Inset := Round(Px(12));
  SetLength(ARects, Length(FItems));
  X := 0;
  Y := 0;
  Measure := TBitmap.Create;
  try
    // Measured in the heavier face the selected label is drawn in, so a
    // label keeps its width when it is chosen.
    Measure.Canvas.Font.Name := 'Segoe UI Semibold';
    Measure.Canvas.Font.Height := -Round(Px(13));
    for I := 0 to High(FItems) do
    begin
      W := Measure.Canvas.TextWidth(FItems[I]) + 2 * Inset;
      if (X > 0) and (X + W > AWidth) then
      begin
        X := 0;
        Inc(Y, ChipHeight + Space);
      end;
      ARects[I] := Rect(X, Y, X + W, Y + ChipHeight);
      Inc(X, W + Space);
    end;
  finally
    Measure.Free;
  end;
  Result := Y + ChipHeight;
end;

function TChicoChips.HeightFor(AWidth: Integer): Integer;
var
  Rects: TArray<TRect>;
begin
  Result := Arrange(AWidth, Rects);
end;

function TChicoChips.IndexAt(X, Y: Integer): Integer;
var
  Rects: TArray<TRect>;
  I: Integer;
begin
  Arrange(Width, Rects);
  for I := 0 to High(Rects) do
    if Rects[I].Contains(Point(X, Y)) then
      Exit(I);
  Result := -1;
end;

procedure TChicoChips.CMMouseLeave(var Message: TMessage);
begin
  FHotIndex := -1;
  inherited;
end;

procedure TChicoChips.MouseMove(Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
begin
  inherited;
  Index := IndexAt(X, Y);
  if Index <> FHotIndex then
  begin
    FHotIndex := Index;
    Invalidate;
  end;
end;

procedure TChicoChips.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
var
  Index: Integer;
begin
  inherited;
  Index := IndexAt(X, Y);
  if (Button <> mbLeft) or (Index < 0) or (Index = FItemIndex) then
    Exit;
  FItemIndex := Index;
  Invalidate;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TChicoChips.Draw(AGraphics: TGPGraphics);
var
  Rects: TArray<TRect>;
  I: Integer;
  Chip: TGPRectF;
  Fill, Ink: TArgb;
begin
  Arrange(Width, Rects);
  for I := 0 to High(Rects) do
  begin
    Chip := RectF(Rects[I].Left, Rects[I].Top, Rects[I].Width, Rects[I].Height);
    Fill := FTheme.Card;
    Ink := FTheme.TextDim;
    if I = FItemIndex then
    begin
      Fill := FTheme.Accent;
      Ink := FTheme.OnAccent;
    end
    else if I = FHotIndex then
    begin
      Fill := FTheme.CardHover;
      Ink := FTheme.Text;
    end;
    FillRound(AGraphics, Chip, Chip.Height / 2, Fill);
    DrawLabel(AGraphics, FItems[I], Chip, Ink, StringAlignmentCenter, 13, I = FItemIndex);
  end;
end;

{ TChicoSlider }

constructor TChicoSlider.Create(AOwner: TComponent);
begin
  inherited;
  FMax := 100;
  FStep := 1;
end;

procedure TChicoSlider.SetRange(AMin, AMax, AStep: Integer);
begin
  FMin := AMin;
  FMax := Max(AMin + 1, AMax);
  FStep := Max(1, AStep);
  FValue := EnsureRange(FValue, FMin, FMax);
  Invalidate;
end;

procedure TChicoSlider.SetValue(AValue: Integer);
begin
  AValue := EnsureRange(AValue, FMin, FMax);
  if FValue = AValue then
    Exit;
  FValue := AValue;
  Invalidate;
end;

function TChicoSlider.ThumbRadius: Single;
begin
  Result := Px(9);
end;

procedure TChicoSlider.SlideTo(X: Integer);
var
  Span, Fraction: Single;
  Snapped: Integer;
begin
  Span := Width - 2 * ThumbRadius;
  if Span <= 0 then
    Exit;
  Fraction := EnsureRange((X - ThumbRadius) / Span, 0, 1);
  Snapped := FMin + Round(Fraction * (FMax - FMin) / FStep) * FStep;
  Snapped := EnsureRange(Snapped, FMin, FMax);
  if Snapped = FValue then
    Exit;
  FValue := Snapped;
  Invalidate;
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TChicoSlider.MouseDown(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button <> mbLeft then
    Exit;
  FSliding := True;
  MouseCapture := True;
  SlideTo(X);
end;

procedure TChicoSlider.MouseMove(Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if FSliding then
    SlideTo(X);
end;

procedure TChicoSlider.MouseUp(Button: TMouseButton; Shift: TShiftState; X, Y: Integer);
begin
  inherited;
  if Button = mbLeft then
  begin
    FSliding := False;
    MouseCapture := False;
  end;
end;

procedure TChicoSlider.Draw(AGraphics: TGPGraphics);
var
  Radius, Left, Span, ThumbX, MidY, Thickness: Single;
  Brush: TGPSolidBrush;
begin
  Radius := ThumbRadius;
  Left := Radius;
  Span := Width - 2 * Radius;
  MidY := Height / 2;
  Thickness := Px(4);
  ThumbX := Left + Span * (FValue - FMin) / (FMax - FMin);

  FillRound(AGraphics, RectF(Left, MidY - Thickness / 2, Span, Thickness), Thickness / 2, FTheme.Track);
  if ThumbX > Left then
    FillRound(AGraphics, RectF(Left, MidY - Thickness / 2, ThumbX - Left, Thickness), Thickness / 2, FTheme.Accent);

  Brush := TGPSolidBrush.Create(Pick(Hot or FSliding, FTheme.AccentHover, FTheme.Accent));
  try
    AGraphics.FillEllipse(Brush, ThumbX - Radius, MidY - Radius, 2 * Radius, 2 * Radius);
    Brush.SetColor($FFFFFFFF);
    AGraphics.FillEllipse(Brush, ThumbX - Radius / 2.5, MidY - Radius / 2.5, Radius / 1.25, Radius / 1.25);
  finally
    Brush.Free;
  end;
end;

{ TChicoAvatar }

procedure TChicoAvatar.SetSelected(AValue: Boolean);
begin
  if FSelected = AValue then
    Exit;
  FSelected := AValue;
  Invalidate;
end;

procedure TChicoAvatar.Draw(AGraphics: TGPGraphics);
var
  CaptionHeight, Pad, Side: Single;
  Picture: TGPRectF;
begin
  FillRound(AGraphics, Area, Px(12), Pick(Hot, FTheme.CardHover, FTheme.Card));
  if FSelected then
  begin
    FillRound(AGraphics, Area, Px(12), WithAlpha(FTheme.Accent, 44));
    StrokeRound(AGraphics, Area, Px(12), Px(2), FTheme.Accent);
  end;

  CaptionHeight := 0;
  if Caption <> '' then
    CaptionHeight := Px(22);
  Pad := Px(8);
  Side := Min(Width - 2 * Pad, Height - CaptionHeight - 2 * Pad);
  Picture := RectF((Width - Side) / 2, Pad + (Height - CaptionHeight - 2 * Pad - Side) / 2, Side, Side);

  if Assigned(FImage) then
  begin
    AGraphics.SetInterpolationMode(InterpolationModeHighQualityBicubic);
    AGraphics.SetPixelOffsetMode(PixelOffsetModeHalf);
    AGraphics.DrawImage(FImage, Picture);
  end;

  if Caption <> '' then
    DrawLabel(AGraphics, Caption, RectF(Px(2), Height - CaptionHeight - Px(4), Width - Px(4), CaptionHeight),
      Pick(FSelected, FTheme.Text, FTheme.TextDim), StringAlignmentCenter, 12, FSelected);

  if FBadge <> '' then
  begin
    Picture := RectF(Width - Px(24), Px(6), Px(18), Px(18));
    FillRound(AGraphics, Picture, Px(9), FTheme.Accent);
    DrawLabel(AGraphics, FBadge, Picture, FTheme.OnAccent, StringAlignmentCenter, 11, True);
  end;
end;

procedure TChicoAvatar.SetBadge(const AValue: string);
begin
  if FBadge = AValue then
    Exit;
  FBadge := AValue;
  Invalidate;
end;

{ TChicoSpinner }

constructor TChicoSpinner.Create(AOwner: TComponent);
begin
  inherited;
  DoubleBuffered := True;
  Visible := False;
  FTimer := TTimer.Create(Self);
  FTimer.Enabled := False;
  FTimer.Interval := 40;
  FTimer.OnTimer := Turn;
end;

procedure TChicoSpinner.Turn(Sender: TObject);
begin
  FAngle := FAngle + 14;
  if FAngle >= 360 then
    FAngle := FAngle - 360;
  Invalidate;
end;

function TChicoSpinner.GetActive: Boolean;
begin
  Result := FTimer.Enabled;
end;

procedure TChicoSpinner.SetActive(AValue: Boolean);
begin
  FTimer.Enabled := AValue;
  Visible := AValue;
end;

procedure TChicoSpinner.Draw(AGraphics: TGPGraphics);
var
  Pen: TGPPen;
  Thick, Side: Single;
  Ring: TGPRectF;
begin
  Side := Min(Width, Height);
  Thick := Max(Px(2), Side / 9);
  Ring := RectF((Width - Side) / 2 + Thick, (Height - Side) / 2 + Thick, Side - 2 * Thick, Side - 2 * Thick);
  Pen := TGPPen.Create(FTheme.Track, Thick);
  try
    AGraphics.DrawEllipse(Pen, Ring);
    Pen.SetColor(FTheme.Accent);
    Pen.SetStartCap(LineCapRound);
    Pen.SetEndCap(LineCapRound);
    AGraphics.DrawArc(Pen, Ring, FAngle, 100);
  finally
    Pen.Free;
  end;
end;

{ TChicoEdit }

constructor TChicoEdit.Create(AOwner: TComponent);
begin
  inherited;
  Cursor := crIBeam;
  FEdit := TEdit.Create(Self);
  FEdit.Parent := Self;
  FEdit.BorderStyle := bsNone;
  FEdit.Color := ToVclColor(Theme.Card);
  FEdit.Font.Name := 'Segoe UI';
  FEdit.Font.Height := -Round(Px(13));
  FEdit.Font.Color := ToVclColor(Theme.Text);
  FEdit.OnChange := EditChange;
  FEdit.OnKeyPress := EditKeyPress;
end;

procedure TChicoEdit.Draw(AGraphics: TGPGraphics);
begin
  FillRound(AGraphics, Area, Px(8), Theme.Card);
end;

procedure TChicoEdit.Resize;
var
  TextHeight: Integer;
begin
  inherited;
  if not Assigned(FEdit) then
    Exit;
  TextHeight := Abs(FEdit.Font.Height) + Round(Px(6));
  FEdit.SetBounds(Round(Px(12)), (Height - TextHeight) div 2, Width - 2 * Round(Px(12)), TextHeight);
end;

procedure TChicoEdit.Click;
begin
  inherited;
  FocusText;
end;

procedure TChicoEdit.FocusText;
begin
  if FEdit.CanFocus then
    FEdit.SetFocus;
end;

procedure TChicoEdit.EditChange(Sender: TObject);
begin
  if Assigned(FOnChange) then
    FOnChange(Self);
end;

procedure TChicoEdit.EditKeyPress(Sender: TObject; var Key: Char);
begin
  if (Key <> #13) or not Assigned(FOnSubmit) then
    Exit;
  Key := #0; // Windows would beep
  FOnSubmit(Self);
end;

function TChicoEdit.GetText: string;
begin
  Result := FEdit.Text;
end;

procedure TChicoEdit.SetText(const AValue: string);
begin
  if FEdit.Text = AValue then
    Exit;
  FEdit.OnChange := nil;
  try
    FEdit.Text := AValue;
  finally
    FEdit.OnChange := EditChange;
  end;
end;

procedure TChicoEdit.HideTyping;
begin
  FEdit.PasswordChar := #$25CF;
end;

procedure TChicoEdit.SetPlaceholder(const AText: string);
begin
  FEdit.TextHint := AText;
end;

function TChicoEdit.GetMaxLength: Integer;
begin
  Result := FEdit.MaxLength;
end;

procedure TChicoEdit.SetMaxLength(AValue: Integer);
begin
  FEdit.MaxLength := AValue;
end;

end.
