unit Chico.Graphics.SpriteSheet;

interface

uses
  Winapi.Windows, System.Types, Chico.Graphics.LayeredSurface;

type
  /// A character's sprite sheet, decoded once into a single atlas at the
  /// final on-screen size. The sheet is a grid of equally sized frames: one
  /// animation per row. The atlas holds every frame twice, as drawn and
  /// mirrored, so showing a frame is only a change of source rectangle.
  TSpriteSheet = class
  private
    FAtlas: TLayeredSurface;
    FColumns: Integer;
    FRows: Integer;
    FCellWidth: Integer;
    FCellHeight: Integer;
    function ContentBounds(const ACell: TRect): TRect;
  public
    constructor Create(const AFileName: string; AFrameWidth, AFrameHeight: Integer;
      AScale: Double; APixelArt: Boolean);
    destructor Destroy; override;
    function FrameRect(ARow, AColumn: Integer; AMirrored: Boolean): TRect;
    /// Empty rows above the drawing in a frame, in atlas pixels.
    function TopInset(ARow, AColumn: Integer): Integer;
    /// Square icon of a frame, cropped to its drawing. The caller owns it.
    function CreateIcon(ARow, AColumn, ASize: Integer): HICON;
    property Atlas: TLayeredSurface read FAtlas;
    property Columns: Integer read FColumns;
    property Rows: Integer read FRows;
    property CellWidth: Integer read FCellWidth;
    property CellHeight: Integer read FCellHeight;
  end;

implementation

uses
  System.SysUtils, System.Math, Winapi.GDIPAPI, Winapi.GDIPOBJ;

const
  VisibleAlpha = 16;

constructor TSpriteSheet.Create(const AFileName: string; AFrameWidth, AFrameHeight: Integer;
  AScale: Double; APixelArt: Boolean);
var
  Source, Cell, View: TGPBitmap;
  Graphics: TGPGraphics;
  Attributes: TGPImageAttributes;
  Row, Column: Integer;
begin
  inherited Create;
  if not FileExists(AFileName) then
    raise EFileNotFoundException.Create('Sprite sheet not found: ' + AFileName);

  Source := TGPBitmap.Create(AFileName);
  try
    if Source.GetLastStatus <> Ok then
      raise Exception.Create('Sprite sheet could not be read: ' + AFileName);

    FColumns := Integer(Source.GetWidth) div AFrameWidth;
    FRows := Integer(Source.GetHeight) div AFrameHeight;
    if (FColumns < 1) or (FRows < 1) then
      raise Exception.CreateFmt('Sprite sheet is smaller than one %dx%d frame: %s',
        [AFrameWidth, AFrameHeight, AFileName]);

    FCellWidth := Max(1, Round(AFrameWidth * AScale));
    FCellHeight := Max(1, Round(AFrameHeight * AScale));
    FAtlas := TLayeredSurface.Create(FColumns * FCellWidth, FRows * FCellHeight * 2);
    FAtlas.Clear;

    View := FAtlas.CreateView;
    Graphics := TGPGraphics.Create(View);
    Attributes := TGPImageAttributes.Create;
    try
      if APixelArt then
        Graphics.SetInterpolationMode(InterpolationModeNearestNeighbor)
      else
        Graphics.SetInterpolationMode(InterpolationModeHighQualityBicubic);
      Graphics.SetPixelOffsetMode(PixelOffsetModeHalf);
      Attributes.SetWrapMode(WrapModeTileFlipXY);

      for Row := 0 to FRows - 1 do
        for Column := 0 to FColumns - 1 do
        begin
          // Each frame is cut out first so that scaling cannot pull in
          // pixels from the neighbouring frames.
          Cell := Source.Clone(Column * AFrameWidth, Row * AFrameHeight,
            AFrameWidth, AFrameHeight, PixelFormat32bppARGB);
          try
            Graphics.ResetTransform;
            Graphics.DrawImage(Cell,
              MakeRect(Column * FCellWidth, Row * FCellHeight, FCellWidth, FCellHeight),
              0, 0, AFrameWidth, AFrameHeight, UnitPixel, Attributes);

            Graphics.TranslateTransform((Column + 1) * FCellWidth, (Row + FRows) * FCellHeight);
            Graphics.ScaleTransform(-1, 1);
            Graphics.DrawImage(Cell, MakeRect(0, 0, FCellWidth, FCellHeight),
              0, 0, AFrameWidth, AFrameHeight, UnitPixel, Attributes);
          finally
            Cell.Free;
          end;
        end;
    finally
      Attributes.Free;
      Graphics.Free;
      View.Free;
    end;
  finally
    Source.Free;
  end;
end;

destructor TSpriteSheet.Destroy;
begin
  FAtlas.Free;
  inherited;
end;

function TSpriteSheet.FrameRect(ARow, AColumn: Integer; AMirrored: Boolean): TRect;
begin
  ARow := EnsureRange(ARow, 0, FRows - 1);
  AColumn := EnsureRange(AColumn, 0, FColumns - 1);
  if AMirrored then
    Inc(ARow, FRows);
  Result := Bounds(AColumn * FCellWidth, ARow * FCellHeight, FCellWidth, FCellHeight);
end;

function TSpriteSheet.ContentBounds(const ACell: TRect): TRect;
var
  X, Y: Integer;
begin
  Result := Rect(ACell.Right, ACell.Bottom, ACell.Left, ACell.Top);
  for Y := ACell.Top to ACell.Bottom - 1 do
    for X := ACell.Left to ACell.Right - 1 do
      if FAtlas.AlphaAt(X, Y) >= VisibleAlpha then
      begin
        Result.Left := Min(Result.Left, X);
        Result.Top := Min(Result.Top, Y);
        Result.Right := Max(Result.Right, X + 1);
        Result.Bottom := Max(Result.Bottom, Y + 1);
      end;
  if Result.IsEmpty then
    Result := ACell;
end;

function TSpriteSheet.TopInset(ARow, AColumn: Integer): Integer;
var
  Cell: TRect;
begin
  Cell := FrameRect(ARow, AColumn, False);
  Result := ContentBounds(Cell).Top - Cell.Top;
end;

function TSpriteSheet.CreateIcon(ARow, AColumn, ASize: Integer): HICON;
var
  Content: TRect;
  Side: Integer;
  View, Image: TGPBitmap;
  Graphics: TGPGraphics;
begin
  Result := 0;
  Content := ContentBounds(FrameRect(ARow, AColumn, False));
  Side := Max(Content.Width, Content.Height);

  View := FAtlas.CreateView;
  Image := TGPBitmap.Create(ASize, ASize, PixelFormat32bppARGB);
  Graphics := TGPGraphics.Create(Image);
  try
    Graphics.SetInterpolationMode(InterpolationModeHighQualityBicubic);
    Graphics.SetPixelOffsetMode(PixelOffsetModeHalf);
    // The drawing is centred in a square so it is not stretched.
    Graphics.DrawImage(View, MakeRect(0, 0, ASize, ASize),
      Content.Left - (Side - Content.Width) div 2,
      Content.Top - (Side - Content.Height) div 2,
      Side, Side, UnitPixel);
    Image.GetHICON(Result);
  finally
    Graphics.Free;
    Image.Free;
    View.Free;
  end;
end;

end.
