unit Chico.UI.ChatForm;

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils, System.Types,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Winapi.GDIPAPI, Winapi.GDIPOBJ,
  Chico.UI.Theme, Chico.UI.Controls, Chico.Characters.Pack, Chico.AI.Chat, Chico.AI.Client;

type
  /// The messages of a chat as speech bubbles, one under the other: the
  /// character's on the left, the person's on the right. It is as high as
  /// they need and stands in a scroll box.
  TChicoTranscript = class(TPaintedControl)
  private type
    TMessageBubble = record
      Mine: Boolean;
      Text: string;
      Bounds: TRect;
    end;
  private
    FBubbles: TArray<TMessageBubble>;
    function MeasureText(const AText: string; AWidth: Single): TGPRectF;
  protected
    procedure Draw(AGraphics: TGPGraphics); override;
  public
    constructor Create(AOwner: TComponent); override;
    /// AMine: said by the person, not by the character.
    procedure Add(AMine: Boolean; const AText: string);
    /// Takes the last message back.
    procedure RemoveLast;
  end;

  /// A small window for talking with one character. Closing it only hides
  /// it; the conversation lasts until the window is freed.
  TChatWindow = class(TForm)
  private
    FTheme: TTheme;
    FCharacterId: string;
    FPetName: string;
    FChat: TChat;
    FScroll: TScrollBox;
    FTranscript: TChicoTranscript;
    FWorking: TChicoSpinner;
    FStatus: TLabel;
    FInput: TChicoEdit;
    FSendButton: TChicoButton;
    procedure SendClick(Sender: TObject);
    procedure Answered(const AAsked: string; const AResult: TAIResult);
    procedure SetStatus(const AText: string; AWorking: Boolean);
    procedure ScrollToEnd;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    constructor CreateWindow(APack: TCharacterPack; const APetName, AModel, ALanguage: string);
    destructor Destroy; override;
    /// Shows the window in front, ready to type in.
    procedure Open;
    property CharacterId: string read FCharacterId;
  end;

implementation

uses
  System.Math, System.UITypes, Winapi.UxTheme, Vcl.Graphics, Chico.App.Strings;

const
  Pad = 16;
  Gap = 8;
  InnerWidth = 400;
  ListHeight = 340;
  ControlHeight = 36;
  StatusHeight = 20;
  WorkingSize = 16;
  SendWidth = 88;
  MaxInput = 1000;
  // Bubbles
  BubbleGap = 8;
  BubblePadX = 12;
  BubblePadY = 8;
  BubbleRadius = 12;
  BubbleTextWidth = 280;
  TextSize = 13;
  MaxBubbles = 200; // older ones leave the window

{ TChicoTranscript }

constructor TChicoTranscript.Create(AOwner: TComponent);
begin
  inherited;
  Cursor := crDefault;
end;

function TChicoTranscript.MeasureText(const AText: string; AWidth: Single): TGPRectF;
var
  Graphics: TGPGraphics;
  Font: TGPFont;
  Layout: TGPRectF;
  DC: HDC;
begin
  DC := GetDC(0);
  Graphics := TGPGraphics.Create(DC);
  Font := TGPFont.Create('Segoe UI', Px(TextSize), FontStyleRegular, UnitPixel);
  try
    Graphics.SetTextRenderingHint(TextRenderingHintClearTypeGridFit);
    Layout.X := 0;
    Layout.Y := 0;
    Layout.Width := AWidth;
    Layout.Height := 100000;
    Graphics.MeasureString(AText, -1, Font, Layout, Result);
  finally
    Font.Free;
    Graphics.Free;
    ReleaseDC(0, DC);
  end;
end;

procedure TChicoTranscript.Add(AMine: Boolean; const AText: string);
var
  Bubble: TMessageBubble;
  Size: TGPRectF;
  Shift, I, X, Y, BubbleWidth, BubbleHeight: Integer;
begin
  if Length(FBubbles) >= MaxBubbles then
  begin
    Shift := FBubbles[1].Bounds.Top - FBubbles[0].Bounds.Top;
    Delete(FBubbles, 0, 1);
    for I := 0 to High(FBubbles) do
      FBubbles[I].Bounds.Offset(0, -Shift);
  end;

  Size := MeasureText(AText, Px(BubbleTextWidth));
  BubbleWidth := Ceil(Size.Width + 2 * Px(BubblePadX)) + 1;
  BubbleHeight := Ceil(Size.Height + 2 * Px(BubblePadY));
  X := 0;
  if AMine then
    X := Width - BubbleWidth;
  Y := 0;
  if FBubbles <> nil then
    Y := FBubbles[High(FBubbles)].Bounds.Bottom + Round(Px(BubbleGap));
  Bubble.Mine := AMine;
  Bubble.Text := AText;
  Bubble.Bounds := TRect.Create(TPoint.Create(X, Y), BubbleWidth, BubbleHeight);
  FBubbles := FBubbles + [Bubble];
  Height := Bubble.Bounds.Bottom;
  Invalidate;
end;

procedure TChicoTranscript.RemoveLast;
begin
  if FBubbles = nil then
    Exit;
  SetLength(FBubbles, Length(FBubbles) - 1);
  if FBubbles <> nil then
    Height := FBubbles[High(FBubbles)].Bounds.Bottom
  else
    Height := 0;
  Invalidate;
end;

procedure TChicoTranscript.Draw(AGraphics: TGPGraphics);
var
  Bubble: TMessageBubble;
  Font: TGPFont;
  Brush: TGPSolidBrush;
  Box: TGPRectF;
  Clip: TRect;
  Fill, Ink: TArgb;
begin
  Clip := Canvas.ClipRect;
  Font := TGPFont.Create('Segoe UI', Px(TextSize), FontStyleRegular, UnitPixel);
  try
    for Bubble in FBubbles do
    begin
      if not Bubble.Bounds.IntersectsWith(Clip) then
        Continue;
      Fill := Theme.Card;
      Ink := Theme.Text;
      if Bubble.Mine then
      begin
        Fill := Theme.Accent;
        Ink := Theme.OnAccent;
      end;
      Box.X := Bubble.Bounds.Left;
      Box.Y := Bubble.Bounds.Top;
      Box.Width := Bubble.Bounds.Width;
      Box.Height := Bubble.Bounds.Height;
      FillRound(AGraphics, Box, Px(BubbleRadius), Fill);
      Box.X := Box.X + Px(BubblePadX);
      Box.Y := Box.Y + Px(BubblePadY);
      // The width the text was measured with, so that it wraps the same.
      Box.Width := Px(BubbleTextWidth);
      Brush := TGPSolidBrush.Create(Ink);
      try
        AGraphics.DrawString(Bubble.Text, -1, Font, Box, nil, Brush);
      finally
        Brush.Free;
      end;
    end;
  finally
    Font.Free;
  end;
end;

{ TChatWindow }

constructor TChatWindow.CreateWindow(APack: TCharacterPack; const APetName, AModel, ALanguage: string);
var
  Y: Integer;
begin
  CreateNew(nil);
  FCharacterId := APack.Id;
  FPetName := APetName;
  FChat := TChat.Create(APack, APetName, AModel, ALanguage);
  FTheme := CurrentTheme;
  Scaled := False;
  BorderStyle := bsSingle;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;
  KeyPreview := True;
  Caption := Format(SChatTitleFmt, [APetName]);
  Color := ToVclColor(FTheme.Window);
  Font.Name := 'Segoe UI';
  Font.Size := 9;

  Y := Pad;
  FScroll := TScrollBox.Create(Self);
  FScroll.Parent := Self;
  FScroll.BorderStyle := bsNone;
  FScroll.ParentBackground := False;
  FScroll.Color := Color;
  FScroll.HorzScrollBar.Visible := False;
  FScroll.VertScrollBar.Tracking := True;
  FScroll.VertScrollBar.Increment := UiPx(40);
  FScroll.UseWheelForScrolling := True;
  // The scroll bar stands in the margin.
  FScroll.SetBounds(UiPx(Pad), UiPx(Y), UiPx(InnerWidth + Pad), UiPx(ListHeight));
  FTranscript := TChicoTranscript.Create(Self);
  FTranscript.Parent := FScroll;
  FTranscript.SetBounds(0, 0, UiPx(InnerWidth - 4), 0);
  Inc(Y, ListHeight + Gap);

  FWorking := TChicoSpinner.Create(Self);
  FWorking.Parent := Self;
  FWorking.SetBounds(UiPx(Pad), UiPx(Y + (StatusHeight - WorkingSize) div 2), UiPx(WorkingSize), UiPx(WorkingSize));
  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.AutoSize := False;
  FStatus.Transparent := True;
  FStatus.EllipsisPosition := epEndEllipsis;
  FStatus.Layout := tlCenter;
  FStatus.Font.Color := ToVclColor(FTheme.TextDim);
  FStatus.SetBounds(UiPx(Pad), UiPx(Y), UiPx(InnerWidth), UiPx(StatusHeight));
  Inc(Y, StatusHeight + Gap);

  FInput := TChicoEdit.Create(Self);
  FInput.Parent := Self;
  FInput.SetPlaceholder(SChatHint);
  FInput.MaxLength := MaxInput;
  FInput.OnSubmit := SendClick;
  FInput.SetBounds(UiPx(Pad), UiPx(Y), UiPx(InnerWidth - SendWidth - Gap), UiPx(ControlHeight));
  FSendButton := TChicoButton.Create(Self);
  FSendButton.Parent := Self;
  FSendButton.Accent := True;
  FSendButton.Caption := SChatSend;
  FSendButton.OnClick := SendClick;
  FSendButton.SetBounds(UiPx(Pad + InnerWidth - SendWidth), UiPx(Y), UiPx(SendWidth), UiPx(ControlHeight));
  Inc(Y, ControlHeight);

  ClientWidth := UiPx(InnerWidth + 2 * Pad);
  ClientHeight := UiPx(Y + Pad);

  // Said by the application, so it costs nothing and is not sent.
  FTranscript.Add(False, Format(SChatHelloFmt, [APetName]));
  SetStatus(SChatNote, False);
end;

destructor TChatWindow.Destroy;
begin
  FChat.Free;
  inherited;
end;

procedure TChatWindow.CreateParams(var Params: TCreateParams);
begin
  inherited;
  // An ordinary window with its own taskbar button, like the settings.
  Params.WndParent := 0;
  Params.ExStyle := Params.ExStyle or WS_EX_APPWINDOW;
end;

procedure TChatWindow.CreateWnd;
begin
  inherited;
  ApplyWindowChrome(Handle, FTheme);
  if FTheme.Dark then
    SetWindowTheme(FScroll.Handle, 'DarkMode_Explorer', nil);
end;

procedure TChatWindow.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if Key = vkEscape then
    Close;
end;

procedure TChatWindow.Open;
begin
  WindowState := wsNormal;
  Show;
  SetForegroundWindow(Handle);
  FInput.FocusText;
end;

procedure TChatWindow.SetStatus(const AText: string; AWorking: Boolean);
var
  Indent: Integer;
begin
  Indent := 0;
  if AWorking then
    Indent := WorkingSize + Gap;
  FWorking.Active := AWorking;
  FStatus.SetBounds(UiPx(Pad + Indent), FStatus.Top, UiPx(InnerWidth - Indent), FStatus.Height);
  FStatus.Caption := AText;
  FSendButton.Enabled := not AWorking;
end;

procedure TChatWindow.ScrollToEnd;
begin
  FScroll.VertScrollBar.Position := FScroll.VertScrollBar.Range;
end;

procedure TChatWindow.SendClick(Sender: TObject);
var
  Text: string;
begin
  Text := Trim(FInput.Text);
  if (Text = '') or FChat.Busy then
    Exit;
  FInput.Text := '';
  FInput.FocusText;
  FTranscript.Add(True, Text);
  ScrollToEnd;
  SetStatus(Format(SChatTypingFmt, [FPetName]), True);
  FChat.Send(Text,
    procedure(const AResult: TAIResult)
    begin
      Answered(Text, AResult);
    end);
end;

procedure TChatWindow.Answered(const AAsked: string; const AResult: TAIResult);
begin
  if AResult.Status = asOk then
  begin
    FTranscript.Add(False, Trim(AResult.Text));
    ScrollToEnd;
    SetStatus(SChatNote, False);
    Exit;
  end;

  // Not answered, so not said: the message goes back to be sent again,
  // unless the next one is already being typed.
  FTranscript.RemoveLast;
  if FInput.Text = '' then
    FInput.Text := AAsked;
  case AResult.Status of
    asNoKey: SetStatus(SChatNoKey, False);
    asUnauthorized: SetStatus(SAIUnauthorized, False);
    asNoCredit: SetStatus(SAINoCredit, False);
    asRateLimited: SetStatus(SAIRateLimited, False);
    asNetwork: SetStatus(SAINetwork, False);
    asRefused: SetStatus(SChatRefused, False);
  else
    SetStatus(SAIFailed, False);
  end;
end;

end.
