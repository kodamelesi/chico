unit Chico.Characters.Importer;

interface

uses
  System.SysUtils, System.Classes, System.Generics.Collections;

type
  EImport = class(Exception);

  /// Turns a character's source drawing into what the application loads.
  ///
  /// A character can be added by dropping a single picture, sheet1.png, in a
  /// new folder under the characters folder. The picture holds 18 drawings
  /// in 6 columns and 3 rows (they need not sit on an exact grid):
  ///   row 1: idle x4, sit x2     row 2: walk x6     row 3: sleep x2, drag x2, fall x2
  /// From it this class writes sheet.png, one animation per row in equal
  /// square frames with every drawing standing on the same line, and a
  /// pet.ini when the folder has none.
  TCharacterImporter = class
  private
    FRoot: string;
    FFailed: TDictionary<string, TDateTime>;
    FErrors: TStringList;
    function NeedsImport(const AFolder: string): Boolean;
    procedure Import(const AFolder: string);
  public
    constructor Create(const ARoot: string);
    destructor Destroy; override;
    /// Imports every folder whose sheet1.png is new or has changed. True
    /// when at least one character was written. A drawing that cannot be
    /// used is reported once in Errors and not tried again until it changes.
    function Scan: Boolean;
    /// "folder: reason" for the failures of the last Scan.
    property Errors: TStringList read FErrors;
  end;

implementation

uses
  Winapi.Windows, Winapi.ActiveX, System.IOUtils, System.Math, System.IniFiles,
  Winapi.GDIPAPI, Winapi.GDIPOBJ, Winapi.GDIPUTIL;

const
  SourceName = 'sheet1.png';
  TargetName = 'sheet.png';
  IniName = 'pet.ini';
  SourceColumns = 6;
  SourceRows = 3;
  TargetColumns = 6;
  TargetRows = 6;
  // Source alpha below LowAlpha is what background removal left behind; at
  // HighAlpha and above the drawing is meant to be solid.
  LowAlpha = 40;
  HighAlpha = 245;
  MinBlobArea = 150; // smaller detached specks are dropped
  BottomGap = 8;     // empty rows kept under the feet
  FrameStep = 16;
  SizeOnScreen = 96; // what one source cell is shown as at 100%

type
  TPlacement = record
    SourceRow, SourceColumn, TargetRow, TargetColumn: Integer;
  end;

const
  Layout: array[0..17] of TPlacement = (
    (SourceRow: 0; SourceColumn: 0; TargetRow: 0; TargetColumn: 0), // idle
    (SourceRow: 0; SourceColumn: 1; TargetRow: 0; TargetColumn: 1),
    (SourceRow: 0; SourceColumn: 2; TargetRow: 0; TargetColumn: 2),
    (SourceRow: 0; SourceColumn: 3; TargetRow: 0; TargetColumn: 3),
    (SourceRow: 1; SourceColumn: 0; TargetRow: 1; TargetColumn: 0), // walk
    (SourceRow: 1; SourceColumn: 1; TargetRow: 1; TargetColumn: 1),
    (SourceRow: 1; SourceColumn: 2; TargetRow: 1; TargetColumn: 2),
    (SourceRow: 1; SourceColumn: 3; TargetRow: 1; TargetColumn: 3),
    (SourceRow: 1; SourceColumn: 4; TargetRow: 1; TargetColumn: 4),
    (SourceRow: 1; SourceColumn: 5; TargetRow: 1; TargetColumn: 5),
    (SourceRow: 0; SourceColumn: 4; TargetRow: 2; TargetColumn: 0), // sit
    (SourceRow: 0; SourceColumn: 5; TargetRow: 2; TargetColumn: 1),
    (SourceRow: 2; SourceColumn: 0; TargetRow: 3; TargetColumn: 0), // sleep
    (SourceRow: 2; SourceColumn: 1; TargetRow: 3; TargetColumn: 1),
    (SourceRow: 2; SourceColumn: 2; TargetRow: 4; TargetColumn: 0), // drag
    (SourceRow: 2; SourceColumn: 3; TargetRow: 4; TargetColumn: 1),
    (SourceRow: 2; SourceColumn: 4; TargetRow: 5; TargetColumn: 0), // fall
    (SourceRow: 2; SourceColumn: 5; TargetRow: 5; TargetColumn: 1));

type
  TPixels = TArray<Cardinal>;

  TBlob = record
    Left, Top, Right, Bottom, Area: Integer; // Right and Bottom are exclusive
    SumX, SumY: Int64;
  end;

function AlphaOf(APixel: Cardinal): Integer; inline;
begin
  Result := APixel shr 24;
end;

/// The whole picture as $AARRGGBB values. The file is closed again on return.
function LoadPixels(const AFile: string; out AWidth, AHeight: Integer): TPixels;
var
  Bitmap: TGPBitmap;
  Data: TBitmapData;
  Y: Integer;
begin
  Bitmap := TGPBitmap.Create(AFile);
  try
    if Bitmap.GetLastStatus <> Ok then
      raise EImport.Create('the picture cannot be read');
    AWidth := Bitmap.GetWidth;
    AHeight := Bitmap.GetHeight;
    if (AWidth < SourceColumns * 16) or (AHeight < SourceRows * 16) then
      raise EImport.Create('the picture is too small');
    if Bitmap.LockBits(MakeRect(0, 0, AWidth, AHeight), ImageLockModeRead,
      PixelFormat32bppARGB, Data) <> Ok then
      raise EImport.Create('the picture cannot be read');
    try
      SetLength(Result, AWidth * AHeight);
      for Y := 0 to AHeight - 1 do
        Move(PByte(NativeInt(Data.Scan0) + Y * Data.Stride)^, Result[Y * AWidth], AWidth * 4);
    finally
      Bitmap.UnlockBits(Data);
    end;
  finally
    Bitmap.Free;
  end;
end;

procedure SavePng(const APixels: TPixels; AWidth, AHeight: Integer; const AFile: string);
var
  Bitmap: TGPBitmap;
  Encoder: TGUID;
begin
  if GetEncoderClsid('image/png', Encoder) < 0 then
    raise EImport.Create('no PNG encoder');
  Bitmap := TGPBitmap.Create(AWidth, AHeight, AWidth * 4, PixelFormat32bppARGB, PByte(APixels));
  try
    if Bitmap.Save(AFile, Encoder) <> Ok then
      raise EImport.Create('cannot write ' + ExtractFileName(AFile));
  finally
    Bitmap.Free;
  end;
end;

/// Labels every connected group of visible pixels. ALabels gets, per pixel,
/// the 1-based index of its blob in the result, or 0.
function FindBlobs(const APixels: TPixels; AWidth, AHeight: Integer; out ALabels: TArray<Integer>): TArray<TBlob>;
var
  Stack: TArray<Integer>;
  Top, Start, Pixel, X, Y, NX, NY, DX, DY, Neighbour, Count: Integer;
  Blob: TBlob;
begin
  SetLength(ALabels, AWidth * AHeight);
  SetLength(Stack, 4096);
  Count := 0;
  for Start := 0 to High(APixels) do
  begin
    if (ALabels[Start] <> 0) or (AlphaOf(APixels[Start]) < LowAlpha) then
      Continue;
    Inc(Count);
    Blob := Default(TBlob);
    Blob.Left := AWidth;
    Blob.Top := AHeight;
    ALabels[Start] := Count;
    Stack[0] := Start;
    Top := 1;
    while Top > 0 do
    begin
      Dec(Top);
      Pixel := Stack[Top];
      X := Pixel mod AWidth;
      Y := Pixel div AWidth;
      Inc(Blob.Area);
      Inc(Blob.SumX, X);
      Inc(Blob.SumY, Y);
      Blob.Left := Min(Blob.Left, X);
      Blob.Top := Min(Blob.Top, Y);
      Blob.Right := Max(Blob.Right, X + 1);
      Blob.Bottom := Max(Blob.Bottom, Y + 1);
      for DY := -1 to 1 do
        for DX := -1 to 1 do
        begin
          NX := X + DX;
          NY := Y + DY;
          if (NX < 0) or (NY < 0) or (NX >= AWidth) or (NY >= AHeight) then
            Continue;
          Neighbour := NY * AWidth + NX;
          if (ALabels[Neighbour] = 0) and (AlphaOf(APixels[Neighbour]) >= LowAlpha) then
          begin
            ALabels[Neighbour] := Count;
            if Top = Length(Stack) then
              SetLength(Stack, Length(Stack) * 2);
            Stack[Top] := Neighbour;
            Inc(Top);
          end;
        end;
    end;
    if Count > Length(Result) then
      SetLength(Result, Max(64, Length(Result) * 2));
    Result[Count - 1] := Blob;
  end;
  SetLength(Result, Count);
end;

function DisplayNameFor(const AFolderName: string): string;
begin
  Result := StringReplace(AFolderName, '_', ' ', [rfReplaceAll]);
  if Result <> '' then
    Result := AnsiUpperCase(Result[1]) + Copy(Result, 2);
end;

procedure WriteDefaultIni(const AFile, AName: string; AFrame: Integer; AScale: Double);
var
  Lines: TStringList;
begin
  Lines := TStringList.Create;
  try
    Lines.Add('[pet]');
    Lines.Add('name=' + AName);
    Lines.Add('sheet=' + TargetName);
    Lines.Add(Format('frameWidth=%d', [AFrame]));
    Lines.Add(Format('frameHeight=%d', [AFrame]));
    Lines.Add('facing=right');
    Lines.Add('walkSpeed=70');
    Lines.Add(Format('footOffset=%d', [BottomGap]));
    Lines.Add('scale=' + FormatFloat('0.####', AScale, TFormatSettings.Invariant));
    Lines.Add('');
    Lines.Add('[animations]');
    Lines.Add('idle=0,4,3');
    Lines.Add('walk=1,6,10');
    Lines.Add('sit=2,2,1.5');
    Lines.Add('sleep=3,2,1');
    Lines.Add('drag=4,2,6');
    Lines.Add('fall=5,2,8');
    Lines.Add('');
    Lines.Add('[lines]');
    Lines.Add('');
    Lines.Add('[reminders]');
    Lines.WriteBOM := False;
    Lines.SaveToFile(AFile, TEncoding.UTF8);
  finally
    Lines.Free;
  end;
end;

{ TCharacterImporter }

constructor TCharacterImporter.Create(const ARoot: string);
begin
  inherited Create;
  FRoot := ARoot;
  FFailed := TDictionary<string, TDateTime>.Create;
  FErrors := TStringList.Create;
end;

destructor TCharacterImporter.Destroy;
begin
  FErrors.Free;
  FFailed.Free;
  inherited;
end;

function TCharacterImporter.NeedsImport(const AFolder: string): Boolean;
var
  Source, Target: string;
  Changed, Made: TDateTime;
begin
  Source := TPath.Combine(AFolder, SourceName);
  if not FileExists(Source) then
    Exit(False);
  // A copied file keeps its old modification time but gets a new creation
  // time, so whichever is later says when the drawing arrived here.
  Changed := Max(TFile.GetLastWriteTime(Source), TFile.GetCreationTime(Source));
  if FFailed.TryGetValue(AFolder, Made) and (Made = Changed) then
    Exit(False);
  Target := TPath.Combine(AFolder, TargetName);
  Result := not FileExists(Target) or not FileExists(TPath.Combine(AFolder, IniName)) or
    (Changed > TFile.GetLastWriteTime(Target));
end;

procedure TCharacterImporter.Import(const AFolder: string);
var
  Source, Target, Temp, IniFile: string;
  Pixels, Output: TPixels;
  Labels, Owner: TArray<Integer>;
  Blobs: TArray<TBlob>;
  Boxes: array[0..SourceRows * SourceColumns - 1] of TRect;
  Found: array[0..SourceRows * SourceColumns - 1] of Boolean;
  Width, Height, I, Cell, Largest, Frame, IniFrame, X, Y, Left, Top, Alpha, From: Integer;
  CellWidth, CellHeight: Double;
  Box: TRect;
  Place: TPlacement;
  Ini: TMemIniFile;
  Probe: TFileStream;
begin
  Source := TPath.Combine(AFolder, SourceName);
  Target := TPath.Combine(AFolder, TargetName);
  IniFile := TPath.Combine(AFolder, IniName);

  // Fails while the file is still being copied in; Scan then simply tries
  // again on its next pass.
  Probe := TFileStream.Create(Source, fmOpenRead or fmShareDenyWrite);
  Probe.Free;

  Pixels := LoadPixels(Source, Width, Height);
  CellWidth := Width / SourceColumns;
  CellHeight := Height / SourceRows;

  // A drawing is every blob whose centre lies in its cell of the picture.
  Blobs := FindBlobs(Pixels, Width, Height, Labels);
  SetLength(Owner, Length(Blobs) + 1);
  FillChar(Found, SizeOf(Found), 0);
  for I := 0 to High(Blobs) do
  begin
    Owner[I + 1] := -1;
    if Blobs[I].Area < MinBlobArea then
      Continue;
    Cell := Min(SourceRows - 1, Trunc(Blobs[I].SumY / Blobs[I].Area / CellHeight)) * SourceColumns +
      Min(SourceColumns - 1, Trunc(Blobs[I].SumX / Blobs[I].Area / CellWidth));
    Owner[I + 1] := Cell;
    Box := Rect(Blobs[I].Left, Blobs[I].Top, Blobs[I].Right, Blobs[I].Bottom);
    if Found[Cell] then
      Boxes[Cell] := TRect.Union(Boxes[Cell], Box)
    else
      Boxes[Cell] := Box;
    Found[Cell] := True;
  end;

  Largest := 0;
  for Cell := 0 to High(Boxes) do
  begin
    if not Found[Cell] then
      raise EImport.CreateFmt('no drawing in row %d, column %d (18 drawings in 6 columns and 3 rows are expected)',
        [Cell div SourceColumns + 1, Cell mod SourceColumns + 1]);
    Largest := Max(Largest, Max(Boxes[Cell].Width, Boxes[Cell].Height));
  end;

  // An existing pet.ini decides the frame size; otherwise the smallest
  // that holds every drawing.
  Frame := (Largest + BottomGap + 2 + FrameStep - 1) div FrameStep * FrameStep;
  if FileExists(IniFile) then
  begin
    Ini := TMemIniFile.Create(IniFile, TEncoding.UTF8);
    try
      IniFrame := Ini.ReadInteger('pet', 'frameWidth', 0);
      if (IniFrame > 0) and (IniFrame <> Ini.ReadInteger('pet', 'frameHeight', 0)) then
        raise EImport.Create('pet.ini must have equal frameWidth and frameHeight');
    finally
      Ini.Free;
    end;
    if IniFrame > 0 then
    begin
      if IniFrame < Largest + BottomGap + 2 then
        raise EImport.CreateFmt('the drawings need frameWidth and frameHeight of at least %d in pet.ini', [Frame]);
      Frame := IniFrame;
    end;
  end;

  SetLength(Output, TargetColumns * Frame * TargetRows * Frame);
  for Place in Layout do
  begin
    Cell := Place.SourceRow * SourceColumns + Place.SourceColumn;
    Box := Boxes[Cell];
    // Sideways the drawing keeps its place relative to the middle of its
    // cell, so the artist's spacing between frames survives; it is only
    // pushed back when it would leave the frame.
    Left := Round(Frame / 2 + (Box.Left - (Place.SourceColumn + 0.5) * CellWidth));
    Left := EnsureRange(Left, 1, Max(1, Frame - 1 - Box.Width));
    Top := Frame - BottomGap - Box.Height; // standing on the common line
    for Y := 0 to Box.Height - 1 do
      for X := 0 to Box.Width - 1 do
      begin
        From := (Box.Top + Y) * Width + Box.Left + X;
        if (Labels[From] = 0) or (Owner[Labels[From]] <> Cell) then
          Continue;
        Alpha := AlphaOf(Pixels[From]);
        if Alpha >= HighAlpha then
          Alpha := 255
        else
          Alpha := (Alpha - LowAlpha) * 255 div (HighAlpha - LowAlpha);
        if Alpha > 0 then
          Output[(Place.TargetRow * Frame + Top + Y) * TargetColumns * Frame + Place.TargetColumn * Frame + Left + X] :=
            (Cardinal(Alpha) shl 24) or (Pixels[From] and $00FFFFFF);
      end;
  end;

  // Written beside the target and moved over it, so a half-written sheet
  // is never there to be loaded.
  Temp := Target + '.tmp';
  SavePng(Output, TargetColumns * Frame, TargetRows * Frame, Temp);
  if not MoveFileEx(PChar(Temp), PChar(Target), MOVEFILE_REPLACE_EXISTING) then
  begin
    System.SysUtils.DeleteFile(Temp);
    RaiseLastOSError;
  end;

  if not FileExists(IniFile) then
    WriteDefaultIni(IniFile, DisplayNameFor(ExtractFileName(AFolder)), Frame, SizeOnScreen / CellWidth);
end;

function TCharacterImporter.Scan: Boolean;
var
  Folder, Source: string;
begin
  Result := False;
  FErrors.Clear;
  if not TDirectory.Exists(FRoot) then
    Exit;
  for Folder in TDirectory.GetDirectories(FRoot) do
    try
      if not NeedsImport(Folder) then
        Continue;
      Import(Folder);
      FFailed.Remove(Folder);
      Result := True;
    except
      on EFOpenError do
        ; // still being copied; next pass
      on E: Exception do
      begin
        Source := TPath.Combine(Folder, SourceName);
        if FileExists(Source) then
          FFailed.AddOrSetValue(Folder, Max(TFile.GetLastWriteTime(Source), TFile.GetCreationTime(Source)));
        FErrors.Add(ExtractFileName(Folder) + ': ' + E.Message);
      end;
    end;
end;

end.
