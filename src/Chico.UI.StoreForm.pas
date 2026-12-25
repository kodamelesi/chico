unit Chico.UI.StoreForm;

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils, System.Generics.Collections,
  Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Winapi.GDIPOBJ,
  Chico.UI.Theme, Chico.UI.Controls, Chico.Characters.Store, Chico.AI.Client;

type
  /// Shows the characters of the catalog that are not on this computer yet.
  /// A click picks one, a double click downloads it at once, and the button
  /// downloads everything picked, one after the other. The window never
  /// waits for the network: the catalog, the pictures and each download run
  /// in the background, and the characters show up as their pictures arrive.
  ///
  /// A downloaded character lands in ATargetRoot, where the application
  /// finds it by itself.
  TStoreWindow = class(TForm)
  private
    FTheme: TTheme;
    FSource: string;
    FTargetRoot: string;
    FEntries: TArray<TStoreEntry>;
    FAvatars: TArray<TChicoAvatar>; // nil until the picture has arrived
    FGone: TArray<Boolean>;   // downloaded in this window
    FQueued: TArray<Boolean>; // waiting for its download, or in it
    FQueue: TList<Integer>;
    FFilter: TChicoChips;
    FFilterItems: TArray<string>;
    FSearch: TChicoEdit;
    FSearchKeys: TArray<string>;
    FImages: TObjectList<TGPBitmap>;
    FScroll: TScrollBox;
    FWait: TChicoSpinner;     // in the middle, while there is nothing to show yet
    FWaitText: TLabel;
    FWorking: TChicoSpinner;  // beside the status line
    FStatus: TLabel;
    FSelectAll: TChicoButton;
    FDownload: TChicoButton;
    FAlive: IAliveFlag;
    FBusy: Boolean;
    FArrived: Integer;
    FPicturesDone: Boolean;
    FBatchTotal: Integer;
    FBatchDone: Integer;
    FBatchFailed: Integer;
    FLastName: string;
    procedure IndexArrived(const AEntries: TArray<TStoreEntry>; const AError: string);
    procedure PictureArrived(AIndex: Integer; const ABytes: TBytes);
    procedure PicturesDone;
    procedure Arrange(AToTop: Boolean);
    procedure SetStatus(const AText: string);
    procedure UpdateButtons;
    function Offered(AIndex: Integer): Boolean;
    procedure Enqueue(const AIndexes: TArray<Integer>);
    procedure StartNext;
    procedure FilterChange(Sender: TObject);
    procedure SearchChange(Sender: TObject);
    procedure AvatarClick(Sender: TObject);
    procedure AvatarDblClick(Sender: TObject);
    procedure SelectAllClick(Sender: TObject);
    procedure DownloadClick(Sender: TObject);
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

/// A picture that no longer needs the bytes it came from; nil when they
/// are not a picture.
function BitmapFromBytes(const ABytes: TBytes): TGPBitmap;

implementation

uses
  System.Threading, Winapi.ActiveX, Winapi.GDIPAPI, Winapi.UxTheme, Vcl.Graphics,
  Chico.App.Strings, Chico.Characters.Pack;

type
  TControlEvents = class(TControl); // reaches OnDblClick

const
  Pad = 20;
  Gap = 10;
  AvatarWidth = 92;
  AvatarHeight = 112;
  AvatarsPerRow = 4;
  AvatarRows = 2;
  InnerWidth = AvatarsPerRow * AvatarWidth + (AvatarsPerRow - 1) * Gap;
  ControlHeight = 36;
  StatusHeight = 20;
  SectionGap = 14;
  FilterSpace = ControlHeight + Gap;
  WaitSize = 40;
  WorkingSize = 16;
  SelectWidth = 132;
  DownloadWidth = 124;
  CloseWidth = 88;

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
  Y, ListTop, ListHeight: Integer;
  CloseButton: TChicoButton;
  Source: string;
  Installed: TArray<string>;
  Alive: IAliveFlag;
begin
  CreateNew(nil);
  FAlive := NewAliveFlag;
  FImages := TObjectList<TGPBitmap>.Create(True);
  FQueue := TList<Integer>.Create;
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
  ListTop := Y;
  ListHeight := AvatarRows * (AvatarHeight + Gap) - Gap;
  FScroll := TScrollBox.Create(Self);
  FScroll.Parent := Self;
  FScroll.BorderStyle := bsNone;
  FScroll.ParentBackground := False;
  FScroll.Color := Color;
  FScroll.HorzScrollBar.Visible := False;
  FScroll.VertScrollBar.Tracking := True;
  FScroll.VertScrollBar.Increment := UiPx(AvatarHeight + Gap) div 2;
  FScroll.UseWheelForScrolling := True;
  FScroll.SetBounds(UiPx(Pad), UiPx(Y), UiPx(InnerWidth + Pad), UiPx(ListHeight));
  Inc(Y, ListHeight + SectionGap);

  // Shown in the middle of the empty list until the catalog is there.
  FWait := TChicoSpinner.Create(Self);
  FWait.Parent := FScroll;
  FWait.SetBounds(UiPx((InnerWidth - WaitSize) div 2), UiPx(ListHeight div 2 - WaitSize), UiPx(WaitSize), UiPx(WaitSize));
  FWaitText := TLabel.Create(Self);
  FWaitText.Parent := FScroll;
  FWaitText.AutoSize := False;
  FWaitText.Alignment := taCenter;
  FWaitText.Transparent := True;
  FWaitText.Font.Color := ToVclColor(FTheme.TextDim);
  FWaitText.Caption := SStoreLoading;
  FWaitText.SetBounds(0, UiPx(ListHeight div 2 + 12), UiPx(InnerWidth), UiPx(20));
  FWaitText.Visible := False;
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

  FSelectAll := TChicoButton.Create(Self);
  FSelectAll.Parent := Self;
  FSelectAll.Caption := SStoreSelectAll;
  FSelectAll.OnClick := SelectAllClick;
  FSelectAll.SetBounds(UiPx(Pad), UiPx(Y), UiPx(SelectWidth), UiPx(ControlHeight));
  FDownload := TChicoButton.Create(Self);
  FDownload.Parent := Self;
  FDownload.Accent := True;
  FDownload.OnClick := DownloadClick;
  FDownload.SetBounds(UiPx(Pad + InnerWidth - CloseWidth - Gap - DownloadWidth), UiPx(Y), UiPx(DownloadWidth),
    UiPx(ControlHeight));
  CloseButton := TChicoButton.Create(Self);
  CloseButton.Parent := Self;
  CloseButton.Caption := SClose;
  CloseButton.OnClick := CloseClick;
  CloseButton.SetBounds(UiPx(Pad + InnerWidth - CloseWidth), UiPx(Y), UiPx(CloseWidth), UiPx(ControlHeight));
  Inc(Y, ControlHeight);

  ClientWidth := UiPx(InnerWidth + 2 * Pad);
  ClientHeight := UiPx(Y + Pad);
  UpdateButtons;

  if FSource = '' then
  begin
    SetStatus(SStoreNotConfigured);
    Exit;
  end;

  FWait.Active := True;
  FWaitText.Visible := True;
  Source := FSource;
  Installed := Copy(AInstalled);
  Alive := FAlive;
  TTask.Run(
    procedure
    var
      All, Wanted: TArray<TStoreEntry>;
      Entry: TStoreEntry;
      Id, Problem: string;
      Known: Boolean;
      I: Integer;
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
            Wanted := Wanted + [Entry];
        end;
      except
        on E: Exception do
          Problem := E.Message;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            IndexArrived(Wanted, Problem);
        end);
      if Problem <> '' then
        Exit;

      // The pictures follow one by one, each shown as soon as it is here.
      for I := 0 to High(Wanted) do
      begin
        if not Alive.Alive then
          Exit;
        (procedure(AIndex: Integer; ABytes: TBytes)
        begin
          TThread.Queue(nil,
            procedure
            begin
              if Alive.Alive then
                PictureArrived(AIndex, ABytes);
            end);
        end)(I, LoadStoreThumbnail(Wanted[I]));
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            PicturesDone;
        end);
    end);
end;

destructor TStoreWindow.Destroy;
var
  Avatar: TChicoAvatar;
begin
  FAlive.Die; // a download still running reports to nobody
  for Avatar in FAvatars do
    if Assigned(Avatar) then
      Avatar.Image := nil;
  FImages.Free;
  FQueue.Free;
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

procedure TStoreWindow.SetStatus(const AText: string);
var
  Shift: Integer;
begin
  // The small ring turns beside the text while something is on its way.
  FWorking.Active := FBusy or (Length(FEntries) > 0) and not FPicturesDone;
  Shift := 0;
  if FWorking.Active then
    Shift := UiPx(WorkingSize + 8);
  FStatus.SetBounds(UiPx(Pad) + Shift, FStatus.Top, UiPx(InnerWidth) - Shift, FStatus.Height);
  FStatus.Caption := AText;
end;

function TStoreWindow.Offered(AIndex: Integer): Boolean;
begin
  Result := Assigned(FAvatars[AIndex]) and not FGone[AIndex];
end;

procedure TStoreWindow.UpdateButtons;
var
  I, Picked, Showing, PickedShowing: Integer;
begin
  Picked := 0;
  Showing := 0;
  PickedShowing := 0;
  for I := 0 to High(FAvatars) do
    if Offered(I) and not FQueued[I] then
    begin
      if FAvatars[I].Selected then
        Inc(Picked);
      if FAvatars[I].Visible then
      begin
        Inc(Showing);
        if FAvatars[I].Selected then
          Inc(PickedShowing);
      end;
    end;
  if Picked > 0 then
    FDownload.Caption := Format(SStoreDownloadCountFmt, [Picked])
  else
    FDownload.Caption := SStoreDownload;
  FDownload.Enabled := Picked > 0;
  // Once everything in sight is picked, the same button lets go of it.
  if (Showing > 0) and (PickedShowing = Showing) then
    FSelectAll.Caption := SStoreSelectNone
  else
    FSelectAll.Caption := SStoreSelectAll;
  FSelectAll.Enabled := Showing > 0;
end;

procedure TStoreWindow.IndexArrived(const AEntries: TArray<TStoreEntry>; const AError: string);
var
  I: Integer;
  Categories: TArray<string>;
  ListTop, ListBottom: Integer;
begin
  if (AError <> '') or (Length(AEntries) = 0) then
  begin
    FWait.Active := False;
    FWaitText.Visible := False;
    FPicturesDone := True;
    if AError <> '' then
      SetStatus(SStoreFailed)
    else
      SetStatus(SStoreEmpty);
    Exit;
  end;
  FEntries := AEntries;
  SetLength(FAvatars, Length(FEntries));
  SetLength(FGone, Length(FEntries));
  SetLength(FQueued, Length(FEntries));
  SetLength(Categories, Length(FEntries));
  SetLength(FSearchKeys, Length(FEntries));
  for I := 0 to High(FEntries) do
  begin
    Categories[I] := FEntries[I].Category;
    FSearchKeys[I] := SearchKey([FEntries[I].Id, FEntries[I].Name, FEntries[I].Category, FEntries[I].Tags,
      FEntries[I].Description]);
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
  // The ring stays in the middle until the first picture is there.
  FWait.Top := (FScroll.Height - FWait.Height) div 2 - UiPx(14);
  FWaitText.Top := FWait.Top + FWait.Height + UiPx(10);
  SetStatus(Format(SStoreShowingFmt, [0, Length(FEntries)]));
end;

procedure TStoreWindow.PictureArrived(AIndex: Integer; const ABytes: TBytes);
var
  Image: TGPBitmap;
  Avatar: TChicoAvatar;
begin
  if (AIndex < 0) or (AIndex > High(FEntries)) or Assigned(FAvatars[AIndex]) then
    Exit;
  FWait.Active := False;
  FWaitText.Visible := False;
  Image := BitmapFromBytes(ABytes);
  if Assigned(Image) then
    FImages.Add(Image);
  Avatar := TChicoAvatar.Create(Self);
  Avatar.Visible := False;
  Avatar.Parent := FScroll;
  Avatar.Caption := FEntries[AIndex].Name;
  Avatar.Image := Image;
  Avatar.Tag := AIndex;
  Avatar.OnClick := AvatarClick;
  TControlEvents(Avatar).OnDblClick := AvatarDblClick;
  FAvatars[AIndex] := Avatar;
  Inc(FArrived);
  Arrange(False);
  if not FBusy then
    SetStatus(Format(SStoreShowingFmt, [FArrived, Length(FEntries)]));
end;

procedure TStoreWindow.PicturesDone;
begin
  FPicturesDone := True;
  if not FBusy then
    SetStatus(SStorePick);
end;

procedure TStoreWindow.Arrange(AToTop: Boolean);
var
  Avatar: TChicoAvatar;
  I, Shown, Scrolled: Integer;
begin
  // The ones on offer close ranks after each download. Where the list is
  // scrolled to is kept unless what it shows has changed altogether.
  if AToTop then
    FScroll.VertScrollBar.Position := 0;
  Scrolled := FScroll.VertScrollBar.Position;
  Shown := 0;
  for I := 0 to High(FAvatars) do
  begin
    Avatar := FAvatars[I];
    if not Assigned(Avatar) then
      Continue;
    if Trim(FSearch.Text) <> '' then
      Avatar.Visible := not FGone[I] and MatchesSearch(FSearchKeys[I], FSearch.Text)
    else
      Avatar.Visible := not FGone[I] and
        InCategoryTab(FEntries[I].Category, FFilterItems, FFilter.ItemIndex, SCategoryOther);
    if Avatar.Visible then
    begin
      Avatar.SetBounds(UiPx((Shown mod AvatarsPerRow) * (AvatarWidth + Gap)),
        UiPx((Shown div AvatarsPerRow) * (AvatarHeight + Gap)) - Scrolled, UiPx(AvatarWidth), UiPx(AvatarHeight));
      Inc(Shown);
    end;
  end;
  UpdateButtons;
end;

procedure TStoreWindow.FilterChange(Sender: TObject);
begin
  // Picking a category ends a search.
  if Trim(FSearch.Text) <> '' then
    FSearch.Text := '';
  Arrange(True);
end;

procedure TStoreWindow.SearchChange(Sender: TObject);
begin
  if Length(FAvatars) = 0 then
    Exit;
  if Trim(FSearch.Text) <> '' then
    FFilter.ItemIndex := 0;
  Arrange(True);
end;

procedure TStoreWindow.AvatarClick(Sender: TObject);
var
  Index: Integer;
begin
  Index := (Sender as TControl).Tag;
  if FQueued[Index] then
    Exit; // already on its way
  FAvatars[Index].Selected := not FAvatars[Index].Selected;
  UpdateButtons;
end;

procedure TStoreWindow.AvatarDblClick(Sender: TObject);
begin
  // Just this one, at once, whatever else is picked.
  Enqueue([(Sender as TControl).Tag]);
end;

procedure TStoreWindow.SelectAllClick(Sender: TObject);
var
  I: Integer;
  Pick: Boolean;
begin
  Pick := FSelectAll.Caption = SStoreSelectAll;
  for I := 0 to High(FAvatars) do
    if Offered(I) and not FQueued[I] and FAvatars[I].Visible then
      FAvatars[I].Selected := Pick;
  UpdateButtons;
end;

procedure TStoreWindow.DownloadClick(Sender: TObject);
var
  I: Integer;
  Picked: TArray<Integer>;
begin
  for I := 0 to High(FAvatars) do
    if Offered(I) and not FQueued[I] and FAvatars[I].Selected then
      Picked := Picked + [I];
  Enqueue(Picked);
end;

procedure TStoreWindow.Enqueue(const AIndexes: TArray<Integer>);
var
  Index: Integer;
begin
  for Index in AIndexes do
    if Offered(Index) and not FQueued[Index] then
    begin
      FQueued[Index] := True;
      FAvatars[Index].Selected := True; // stays marked while it waits
      FQueue.Add(Index);
      Inc(FBatchTotal);
    end;
  UpdateButtons;
  if not FBusy then
    StartNext;
end;

procedure TStoreWindow.StartNext;
var
  Index, Done, Failed: Integer;
  Entry: TStoreEntry;
  Root: string;
  Alive: IAliveFlag;
begin
  if FQueue.Count = 0 then
  begin
    // The batch is over: say how it went.
    FBusy := False;
    Done := FBatchDone;
    Failed := FBatchFailed;
    FBatchTotal := 0;
    FBatchDone := 0;
    FBatchFailed := 0;
    if Done + Failed = 0 then
      Exit;
    if Failed = 0 then
    begin
      if Done = 1 then
        SetStatus(Format(SStoreInstalledFmt, [FLastName]))
      else
        SetStatus(Format(SStoreDoneFmt, [Done]));
    end
    else if Done + Failed = 1 then
      SetStatus(Format(SStoreDownloadFailedFmt, [FLastName]))
    else
      SetStatus(Format(SStoreDoneFailedFmt, [Done, Failed]));
    Exit;
  end;

  Index := FQueue[0];
  FQueue.Delete(0);
  Entry := FEntries[Index];
  Root := FTargetRoot;
  Alive := FAlive;
  FBusy := True;
  FLastName := Entry.Name;
  if FBatchTotal > 1 then
    SetStatus(Format(SStoreProgressFmt, [Entry.Name, FBatchDone + FBatchFailed + 1, FBatchTotal]))
  else
    SetStatus(Format(SStoreDownloadingFmt, [Entry.Name]));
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
  FQueued[AIndex] := False;
  if AError <> '' then
  begin
    // Stays in the list, no longer marked, so it can be tried again.
    Inc(FBatchFailed);
    FAvatars[AIndex].Selected := False;
  end
  else
  begin
    Inc(FBatchDone);
    FGone[AIndex] := True;
    FAvatars[AIndex].Selected := False;
  end;
  Arrange(False);
  StartNext;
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
