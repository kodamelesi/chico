unit Chico.UI.WelcomeForm;

interface

uses
  Winapi.Windows, System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls,
  Chico.App.Settings, Chico.App.Strings, Chico.Characters.Pack, Chico.Characters.Thumbnails,
  Chico.UI.Theme, Chico.UI.Controls;

type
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
    FFound: TArray<TCharacterPack>;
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
    function Chosen: TCharacterPack;
    function GridPages: Integer;
    procedure ShowPage(APage: Integer);
    procedure ApplyTexts;
    procedure Search;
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
    constructor CreateWindow(ASettings: TSettings; ACatalog: TCharacterCatalog;
      AThumbnails: TCharacterThumbnails; const ACharacterId: string);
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
  System.SysUtils, System.Math, Vcl.Graphics;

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
  AThumbnails: TCharacterThumbnails; const ACharacterId: string);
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

  Search;
  ShowPage(0);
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

function TWelcomeWindow.Chosen: TCharacterPack;
begin
  Result := FCatalog.Find(FCharacterId);
  if Result = nil then
    Result := FCatalog[0];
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

  FPicture.Image := FThumbnails.Get(Chosen);
  FPicture.Invalidate;
  ApplyTexts;
  case FPage of
    1:
      begin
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

procedure TWelcomeWindow.Search;
var
  I: Integer;
  Pack: TCharacterPack;
begin
  FFound := nil;
  for I := 0 to FCatalog.Count - 1 do
  begin
    Pack := FCatalog[I];
    if MatchesSearch(SearchKey([Pack.Id, Pack.Name, Pack.Category, Pack.Tags]), FSearch.Text) then
      FFound := FFound + [Pack];
  end;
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
    FCells[I].Image := FThumbnails.Get(FFound[Index]);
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
  ShowPage(FPage - 1);
end;

procedure TWelcomeWindow.NextClick(Sender: TObject);
begin
  if FPage < PageCount - 1 then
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
