unit Chico.UI.StoreForm;

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils, System.Generics.Collections,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Winapi.GDIPOBJ,
  Chico.UI.Theme, Chico.UI.Controls, Chico.Characters.Store, Chico.AI.Client;

type
  /// Shows the characters of the catalog that are not on this computer yet;
  /// a click downloads one. The window never waits for the network: the
  /// catalog and each download run in the background.
  ///
  /// A downloaded character lands in ATargetRoot, where the application
  /// finds it by itself.
  TStoreWindow = class(TForm)
  private
    FTheme: TTheme;
    FSource: string;
    FTargetRoot: string;
    FEntries: TArray<TStoreEntry>;
    FAvatars: TArray<TChicoAvatar>;
    FGone: TArray<Boolean>; // downloaded in this window
    FFilter: TChicoChips;
    FFilterItems: TArray<string>;
    FSearch: TChicoEdit;
    FSearchKeys: TArray<string>;
    FImages: TObjectList<TGPBitmap>;
    FScroll: TScrollBox;
    FStatus: TLabel;
    FAlive: IAliveFlag;
    FBusy: Boolean;
    procedure IndexArrived(const AEntries: TArray<TStoreEntry>; const AError: string);
    procedure Arrange;
    procedure FilterChange(Sender: TObject);
    procedure SearchChange(Sender: TObject);
    procedure AvatarClick(Sender: TObject);
    procedure InstallDone(AIndex: Integer; const AError: string);
    procedure CloseClick(Sender: TObject);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
  public
    /// AInstalled: ids of the characters already on this computer.
    constructor CreateWindow(const ASource, ATargetRoot: string; const AInstalled: TArray<string>);
    destructor Destroy; override;
  end;

implementation

uses
  System.Threading, Winapi.ActiveX, Winapi.GDIPAPI, Winapi.UxTheme, Vcl.Graphics,
  Chico.App.Strings, Chico.Characters.Pack;

const
  Pad = 20;
  Gap = 10;
  AvatarWidth = 92;
  AvatarHeight = 112;
  AvatarsPerRow = 4;
  AvatarRows = 2;
  InnerWidth = AvatarsPerRow * AvatarWidth + (AvatarsPerRow - 1) * Gap;
  ControlHeight = 36;
  StatusHeight = 36;
  SectionGap = 14;
  FilterSpace = ControlHeight + Gap;

/// A picture that no longer needs the bytes it came from.
function BitmapFromBytes(const ABytes: TBytes): TGPBitmap;
var
  Stream: IStream;
  Source: TGPBitmap;
  Graphics: TGPGraphics;
begin
  Result := nil;
  if Length(ABytes) = 0 then
    Exit;
  Stream := TStreamAdapter.Create(TBytesStream.Create(ABytes), soOwned);
  Source := TGPBitmap.Create(Stream);
  try
    if (Source.GetLastStatus <> Ok) or (Source.GetWidth = 0) or (Source.GetHeight = 0) then
      Exit;
    Result := TGPBitmap.Create(Integer(Source.GetWidth), Integer(Source.GetHeight), PixelFormat32bppARGB);
    Graphics := TGPGraphics.Create(Result);
    try
      Graphics.DrawImage(Source, 0, 0, Integer(Source.GetWidth), Integer(Source.GetHeight));
    finally
      Graphics.Free;
    end;
  finally
    Source.Free;
  end;
end;

constructor TStoreWindow.CreateWindow(const ASource, ATargetRoot: string; const AInstalled: TArray<string>);
var
  Y: Integer;
  CloseButton: TChicoButton;
  Source: string;
  Installed: TArray<string>;
  Alive: IAliveFlag;
begin
  CreateNew(nil);
  FAlive := NewAliveFlag;
  FImages := TObjectList<TGPBitmap>.Create(True);
  FSource := ASource;
  FTargetRoot := ATargetRoot;
  FTheme := CurrentTheme;
  Scaled := False;
  BorderStyle := bsSingle;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;
  KeyPreview := True;
  Caption := SStoreTitle;
  Color := ToVclColor(FTheme.Window);
  Font.Name := 'Segoe UI';
  Font.Size := 9;

  Y := Pad;
  FSearch := TChicoEdit.Create(Self);
  FSearch.Parent := Self;
  FSearch.SetPlaceholder(SSearchHint);
  FSearch.OnChange := SearchChange;
  FSearch.SetBounds(UiPx(Pad), UiPx(Y), UiPx(InnerWidth), UiPx(ControlHeight));
  Inc(Y, ControlHeight + Gap);
  // Filled in once the catalog has arrived and its categories are known.
  FFilter := TChicoChips.Create(Self);
  FFilter.Parent := Self;
  FFilter.OnChange := FilterChange;
  FFilter.SetBounds(UiPx(Pad), UiPx(Y), UiPx(InnerWidth), UiPx(ControlHeight));
  FFilter.Visible := False;
  Inc(Y, FilterSpace);
  FScroll := TScrollBox.Create(Self);
  FScroll.Parent := Self;
  FScroll.BorderStyle := bsNone;
  FScroll.ParentBackground := False;
  FScroll.Color := Color;
  FScroll.HorzScrollBar.Visible := False;
  FScroll.VertScrollBar.Tracking := True;
  FScroll.VertScrollBar.Increment := UiPx(AvatarHeight + Gap) div 2;
  FScroll.UseWheelForScrolling := True;
  FScroll.SetBounds(UiPx(Pad), UiPx(Y), UiPx(InnerWidth + Pad), UiPx(AvatarRows * (AvatarHeight + Gap) - Gap));
  Inc(Y, AvatarRows * (AvatarHeight + Gap) - Gap + SectionGap);

  FStatus := TLabel.Create(Self);
  FStatus.Parent := Self;
  FStatus.AutoSize := False;
  FStatus.WordWrap := True;
  FStatus.Transparent := True;
  FStatus.Font.Color := ToVclColor(FTheme.TextDim);
  FStatus.SetBounds(UiPx(Pad), UiPx(Y), UiPx(InnerWidth - 104 - Gap), UiPx(StatusHeight));

  CloseButton := TChicoButton.Create(Self);
  CloseButton.Parent := Self;
  CloseButton.Caption := SClose;
  CloseButton.Accent := True;
  CloseButton.OnClick := CloseClick;
  CloseButton.SetBounds(UiPx(Pad + InnerWidth - 104), UiPx(Y), UiPx(104), UiPx(ControlHeight));
  Inc(Y, ControlHeight);

  ClientWidth := UiPx(InnerWidth + 2 * Pad);
  ClientHeight := UiPx(Y + Pad);

  if FSource = '' then
  begin
    FStatus.Caption := SStoreNotConfigured;
    Exit;
  end;

  FStatus.Caption := SStoreLoading;
  Source := FSource;
  Installed := Copy(AInstalled);
  Alive := FAlive;
  TTask.Run(
    procedure
    var
      All, Offered: TArray<TStoreEntry>;
      Entry: TStoreEntry;
      Id, Problem: string;
      Known: Boolean;
    begin
      Problem := '';
      try
        All := LoadStoreIndex(Source);
        for Entry in All do
        begin
          Known := False;
          for Id in Installed do
            if SameText(Id, Entry.Id) then
              Known := True;
          if not Known then
            Offered := Offered + [Entry];
        end;
        for var I := 0 to High(Offered) do
          Offered[I].Thumbnail := LoadStoreThumbnail(Offered[I]);
      except
        on E: Exception do
          Problem := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            IndexArrived(Offered, Problem);
        end);
    end);
end;

destructor TStoreWindow.Destroy;
var
  Avatar: TChicoAvatar;
begin
  FAlive.Die; // a download still running reports to nobody
  for Avatar in FAvatars do
    Avatar.Image := nil;
  FImages.Free;
  inherited;
end;

procedure TStoreWindow.CreateParams(var Params: TCreateParams);
begin
  inherited;
  Params.WndParent := 0;
  Params.ExStyle := Params.ExStyle or WS_EX_APPWINDOW;
end;

procedure TStoreWindow.CreateWnd;
begin
  inherited;
  ApplyWindowChrome(Handle, FTheme);
  if FTheme.Dark then
    SetWindowTheme(FScroll.Handle, 'DarkMode_Explorer', nil);
end;

procedure TStoreWindow.IndexArrived(const AEntries: TArray<TStoreEntry>; const AError: string);
var
  I: Integer;
  Image: TGPBitmap;
  Categories: TArray<string>;
  ListTop, ListBottom: Integer;
begin
  if AError <> '' then
  begin
    FStatus.Caption := SStoreFailed;
    Exit;
  end;
  FEntries := AEntries;
  SetLength(FAvatars, Length(FEntries));
  SetLength(FGone, Length(FEntries));
  SetLength(Categories, Length(FEntries));
  SetLength(FSearchKeys, Length(FEntries));
  for I := 0 to High(FEntries) do
  begin
    Categories[I] := FEntries[I].Category;
    FSearchKeys[I] := SearchKey([FEntries[I].Id, FEntries[I].Name, FEntries[I].Category, FEntries[I].Tags,
      FEntries[I].Description]);
    Image := BitmapFromBytes(FEntries[I].Thumbnail);
    if Assigned(Image) then
      FImages.Add(Image);
    FAvatars[I] := TChicoAvatar.Create(Self);
    FAvatars[I].Parent := FScroll;
    FAvatars[I].Caption := FEntries[I].Name;
    FAvatars[I].Image := Image;
    FAvatars[I].Tag := I;
    FAvatars[I].OnClick := AvatarClick;
  end;
  FFilterItems := CategoryTabs(Categories, SCategoryAll, SCategoryOther);
  FFilter.Items := FFilterItems;
  FFilter.ItemIndex := 0;
  FFilter.Visible := Length(FFilterItems) > 1;
  // The labels take the rows they need; the list has what is left.
  ListBottom := FScroll.Top + FScroll.Height;
  ListTop := FFilter.Top;
  if FFilter.Visible then
  begin
    FFilter.Height := FFilter.HeightFor(FFilter.Width);
    ListTop := FFilter.Top + FFilter.Height + UiPx(Gap);
  end;
  FScroll.SetBounds(FScroll.Left, ListTop, FScroll.Width, ListBottom - ListTop);
  Arrange;
  if Length(FEntries) = 0 then
    FStatus.Caption := SStoreEmpty
  else
    FStatus.Caption := SStorePick;
end;

procedure TStoreWindow.Arrange;
var
  Avatar: TChicoAvatar;
  I, Shown: Integer;
begin
  // The ones still on offer close ranks after each download.
  FScroll.VertScrollBar.Position := 0;
  Shown := 0;
  for I := 0 to High(FAvatars) do
  begin
    Avatar := FAvatars[I];
    if Trim(FSearch.Text) <> '' then
      Avatar.Visible := not FGone[I] and MatchesSearch(FSearchKeys[I], FSearch.Text)
    else
      Avatar.Visible := not FGone[I] and
        InCategoryTab(FEntries[I].Category, FFilterItems, FFilter.ItemIndex, SCategoryOther);
    if Avatar.Visible then
    begin
      Avatar.SetBounds(UiPx((Shown mod AvatarsPerRow) * (AvatarWidth + Gap)),
        UiPx((Shown div AvatarsPerRow) * (AvatarHeight + Gap)), UiPx(AvatarWidth), UiPx(AvatarHeight));
      Inc(Shown);
    end;
  end;
end;

procedure TStoreWindow.FilterChange(Sender: TObject);
begin
  // Picking a category ends a search.
  if Trim(FSearch.Text) <> '' then
    FSearch.Text := '';
  Arrange;
end;

procedure TStoreWindow.SearchChange(Sender: TObject);
begin
  if Length(FAvatars) = 0 then
    Exit;
  if Trim(FSearch.Text) <> '' then
    FFilter.ItemIndex := 0;
  Arrange;
end;

procedure TStoreWindow.AvatarClick(Sender: TObject);
var
  Index: Integer;
  Entry: TStoreEntry;
  Root: string;
  Alive: IAliveFlag;
begin
  if FBusy then
    Exit; // one at a time
  Index := (Sender as TControl).Tag;
  Entry := FEntries[Index];
  Root := FTargetRoot;
  Alive := FAlive;
  FBusy := True;
  FStatus.Caption := Format(SStoreDownloadingFmt, [Entry.Name]);
  TTask.Run(
    procedure
    var
      Problem: string;
    begin
      Problem := '';
      try
        InstallStoreEntry(Entry, Root);
      except
        on E: Exception do
          Problem := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            InstallDone(Index, Problem);
        end);
    end);
end;

procedure TStoreWindow.InstallDone(AIndex: Integer; const AError: string);
begin
  FBusy := False;
  if AError <> '' then
  begin
    FStatus.Caption := Format(SStoreDownloadFailedFmt, [FEntries[AIndex].Name]);
    Exit;
  end;
  FGone[AIndex] := True;
  Arrange;
  FStatus.Caption := Format(SStoreInstalledFmt, [FEntries[AIndex].Name]);
end;

procedure TStoreWindow.CloseClick(Sender: TObject);
begin
  Close;
end;

procedure TStoreWindow.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if Key = VK_ESCAPE then
    Close;
end;

end.
