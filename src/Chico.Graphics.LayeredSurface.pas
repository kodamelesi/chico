unit Chico.Graphics.LayeredSurface;

interface

uses
  Winapi.Windows, System.Types, Winapi.GDIPAPI, Winapi.GDIPOBJ;

type
  /// Off-screen 32-bit bitmap with premultiplied alpha, the format
  /// UpdateLayeredWindow expects. Pixels left at alpha 0 are invisible and
  /// let mouse clicks fall through to whatever is underneath the window.
  TLayeredSurface = class
  private
    FDC: HDC;
    FBitmap: HBITMAP;
    FOldBitmap: HBITMAP;
    FBits: Pointer;
    FWidth: Integer;
    FHeight: Integer;
  public
    constructor Create(AWidth, AHeight: Integer);
    destructor Destroy; override;
    procedure Clear;
    /// GDI+ bitmap that shares this surface's pixels. Draw on it with a
    /// TGPGraphics to get premultiplied output; drawing through an HDC
    /// would lose the alpha channel. The caller frees it, before the surface.
    function CreateView: TGPBitmap;
    function AlphaAt(X, Y: Integer): Byte;
    /// Pushes part of the surface to a WS_EX_LAYERED window, sizing the
    /// window to ASource and moving it to APosition (screen coordinates).
    procedure Present(AWindow: HWND; const APosition: TPoint; const ASource: TRect);
    property Width: Integer read FWidth;
    property Height: Integer read FHeight;
  end;

implementation

uses
  System.SysUtils;

constructor TLayeredSurface.Create(AWidth, AHeight: Integer);
var
  Info: TBitmapInfo;
begin
  inherited Create;
  FWidth := AWidth;
  FHeight := AHeight;

  FillChar(Info, SizeOf(Info), 0);
  Info.bmiHeader.biSize := SizeOf(TBitmapInfoHeader);
  Info.bmiHeader.biWidth := AWidth;
  Info.bmiHeader.biHeight := -AHeight; // top-down, row 0 is the top row
  Info.bmiHeader.biPlanes := 1;
  Info.bmiHeader.biBitCount := 32;
  Info.bmiHeader.biCompression := BI_RGB;

  FDC := CreateCompatibleDC(0);
  FBitmap := CreateDIBSection(FDC, Info, DIB_RGB_COLORS, FBits, 0, 0);
  if FBitmap = 0 then
    RaiseLastOSError;
  FOldBitmap := SelectObject(FDC, FBitmap);
end;

destructor TLayeredSurface.Destroy;
begin
  if FDC <> 0 then
  begin
    if FBitmap <> 0 then
    begin
      SelectObject(FDC, FOldBitmap);
      DeleteObject(FBitmap);
    end;
    DeleteDC(FDC);
  end;
  inherited;
end;

procedure TLayeredSurface.Clear;
begin
  FillChar(FBits^, FWidth * FHeight * 4, 0);
end;

function TLayeredSurface.CreateView: TGPBitmap;
begin
  Result := TGPBitmap.Create(FWidth, FHeight, FWidth * 4, PixelFormat32bppPARGB, PByte(FBits));
end;

function TLayeredSurface.AlphaAt(X, Y: Integer): Byte;
begin
  if (X < 0) or (Y < 0) or (X >= FWidth) or (Y >= FHeight) then
    Exit(0);
  Result := PByte(NativeUInt(FBits) + NativeUInt((Y * FWidth + X) * 4 + 3))^;
end;

procedure TLayeredSurface.Present(AWindow: HWND; const APosition: TPoint; const ASource: TRect);
var
  Blend: TBlendFunction;
  Size: TSize;
  Source, Dest: TPoint;
begin
  Blend.BlendOp := AC_SRC_OVER;
  Blend.BlendFlags := 0;
  Blend.SourceConstantAlpha := 255;
  Blend.AlphaFormat := AC_SRC_ALPHA;
  Size.cx := ASource.Width;
  Size.cy := ASource.Height;
  Source := ASource.TopLeft;
  Dest := APosition;
  if not UpdateLayeredWindow(AWindow, 0, @Dest, @Size, FDC, @Source, 0, @Blend, ULW_ALPHA) then
    RaiseLastOSError;
end;

end.
