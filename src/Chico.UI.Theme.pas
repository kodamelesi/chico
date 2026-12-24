unit Chico.UI.Theme;

interface

uses
  Winapi.Windows, Vcl.Graphics;

type
  /// Colour as GDI+ wants it: $AARRGGBB.
  TArgb = Cardinal;

  TTheme = record
    Dark: Boolean;
    Window: TArgb;      // behind everything
    Card: TArgb;        // raised surfaces: buttons, cards, tracks of choices
    CardHover: TArgb;
    Track: TArgb;       // switch and slider tracks when off
    Text: TArgb;
    TextDim: TArgb;
    Accent: TArgb;
    AccentHover: TArgb;
    OnAccent: TArgb;    // text drawn on the accent colour
  end;

/// Light or dark palette, following the Windows "app mode" setting.
function CurrentTheme: TTheme;

function ToVclColor(AColor: TArgb): TColor;
function WithAlpha(AColor: TArgb; AAlpha: Byte): TArgb;

/// AValue pixels at 96 DPI, scaled to the primary monitor.
function UiPx(AValue: Integer): Integer;

/// Rounded corners (Windows 11) and, for captioned windows, a title bar
/// that matches the theme. Does nothing where the system lacks them.
procedure ApplyWindowChrome(AWindow: HWND; const ATheme: TTheme);

implementation

uses
  System.Win.Registry, Winapi.DwmApi, Vcl.Forms;

const
  DWMWA_USE_IMMERSIVE_DARK_MODE = 20;
  DWMWA_WINDOW_CORNER_PREFERENCE = 33;
  DWMWCP_ROUND = 2;

function AppsUseDarkMode: Boolean;
var
  Registry: TRegistry;
begin
  Result := False;
  Registry := TRegistry.Create(KEY_READ);
  try
    Registry.RootKey := HKEY_CURRENT_USER;
    if Registry.OpenKeyReadOnly('Software\Microsoft\Windows\CurrentVersion\Themes\Personalize') and
      Registry.ValueExists('AppsUseLightTheme') then
      Result := Registry.ReadInteger('AppsUseLightTheme') = 0;
  finally
    Registry.Free;
  end;
end;

function CurrentTheme: TTheme;
begin
  Result.Dark := AppsUseDarkMode;
  if Result.Dark then
  begin
    Result.Window := $FF1F2026;
    Result.Card := $FF2B2D36;
    Result.CardHover := $FF383B47;
    Result.Track := $FF4A4E5C;
    Result.Text := $FFF2F3F7;
    Result.TextDim := $FFA3A7B5;
    Result.Accent := $FF7F8CFF;
    Result.AccentHover := $FF97A2FF;
    Result.OnAccent := $FF14151A;
  end
  else
  begin
    Result.Window := $FFF6F6FA;
    Result.Card := $FFFFFFFF;
    Result.CardHover := $FFE9EAF3;
    Result.Track := $FFCDD0DB;
    Result.Text := $FF1D1E24;
    Result.TextDim := $FF6B6F7B;
    Result.Accent := $FF5564F2;
    Result.AccentHover := $FF4352DD;
    Result.OnAccent := $FFFFFFFF;
  end;
end;

function ToVclColor(AColor: TArgb): TColor;
begin
  // $AARRGGBB to $00BBGGRR
  Result := TColor(((AColor and $FF) shl 16) or (AColor and $FF00) or ((AColor shr 16) and $FF));
end;

function WithAlpha(AColor: TArgb; AAlpha: Byte): TArgb;
begin
  Result := (AColor and $00FFFFFF) or (TArgb(AAlpha) shl 24);
end;

function UiPx(AValue: Integer): Integer;
begin
  Result := MulDiv(AValue, Screen.PixelsPerInch, 96);
end;

procedure ApplyWindowChrome(AWindow: HWND; const ATheme: TTheme);
var
  DarkCaption: BOOL;
  Corners: Integer;
begin
  DarkCaption := ATheme.Dark;
  DwmSetWindowAttribute(AWindow, DWMWA_USE_IMMERSIVE_DARK_MODE, @DarkCaption, SizeOf(DarkCaption));
  Corners := DWMWCP_ROUND;
  DwmSetWindowAttribute(AWindow, DWMWA_WINDOW_CORNER_PREFERENCE, @Corners, SizeOf(Corners));
end;

end.
