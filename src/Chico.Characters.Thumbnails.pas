unit Chico.Characters.Thumbnails;

interface

uses
  System.Generics.Collections, Winapi.GDIPOBJ,
  Chico.Characters.Pack;

type
  /// A picture of every character for the panel and the settings window:
  /// the first idle frame, cropped to the drawing. Made on first use and
  /// kept under %APPDATA%\Chico\thumbs, so the large sprite sheet of a
  /// character is opened once and not every time a window lists it.
  TCharacterThumbnails = class
  private
    FImages: TObjectDictionary<string, TGPBitmap>;
    function Build(APack: TCharacterPack): TGPBitmap;
    function CacheFile(APack: TCharacterPack): string;
    function LoadCached(APack: TCharacterPack): TGPBitmap;
    procedure SaveCached(APack: TCharacterPack; AImage: TGPBitmap);
  public
    constructor Create;
    destructor Destroy; override;
    /// Owned by this object. Nil when the pack's image cannot be read.
    function Get(APack: TCharacterPack): TGPBitmap;
    /// Forgets every picture. Nothing may still be showing one.
    procedure Clear;
  end;

implementation

uses
  System.SysUtils, System.Math, System.IOUtils, Winapi.ActiveX, Winapi.GDIPAPI, Winapi.GDIPUTIL;

const
  MaxSide = 192;
  VisibleAlpha = 16;

constructor TCharacterThumbnails.Create;
begin
  inherited;
  FImages := TObjectDictionary<string, TGPBitmap>.Create([doOwnsValues]);
end;

destructor TCharacterThumbnails.Destroy;
begin
  FImages.Free;
  inherited;
end;

function TCharacterThumbnails.Get(APack: TCharacterPack): TGPBitmap;
begin
  if not FImages.TryGetValue(APack.Id, Result) then
  begin
    try
      Result := LoadCached(APack);
      if Result = nil then
      begin
        Result := Build(APack);
        if Assigned(Result) then
          SaveCached(APack, Result);
      end;
    except
      Result := nil; // a missing picture must not take the window down
    end;
    FImages.Add(APack.Id, Result);
  end;
end;

procedure TCharacterThumbnails.Clear;
begin
  FImages.Clear;
end;

function TCharacterThumbnails.CacheFile(APack: TCharacterPack): string;
begin
  Result := TPath.Combine(GetEnvironmentVariable('APPDATA'), 'Chico\thumbs\' + LowerCase(APack.Id) + '.png');
end;

function TCharacterThumbnails.LoadCached(APack: TCharacterPack): TGPBitmap;
var
  Cached, Sheet, Ini: TDateTime;
  Source: TGPBitmap;
  Graphics: TGPGraphics;
  W, H: Integer;
begin
  Result := nil;
  // Stale as soon as the drawing or its description is newer.
  if not FileAge(CacheFile(APack), Cached) or not FileAge(APack.SheetFile, Sheet) or (Cached < Sheet) then
    Exit;
  if FileAge(TPath.Combine(ExtractFileDir(APack.SheetFile), 'pet.ini'), Ini) and (Cached < Ini) then
    Exit;

  Source := TGPBitmap.Create(CacheFile(APack));
  try
    W := Source.GetWidth;
    H := Source.GetHeight;
    if (Source.GetLastStatus <> Ok) or (W < 1) or (H < 1) or (W > MaxSide) or (H > MaxSide) then
      Exit;
    // Copied, so the file is not held open for as long as the picture lives.
    Result := TGPBitmap.Create(W, H, PixelFormat32bppARGB);
    Graphics := TGPGraphics.Create(Result);
    try
      Graphics.DrawImage(Source, 0, 0, W, H);
    finally
      Graphics.Free;
    end;
  finally
    Source.Free;
  end;
end;

procedure TCharacterThumbnails.SaveCached(APack: TCharacterPack; AImage: TGPBitmap);
var
  Encoder: TGUID;
begin
  try
    if GetEncoderClsid('image/png', Encoder) < 0 then
      Exit;
    ForceDirectories(ExtractFileDir(CacheFile(APack)));
    AImage.Save(CacheFile(APack), Encoder);
  except
    // it is made again next time
  end;
end;

function TCharacterThumbnails.Build(APack: TCharacterPack): TGPBitmap;
var
  Source, Cell: TGPBitmap;
  Graphics: TGPGraphics;
  Data: TBitmapData;
  Row: PByte;
  X, Y, Left, Top, Right, Bottom, W, H, Side, Target: Integer;
  Scale: Single;
begin
  Result := nil;
  Cell := nil;
  Source := TGPBitmap.Create(APack.SheetFile);
  try
    if Source.GetLastStatus <> Ok then
      Exit;
    W := APack.FrameWidth;
    H := APack.FrameHeight;
    Top := APack.Animation(akIdle).Row * H;
    if (W > Integer(Source.GetWidth)) or (Top + H > Integer(Source.GetHeight)) then
      Exit;
    Cell := Source.Clone(0, Top, W, H, PixelFormat32bppARGB);

    // Bounds of the drawing inside the frame.
    Left := W;
    Top := H;
    Right := 0;
    Bottom := 0;
    if Cell.LockBits(MakeRect(0, 0, W, H), ImageLockModeRead, PixelFormat32bppARGB, Data) <> Ok then
      Exit;
    try
      for Y := 0 to H - 1 do
      begin
        Row := PByte(NativeInt(Data.Scan0) + Y * Data.Stride);
        for X := 0 to W - 1 do
          if PByte(NativeInt(Row) + X * 4 + 3)^ >= VisibleAlpha then
          begin
            Left := Min(Left, X);
            Top := Min(Top, Y);
            Right := Max(Right, X + 1);
            Bottom := Max(Bottom, Y + 1);
          end;
      end;
    finally
      Cell.UnlockBits(Data);
    end;
    if (Right <= Left) or (Bottom <= Top) then
      Exit;

    // Centred in a square so it is not stretched when drawn.
    Side := Max(Right - Left, Bottom - Top);
    Target := Min(Side, MaxSide);
    Scale := Target / Side;
    Result := TGPBitmap.Create(Target, Target, PixelFormat32bppARGB);
    Graphics := TGPGraphics.Create(Result);
    try
      Graphics.SetInterpolationMode(InterpolationModeHighQualityBicubic);
      Graphics.SetPixelOffsetMode(PixelOffsetModeHalf);
      Graphics.DrawImage(Cell,
        MakeRect(Round((Side - (Right - Left)) / 2 * Scale), Round((Side - (Bottom - Top)) / 2 * Scale),
          Round((Right - Left) * Scale), Round((Bottom - Top) * Scale)),
        Left, Top, Right - Left, Bottom - Top, UnitPixel);
    finally
      Graphics.Free;
    end;
  finally
    Cell.Free;
    Source.Free;
  end;
end;

end.
