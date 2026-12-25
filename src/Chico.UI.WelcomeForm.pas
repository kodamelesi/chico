unit Chico.UI.WelcomeForm;

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils, System.Generics.Collections, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Winapi.GDIPOBJ,
  Chico.App.Settings, Chico.App.Strings, Chico.Characters.Pack, Chico.Characters.Thumbnails,
  Chico.Characters.Store, Chico.UI.Theme, Chico.UI.Controls, Chico.AI.Client;

type
  /// A character offered in the second step: one already on this computer,
  /// or one of the catalog that is downloaded when it is chosen.
  TWizardItem = record
    Id, Name, Key: string;
    Pack: TCharacterPack; // nil for one from the catalog
    Image: TGPBitmap;     // not owned by the item
    Remote: Boolean;      // still to be downloaded
    Entry: TStoreEntry;
  end;

  /// Shown once, the first time the application runs: three steps that
  /// set the language, pick the character and ask for the two names.
  TWelcomeWindow = class(TForm)
  private const
    PageCount = 3;
    Columns = 4;
    Rows = 2;
  private
    FTheme: TTheme;
    FSettings: TSettings;
    FCatalog: TCharacterCatalog;
    FThumbnails: TCharacterThumbnails;
    FPage: Integer;
    FCharacterId: string;
    FNamedFor: string;
    FLocal, FRemote: TArray<TWizardItem>;
    FFound: TArray<TWizardItem>;
    FSource, FTargetRoot: string;
    FAlive: IAliveFlag;
    FImages: TObjectList<TGPBitmap>;          // the catalog's pictures
    FPictures: TDictionary<string, TGPBitmap>; // the same, by character
    FDownloaded: TArray<string>;
    FLoadRun: Integer;       // which reading of the catalog is current
    FLoadedFor: string;      // the language it was read in
    FLoading: Boolean;
    FDownloading: Boolean;
    FWorking: TChicoSpinner;
    FGridPage: Integer;
    FTitle, FSubtitle, FStep, FGridStep, FNoResult, FPetLabel: TLabel;
    FPicture: TChicoAvatar;
    FLanguage: TChicoSegmented;
    FSearch: TChicoEdit;
    FCells: array[0..Columns * Rows - 1] of TChicoAvatar;
    FPrevious, FFollowing, FBack, FNext: TChicoButton;
    FUserName, FPetName: TChicoEdit;
    FAccepted: Boolean;
    FOnLanguage: TNotifyEvent;
    FOnDone: TNotifyEvent;
    function AddLabel(ATop, AHeight: Integer; ABold: Boolean): TLabel;
    function Chosen: TWizardItem;
    procedure ListLocal;
    procedure LoadCatalog;
    procedure CatalogItem(ARun: Integer; const AEntry: TStoreEntry; const ABytes: TBytes);
    procedure CatalogDone(ARun: Integer);
    procedure Download(const AItem: TWizardItem);
    procedure Downloaded(const AId, AError: string);
    procedure SetWorking;
    function GridPages: Integer;
    procedure ShowPage(APage: Integer);
    procedure ApplyTexts;
    procedure Search(AKeepPage: Boolean = False);
    procedure FillGrid;
    procedure LanguageChange(Sender: TObject);
    procedure SearchChange(Sender: TObject);
    procedure CellClick(Sender: TObject);
    procedure GridTurn(Sender: TObject);
    procedure BackClick(Sender: TObject);
    procedure NextClick(Sender: TObject);
    function GetUserName: string;
    function GetPetName: string;
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure DoClose(var Action: TCloseAction); override;
  public
    /// Nothing passed in is owned; all of it must outlive the window.
    /// ASource: the catalog of characters to download, empty for none;
    /// ATargetRoot: where a downloaded one is put.
    constructor CreateWindow(ASettings: TSettings; ACatalog: TCharacterCatalog;
      AThumbnails: TCharacterThumbnails; const ACharacterId, ASource, ATargetRoot: string);
    destructor Destroy; override;
    /// False when the window was closed before the last step was done.
    property Accepted: Boolean read FAccepted;
    property CharacterId: string read FCharacterId;
    property UserName: string read GetUserName;
    property PetName: string read GetPetName;
    /// Fired when another language is picked, with it already written to
    /// the settings. The handler puts it to work; the window then reads
    /// its texts again.
    property OnLanguage: TNotifyEvent read FOnLanguage write FOnLanguage;
    /// Fired when the window closes, however that happens.
    property OnDone: TNotifyEvent read FOnDone write FOnDone;
  end;

implementation

uses
  System.Math, System.Threading, Vcl.Graphics, Chico.UI.StoreForm;

const
  Pad = 24;
  Gap = 8;
  CellWidth = 80;
  CellHeight = 96;
  InnerWidth = 4 * CellWidth + 3 * Gap;
  PictureSize = 96;
  FieldHeight = 38;
  BodyTop = 92;
  BodyHeight = 262;
  MaxNameLength = 24;

constructor TWelcomeWindow.CreateWindow(ASettings: TSettings; ACatalog: TCharacterCatalog;
  AThumbnails: TCharacterThumbnails; const ACharacterId, ASource, ATargetRoot: string);
var
  I, Y: Integer;

  procedure Place(AControl: TControl; ALeft, ATop, AWidth, AHeight: Integer);
  begin
    AControl.Parent := Self;
    AControl.SetBounds(UiPx(ALeft), UiPx(ATop), UiPx(AWidth), UiPx(AHeight));
  end;

  function Button(ALeft, ATop, AWidth: Integer; AClick: TNotifyEvent): TChicoButton;
  begin
    Result := TChicoButton.Create(Self);
    Result.OnClick := AClick;
    Place(Result, ALeft, ATop, AWidth, FieldHeight);
  end;

begin
  CreateNew(nil);
  FTheme := CurrentTheme;
  FSettings := ASettings;
  FCatalog := ACatalog;
  FThumbnails := AThumbnails;
  FCharacterId := ACharacterId;
  FSource := ASource;
  FTargetRoot := ATargetRoot;
  FAlive := NewAliveFlag;
  FImages := TObjectList<TGPBitmap>.Create(True);
  FPictures := TDictionary<string, TGPBitmap>.Create;
  Scaled := False;
  BorderStyle := bsSingle;
  BorderIcons := [biSystemMenu];
  Position := poScreenCenter;
  KeyPreview := True;
  Color := ToVclColor(FTheme.Window);
  Font.Name := 'Segoe UI';
  Font.Size := 9;

  // Every step: a heading and a line under it.
  FTitle := AddLabel(Pad - 4, 28, True);
  FTitle.Alignment := taCenter;
  FSubtitle := AddLabel(Pad + 28, 36, False);
  FSubtitle.Alignment := taCenter;
  FSubtitle.WordWrap := True;

  // Step 1: the language, under the character's picture. Step 3 shows
  // the picture again, beside nothing but the name fields.
  FPicture := TChicoAvatar.Create(Self);
  FPicture.Cursor := crDefault;
  Place(FPicture, Pad + (InnerWidth - PictureSize) div 2, BodyTop + 8, PictureSize, PictureSize);

  FLanguage := TChicoSegmented.Create(Self);
  FLanguage.Items := [LanguageNames[lgTurkish], LanguageNames[lgEnglish]];
  FLanguage.ItemIndex := Ord(CurrentLanguage);
  FLanguage.OnChange := LanguageChange;
  Place(FLanguage, Pad + 52, BodyTop + PictureSize + 44, InnerWidth - 104, FieldHeight);

  // Step 2: the characters, a screenful at a time.
  FSearch := TChicoEdit.Create(Self);
  FSearch.OnChange := SearchChange;
  Place(FSearch, Pad, BodyTop, InnerWidth, FieldHeight);
  Y := BodyTop + FieldHeight + Gap;
  for I := 0 to High(FCells) do
  begin
    FCells[I] := TChicoAvatar.Create(Self);
    FCells[I].Tag := I;
    FCells[I].OnClick := CellClick;
    Place(FCells[I], Pad + (I mod Columns) * (CellWidth + Gap), Y + (I div Columns) * (CellHeight + Gap),
      CellWidth, CellHeight);
  end;
  FNoResult := AddLabel(Y + CellHeight - 10, 20, False);
  FNoResult.Alignment := taCenter;
  Y := BodyTop + BodyHeight - 4;
  FPrevious := Button(Pad + InnerWidth div 2 - 92, Y, 44, GridTurn);
  FPrevious.Caption := #$2039;
  FFollowing := Button(Pad + InnerWidth div 2 + 48, Y, 44, GridTurn);
  FFollowing.Caption := #$203A;
  FGridStep := AddLabel(Y + 10, 20, False);
  FGridStep.Alignment := taCenter;
  // Turns while the catalog is on its way or a character is being fetched.
  FWorking := TChicoSpinner.Create(Self);
  Place(FWorking, Pad + InnerWidth - 22, Y + 9, 20, 20);

  // Step 3: the names.
  Y := BodyTop + PictureSize + 16;
  FUserName := TChicoEdit.Create(Self);
  FUserName.MaxLength := MaxNameLength;
  Place(FUserName, Pad, Y, InnerWidth, FieldHeight);
  Inc(Y, FieldHeight + 14);
  FPetLabel := AddLabel(Y, 20, False);
  Inc(Y, 24);
  FPetName := TChicoEdit.Create(Self);
  FPetName.MaxLength := MaxNameLength;
  Place(FPetName, Pad, Y, InnerWidth, FieldHeight);

  // Under every step: back, where we are, on.
  Y := BodyTop + BodyHeight + FieldHeight + 14;
  FBack := Button(Pad, Y, 104, BackClick);
  FNext := Button(Pad + InnerWidth - 136, Y, 136, NextClick);
  FNext.Accent := True;
  FStep := AddLabel(Y + 10, 20, False);
  FStep.SetBounds(UiPx(Pad + 104), UiPx(Y + 10), UiPx(InnerWidth - 240), UiPx(20));
  FStep.Alignment := taCenter;

  ClientWidth := UiPx(InnerWidth + 2 * Pad);
  ClientHeight := UiPx(Y + FieldHeight + Pad);

  ListLocal;
  Search;
  ShowPage(0);
end;

destructor TWelcomeWindow.Destroy;
var
  Cell: TChicoAvatar;
begin
  FAlive.Die; // what is still on its way reports to nobody
  for Cell in FCells do
    Cell.Image := nil;
  FPicture.Image := nil;
  FPictures.Free;
  FImages.Free;
  inherited;
end;

procedure TWelcomeWindow.CreateParams(var Params: TCreateParams);
begin
  inherited;
  // Not owned by the always-on-top pet window.
  Params.WndParent := 0;
  Params.ExStyle := Params.ExStyle or WS_EX_APPWINDOW;
end;

procedure TWelcomeWindow.CreateWnd;
begin
  inherited;
  ApplyWindowChrome(Handle, FTheme);
end;

function TWelcomeWindow.AddLabel(ATop, AHeight: Integer; ABold: Boolean): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := Self;
  Result.AutoSize := False;
  Result.SetBounds(UiPx(Pad), UiPx(ATop), UiPx(InnerWidth), UiPx(AHeight));
  Result.Transparent := True;
  if ABold then
  begin
    Result.Font.Name := 'Segoe UI Semibold';
    Result.Font.Size := 13;
    Result.Font.Color := ToVclColor(FTheme.Text);
  end
  else
    Result.Font.Color := ToVclColor(FTheme.TextDim);
end;

function TWelcomeWindow.Chosen: TWizardItem;
var
  Item: TWizardItem;
begin
  for Item in FLocal do
    if SameText(Item.Id, FCharacterId) then
      Exit(Item);
  for Item in FRemote do
    if SameText(Item.Id, FCharacterId) then
      Exit(Item);
  Result := FLocal[0];
end;

procedure TWelcomeWindow.ListLocal;
var
  I: Integer;
  Pack: TCharacterPack;
  Item: TWizardItem;
begin
  // Read again after a change of language: names and tags follow it.
  FLocal := nil;
  for I := 0 to FCatalog.Count - 1 do
  begin
    Pack := FCatalog[I];
    Item := Default(TWizardItem);
    Item.Id := Pack.Id;
    Item.Name := Pack.Name;
    Item.Key := SearchKey([Pack.Id, Pack.Name, Pack.Category, Pack.Tags]);
    Item.Pack := Pack;
    Item.Image := FThumbnails.Get(Pack);
    FLocal := FLocal + [Item];
  end;
end;

procedure TWelcomeWindow.SetWorking;
begin
  FWorking.Active := (FPage = 1) and (FLoading or FDownloading);
end;

procedure TWelcomeWindow.LoadCatalog;
var
  Source: string;
  Known, Have: TArray<string>;
  Item: TWizardItem;
  Id: string;
  Run: Integer;
  Alive: IAliveFlag;
begin
  // Once per language; a catalog that cannot be reached is simply left out.
  if (FSource = '') or (FLoadedFor = LanguageCodes[CurrentLanguage]) then
    Exit;
  FLoadedFor := LanguageCodes[CurrentLanguage];
  Inc(FLoadRun);
  FRemote := nil;
  FLoading := True;
  SetWorking;
  Source := FSource;
  for Item in FLocal do
    Known := Known + [Item.Id];
  for Id in FPictures.Keys do
    Have := Have + [Id];
  Run := FLoadRun;
  Alive := FAlive;
  TTask.Run(
    procedure
    var
      All: TArray<TStoreEntry>;
      Entry: TStoreEntry;
      Seen, Cached: Boolean;
      Other: string;
    begin
      try
        All := LoadStoreIndex(Source);
      except
        All := nil;
      end;
      for Entry in All do
      begin
        if not Alive.Alive then
          Exit;
        Seen := False;
        for Other in Known do
          if SameText(Other, Entry.Id) then
            Seen := True;
        if Seen then
          Continue;
        Cached := False;
        for Other in Have do
          if SameText(Other, Entry.Id) then
            Cached := True;
        (procedure(AEntry: TStoreEntry; ABytes: TBytes)
        begin
          TThread.Queue(nil,
            procedure
            begin
              if Alive.Alive then
                CatalogItem(Run, AEntry, ABytes);
            end);
        end)(Entry, TFunc<TBytes>(
          function: TBytes
          begin
            if Cached then
              Result := nil
            else
              Result := LoadStoreThumbnail(Entry);
          end)());
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            CatalogDone(Run);
        end);
    end);
end;

procedure TWelcomeWindow.CatalogItem(ARun: Integer; const AEntry: TStoreEntry; const ABytes: TBytes);
var
  Item: TWizardItem;
  Image: TGPBitmap;
  Id: string;
begin
  if ARun <> FLoadRun then
    Exit; // read in a language that has been left since
  if not FPictures.TryGetValue(LowerCase(AEntry.Id), Image) then
  begin
    Image := BitmapFromBytes(ABytes);
    if Assigned(Image) then
    begin
      FImages.Add(Image);
      FPictures.Add(LowerCase(AEntry.Id), Image);
    end;
  end;
  Item := Default(TWizardItem);
  Item.Id := AEntry.Id;
  Item.Name := AEntry.Name;
  Item.Key := SearchKey([AEntry.Id, AEntry.Name, AEntry.Category, AEntry.Tags, AEntry.Description]);
  Item.Image := Image;
  Item.Entry := AEntry;
  Item.Remote := True;
  for Id in FDownloaded do
    if SameText(Id, AEntry.Id) then
      Item.Remote := False;
  FRemote := FRemote + [Item];
  Search(True);
  if FPage = 1 then
    FillGrid;
end;

procedure TWelcomeWindow.CatalogDone(ARun: Integer);
begin
  if ARun <> FLoadRun then
    Exit;
  FLoading := False;
  SetWorking;
end;

procedure TWelcomeWindow.Download(const AItem: TWizardItem);
var
  Entry: TStoreEntry;
  Root, Id: string;
  Alive: IAliveFlag;
begin
  FDownloading := True;
  FNext.Enabled := False;
  FBack.Enabled := False;
  FSubtitle.Caption := Format(SStoreDownloadingFmt, [AItem.Name]);
  SetWorking;
  Entry := AItem.Entry;
  Id := AItem.Id;
  Root := FTargetRoot;
  Alive := FAlive;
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
            Downloaded(Id, Problem);
        end);
    end);
end;

procedure TWelcomeWindow.Downloaded(const AId, AError: string);
var
  I: Integer;
  Name: string;
begin
  FDownloading := False;
  FNext.Enabled := True;
  FBack.Enabled := True;
  SetWorking;
  Name := AId;
  for I := 0 to High(FRemote) do
    if SameText(FRemote[I].Id, AId) then
    begin
      Name := FRemote[I].Name;
      if AError = '' then
        FRemote[I].Remote := False;
    end;
  if AError <> '' then
  begin
    // Stays on this step; another character can be picked, or this one tried again.
    FSubtitle.Caption := Format(SStoreDownloadFailedFmt, [Name]);
    Exit;
  end;
  FDownloaded := FDownloaded + [AId];
  Search(True);
  if SameText(AId, FCharacterId) and (FPage = 1) then
    ShowPage(2);
end;

function TWelcomeWindow.GridPages: Integer;
begin
  Result := Max(1, (Length(FFound) + Length(FCells) - 1) div Length(FCells));
end;

procedure TWelcomeWindow.ShowPage(APage: Integer);
var
  Cell: TChicoAvatar;
begin
  FPage := EnsureRange(APage, 0, PageCount - 1);

  FPicture.Visible := FPage <> 1;
  FLanguage.Visible := FPage = 0;
  FSearch.Visible := FPage = 1;
  for Cell in FCells do
    Cell.Visible := False;
  FNoResult.Visible := False;
  FPrevious.Visible := FPage = 1;
  FFollowing.Visible := FPage = 1;
  FGridStep.Visible := FPage = 1;
  FUserName.Visible := FPage = 2;
  FPetLabel.Visible := FPage = 2;
  FPetName.Visible := FPage = 2;
  FBack.Visible := FPage > 0;

  FPicture.Image := Chosen.Image;
  FPicture.Invalidate;
  ApplyTexts;
  SetWorking;
  case FPage of
    1:
      begin
        LoadCatalog;
        FillGrid;
        if Visible then
          FSearch.FocusText;
      end;
    2:
      if Visible then
        FUserName.FocusText;
  end;
end;

procedure TWelcomeWindow.ApplyTexts;
var
  Name, Key: string;
begin
  Name := FSettings.PetName(Chosen.Id, Chosen.Name);
  Caption := SWelcomeTitle;
  if FDownloading then
    Exit; // the line under the heading says what is being fetched
  case FPage of
    0:
      begin
        FTitle.Caption := Format(SWelcomeHelloFmt, [Name]);
        FSubtitle.Caption := SWizardLanguage;
      end;
    1:
      begin
        FTitle.Caption := SWizardCharacter;
        FSubtitle.Caption := SWizardCharacterHint;
      end;
  else
    FTitle.Caption := Format(SWelcomeHelloFmt, [Name]);
    FSubtitle.Caption := SWelcomeAsk;
  end;
  FSearch.SetPlaceholder(SSearchHint);
  FNoResult.Caption := SSearchNone;
  FPetLabel.Caption := SWelcomePetName;
  FBack.Caption := SBack;
  if FPage = PageCount - 1 then
    FNext.Caption := SWelcomeStart
  else
    FNext.Caption := SNext;
  FStep.Caption := Format('%d / %d', [FPage + 1, PageCount]);

  // The name offered follows the character and the language until the
  // step that asks for it has been seen with them.
  Key := Chosen.Id + '|' + LanguageCodes[CurrentLanguage];
  if Key <> FNamedFor then
  begin
    FNamedFor := Key;
    FPetName.Text := Name;
  end;
end;

procedure TWelcomeWindow.Search(AKeepPage: Boolean);
var
  I: Integer;
  Item: TWizardItem;
begin
  // The ones on this computer first, then the catalog's as they arrive.
  FFound := nil;
  for Item in FLocal do
    if MatchesSearch(Item.Key, FSearch.Text) then
      FFound := FFound + [Item];
  for Item in FRemote do
    if MatchesSearch(Item.Key, FSearch.Text) then
      FFound := FFound + [Item];
  if AKeepPage then
    Exit;
  // Opens on the screenful that holds the character in use.
  FGridPage := 0;
  for I := 0 to High(FFound) do
    if SameText(FFound[I].Id, FCharacterId) then
      FGridPage := I div Length(FCells);
end;

procedure TWelcomeWindow.FillGrid;
var
  I, Index: Integer;
begin
  FGridPage := EnsureRange(FGridPage, 0, GridPages - 1);
  for I := 0 to High(FCells) do
  begin
    Index := FGridPage * Length(FCells) + I;
    FCells[I].Visible := Index <= High(FFound);
    if not FCells[I].Visible then
      Continue;
    FCells[I].Caption := FFound[Index].Name;
    FCells[I].Image := FFound[Index].Image;
    // An arrow marks the ones that are downloaded when chosen.
    if FFound[Index].Remote then
      FCells[I].Badge := #$2193
    else
      FCells[I].Badge := '';
    FCells[I].Selected := SameText(FFound[Index].Id, FCharacterId);
    FCells[I].Invalidate;
  end;
  FNoResult.Visible := Length(FFound) = 0;
  FPrevious.Enabled := FGridPage > 0;
  FFollowing.Enabled := FGridPage < GridPages - 1;
  FGridStep.Caption := Format('%d / %d', [FGridPage + 1, GridPages]);
end;

procedure TWelcomeWindow.LanguageChange(Sender: TObject);
begin
  FSettings.Language := LanguageCodes[TLanguage(FLanguage.ItemIndex)];
  if Assigned(FOnLanguage) then
    FOnLanguage(Self);
  // Names, categories and tags are in the other language now.
  ListLocal;
  FRemote := nil;
  if FLoadedFor <> '' then
  begin
    FLoadedFor := '';
    Inc(FLoadRun);
    FLoading := False;
  end;
  Search;
  ApplyTexts;
end;

procedure TWelcomeWindow.SearchChange(Sender: TObject);
begin
  Search;
  if FPage = 1 then
    FillGrid;
end;

procedure TWelcomeWindow.CellClick(Sender: TObject);
begin
  if FDownloading then
    Exit;
  FCharacterId := FFound[FGridPage * Length(FCells) + (Sender as TControl).Tag].Id;
  FillGrid;
end;

procedure TWelcomeWindow.GridTurn(Sender: TObject);
begin
  if Sender = FPrevious then
    Dec(FGridPage)
  else
    Inc(FGridPage);
  FillGrid;
end;

procedure TWelcomeWindow.BackClick(Sender: TObject);
begin
  if FDownloading then
    Exit;
  ShowPage(FPage - 1);
end;

procedure TWelcomeWindow.NextClick(Sender: TObject);
begin
  if FDownloading then
    Exit;
  // A character from the catalog is fetched before going on.
  if (FPage = 1) and Chosen.Remote then
    Download(Chosen)
  else if FPage < PageCount - 1 then
    ShowPage(FPage + 1)
  else
  begin
    FAccepted := True;
    Close;
  end;
end;

procedure TWelcomeWindow.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  case Key of
    VK_RETURN: NextClick(Self);
    VK_ESCAPE: Close;
  end;
end;

procedure TWelcomeWindow.DoClose(var Action: TCloseAction);
begin
  Action := caHide;
  inherited;
  if Assigned(FOnDone) then
    FOnDone(Self);
end;

function TWelcomeWindow.GetUserName: string;
begin
  Result := Trim(FUserName.Text);
end;

function TWelcomeWindow.GetPetName: string;
begin
  Result := Trim(FPetName.Text);
end;

end.
