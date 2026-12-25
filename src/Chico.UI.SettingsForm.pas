unit Chico.UI.SettingsForm;

interface

uses
  Winapi.Windows, System.Classes, Vcl.Controls, Vcl.Forms, Vcl.StdCtrls, Vcl.ExtCtrls,
  Chico.App.Settings, Chico.Characters.Pack, Chico.Characters.Thumbnails,
  Chico.UI.Theme, Chico.UI.Controls, Chico.UI.QuickPanel, Chico.AI.Client;

type
  TPlaceEvent = procedure(ASlot: Integer; const AId: string) of object;

  /// The settings window. There is no OK or Cancel: every change is written
  /// to the TSettings object at once and announced through OnChanged, so the
  /// character on the taskbar reacts while the window is still open.
  TSettingsWindow = class(TForm)
  private
    FTheme: TTheme;
    FSettings: TSettings;
    FIds: TArray<string>;
    FDefaultNames: TArray<string>;
    FCategories: TArray<string>;
    FFilter: TChicoChips;
    FFilterItems: TArray<string>;
    FSearch: TChicoEdit;
    FSearchKeys: TArray<string>;
    FNoResult: TLabel;
    FPersonalities: TArray<string>;
    FMore: TChicoButton;
    FLanguage: TChicoSegmented;
    FSelected: Integer;
    FSlots: TChicoSegmented;   // the characters on screen; the grid fills the chosen one
    FRemove: TChicoButton;
    FSlot: Integer;
    FOnScreen: TArray<string>;
    FAvatars: TArray<TChicoAvatar>;
    FTabs: TChicoSegmented;
    FPages: array[0..3] of TWinControl;
    FScroll: TScrollBox;
    FUserName: TChicoEdit;
    FPetName: TChicoEdit;
    FActivity: TChicoSegmented;
    FOnWindows: TChicoToggle;
    FSize: TChicoSlider;
    FSizeValue: TLabel;
    FReminders: TChicoToggle;
    FInterval: TChicoSegmented;
    FQuiet: TChicoToggle;
    FQuietFrom: TChicoEdit;
    FQuietTo: TChicoEdit;
    FOwnTime: TChicoEdit;
    FOwnText: TChicoEdit;
    FOwnRepeat: TChicoSegmented;
    FOwnStatus: TLabel;
    FOwnScroll: TScrollBox;
    FOwnNone: TLabel;
    FOwnRows: TArray<TControl>;
    FOwnShown: string;
    FAutostart: TChicoToggle;
    FAutoUpdate: TChicoToggle;
    FUpdateStatus: TLabel;
    FUpdateButton: TChicoButton;
    FOnUpdateClick: TNotifyEvent;
    FAIEnabled: TChicoToggle;
    FAIKey: TChicoEdit;
    FAIStatus: TLabel;
    FAlive: IAliveFlag;
    FOnPlace: TPlaceEvent;
    FOnChanged: TNotifyEvent;
    FOnMoreCharacters: TNotifyEvent;
    procedure MoreClick(Sender: TObject);
    procedure LanguageChange(Sender: TObject);
    function GetActiveTab: Integer;
    procedure SetActiveTab(AValue: Integer);
    function AddHeading(AParent: TWinControl; const ACaption: string; ATop: Integer): TLabel;
    procedure ShowPage(AIndex: Integer);
    procedure TabChange(Sender: TObject);
    procedure ArrangeAvatars;
    procedure FilterChange(Sender: TObject);
    procedure SearchChange(Sender: TObject);
    procedure UpdateSearchKey(AIndex: Integer);
    procedure Changed;
    procedure AvatarClick(Sender: TObject);
    procedure SlotChange(Sender: TObject);
    procedure RemoveClick(Sender: TObject);
    procedure ShowSlot;
    procedure UserNameChange(Sender: TObject);
    procedure PetNameChange(Sender: TObject);
    procedure ActivityChange(Sender: TObject);
    procedure OnWindowsChange(Sender: TObject);
    procedure SizeChange(Sender: TObject);
    procedure RemindersChange(Sender: TObject);
    procedure IntervalChange(Sender: TObject);
    procedure QuietChange(Sender: TObject);
    function OwnKey: string;
    procedure FillReminders;
    procedure QueueFillReminders;
    procedure OwnAddClick(Sender: TObject);
    procedure OwnDeleteClick(Sender: TObject);
    procedure AutostartChange(Sender: TObject);
    procedure AutoUpdateChange(Sender: TObject);
    procedure UpdateClick(Sender: TObject);
    procedure AIEnabledChange(Sender: TObject);
    procedure AITestClick(Sender: TObject);
    procedure AITested(const AResult: TAIResult);
    procedure CloseClick(Sender: TObject);
  protected
    procedure CreateParams(var Params: TCreateParams); override;
    procedure CreateWnd; override;
    procedure KeyDown(var Key: Word; Shift: TShiftState); override;
    procedure KeyPress(var Key: Char); override;
  public
    constructor CreateWindow(ASettings: TSettings; ACatalog: TCharacterCatalog;
      AThumbnails: TCharacterThumbnails);
    destructor Destroy; override;
    /// Makes the controls show what the settings currently hold.
    /// ACharacters: the characters on screen, the first one first.
    procedure Sync(const ACharacters: TArray<string>);
    /// What the update row says and what its button offers.
    procedure SetUpdateState(const AText, AButton: string; AEnabled: Boolean);
    property OnUpdateClick: TNotifyEvent read FOnUpdateClick write FOnUpdateClick;
    property ActiveTab: Integer read GetActiveTab write SetActiveTab;
    /// A character was picked for a place on screen (0 is the first), or,
    /// with an empty id, the friend in that place was sent away.
    property OnPlace: TPlaceEvent read FOnPlace write FOnPlace;
    property OnChanged: TNotifyEvent read FOnChanged write FOnChanged;
    /// The user asked for the characters that can be downloaded.
    property OnMoreCharacters: TNotifyEvent read FOnMoreCharacters write FOnMoreCharacters;
  end;

implementation

uses
  System.SysUtils, System.Math, System.Threading, Winapi.UxTheme, Vcl.Graphics,
  Chico.App.Strings, Chico.Shell.Autostart, Chico.AI.KeyStore;

const
  Intervals: array[0..3] of Integer = (30, 60, 90, 120);
  Pad = 20;
  Gap = 10;
  AvatarWidth = 92;
  AvatarHeight = 112;
  AvatarsPerRow = 4;
  InnerWidth = AvatarsPerRow * AvatarWidth + (AvatarsPerRow - 1) * Gap;
  ControlHeight = 36;
  HeadingHeight = 26;
  SectionGap = 18;
  MaxNameLength = 24;
  TestButtonWidth = 132;
  MoreButtonWidth = 168;
  StatusHeight = 34;
  OwnTimeWidth = 84;
  QuietTimeWidth = 72;
  OwnRowHeight = 32;
  MaxOwnLength = 80;
  RemindersPage = 2;
  AvatarRows = 2; // rows of characters seen at once; more are scrolled to
  FilterSpace = ControlHeight + Gap; // the category selector above the characters
  SearchSpace = ControlHeight + Gap;
  FriendsSpace = HeadingHeight + ControlHeight + SectionGap; // who is on screen, above the list
  RemoveWidth = 92;
  PageHeight = FriendsSpace + SearchSpace + FilterSpace + AvatarRows * (AvatarHeight + Gap) - Gap + SectionGap + HeadingHeight + ControlHeight;

/// Index of the entry closest to AValue, so a hand-edited setting still
/// selects something sensible.
function Nearest(const AValues: array of Integer; AValue: Integer): Integer;
var
  I: Integer;
begin
  Result := 0;
  for I := 1 to High(AValues) do
    if Abs(AValues[I] - AValue) < Abs(AValues[Result] - AValue) then
      Result := I;
end;

constructor TSettingsWindow.CreateWindow(ASettings: TSettings; ACatalog: TCharacterCatalog;
  AThumbnails: TCharacterThumbnails);
var
  I, Y, Half, PageTop, ListHeight, FilterPx: Integer;
  Labels: TArray<string>;
  CloseButton, TestButton, AddButton: TChicoButton;
  Page: TWinControl;

  procedure Place(AControl: TControl; AParent: TWinControl; ALeft, ATop, AWidth, AHeight: Integer);
  begin
    AControl.Parent := AParent;
    AControl.SetBounds(UiPx(ALeft), UiPx(ATop), UiPx(AWidth), UiPx(AHeight));
  end;

  function AddPage: TWinControl;
  var
    Panel: TPanel;
  begin
    Panel := TPanel.Create(Self);
    Panel.BevelOuter := bvNone;
    Panel.ParentBackground := False;
    Panel.Color := Color;
    Panel.Caption := '';
    // Wide enough for the scroll bar of the character list to sit in the
    // window's right margin.
    Place(Panel, Self, Pad, PageTop, InnerWidth + Pad, PageHeight);
    Panel.Visible := False;
    Result := Panel;
  end;

begin
  CreateNew(nil);
  FAlive := NewAliveFlag;
  FSettings := ASettings;
  FTheme := CurrentTheme;
  Scaled := False;
  BorderStyle := bsSingle;
  BorderIcons := [biSystemMenu, biMinimize];
  Position := poScreenCenter;
  KeyPreview := True;
  Caption := SSettingsTitle;
  Color := ToVclColor(FTheme.Window);
  Font.Name := 'Segoe UI';
  Font.Size := 9;

  // The window keeps one size however many characters there are: three
  // pages behind a row of tabs, and a character list that scrolls.
  FTabs := TChicoSegmented.Create(Self);
  FTabs.Items := [SMenuCharacter, SSettingsBehavior, SMenuReminders, SSettingsAI];
  FTabs.Underlined := True;
  FTabs.OnChange := TabChange;
  Place(FTabs, Self, Pad, Pad - 4, InnerWidth, ControlHeight);
  PageTop := Pad - 4 + ControlHeight + SectionGap;

  // Page 1: who is on screen, the characters to choose from and the two names.
  Page := AddPage;
  FPages[0] := Page;
  AddHeading(Page, SFriends, 0);
  FSlots := TChicoSegmented.Create(Self);
  FSlots.Items := [SFriendAdd, SFriendAdd, SFriendAdd];
  FSlots.OnChange := SlotChange;
  Place(FSlots, Page, 0, HeadingHeight, InnerWidth - RemoveWidth - Gap, ControlHeight);
  FRemove := TChicoButton.Create(Self);
  FRemove.Caption := SFriendRemove;
  FRemove.OnClick := RemoveClick;
  Place(FRemove, Page, InnerWidth - RemoveWidth, HeadingHeight, RemoveWidth, ControlHeight);
  FScroll := TScrollBox.Create(Self);
  FScroll.BorderStyle := bsNone;
  FScroll.ParentBackground := False;
  FScroll.Color := Color;
  FScroll.HorzScrollBar.Visible := False;
  FScroll.VertScrollBar.Tracking := True;
  FScroll.VertScrollBar.Increment := UiPx(AvatarHeight + Gap) div 2;
  FScroll.UseWheelForScrolling := True;
  FSelected := -1;
  SetLength(FIds, ACatalog.Count);
  SetLength(FDefaultNames, ACatalog.Count);
  SetLength(FAvatars, ACatalog.Count);
  SetLength(FCategories, ACatalog.Count);
  SetLength(FSearchKeys, ACatalog.Count);
  SetLength(FPersonalities, ACatalog.Count);
  for I := 0 to ACatalog.Count - 1 do
  begin
    FIds[I] := ACatalog[I].Id;
    FDefaultNames[I] := ACatalog[I].Name;
    FCategories[I] := ACatalog[I].Category;
    // What a search looks through besides the names.
    FPersonalities[I] := ACatalog[I].Tags + ' ' + ACatalog[I].Personality;
    UpdateSearchKey(I);
    FAvatars[I] := TChicoAvatar.Create(Self);
    FAvatars[I].Caption := FSettings.PetName(FIds[I], FDefaultNames[I]);
    FAvatars[I].Image := AThumbnails.Get(ACatalog[I]);
    FAvatars[I].Tag := I;
    FAvatars[I].OnClick := AvatarClick;
    FAvatars[I].Parent := FScroll;
  end;

  // Above the list, labels that narrow it to one category.
  ListHeight := AvatarRows * (AvatarHeight + Gap) - Gap;
  FFilterItems := CategoryTabs(FCategories, SCategoryAll, SCategoryOther);
  FFilter := TChicoChips.Create(Self);
  FFilter.Items := FFilterItems;
  FFilter.OnChange := FilterChange;
  FFilter.Parent := Page;
  FScroll.Parent := Page;
  // The labels take the rows they need; the list has what is left.
  FSearch := TChicoEdit.Create(Self);
  FSearch.SetPlaceholder(SSearchHint);
  FSearch.OnChange := SearchChange;
  Place(FSearch, Page, 0, FriendsSpace, InnerWidth, ControlHeight);
  FilterPx := UiPx(FriendsSpace + SearchSpace);
  FFilter.Visible := Length(FFilterItems) > 1;
  if FFilter.Visible then
  begin
    FFilter.SetBounds(0, FilterPx, UiPx(InnerWidth), FFilter.HeightFor(UiPx(InnerWidth)));
    Inc(FilterPx, FFilter.Height + UiPx(Gap));
  end;
  FScroll.SetBounds(0, FilterPx, UiPx(InnerWidth + Pad), UiPx(FriendsSpace + SearchSpace + FilterSpace + ListHeight) - FilterPx);
  FNoResult := TLabel.Create(Self);
  FNoResult.Parent := FScroll;
  FNoResult.Caption := SSearchNone;
  FNoResult.Font.Color := ToVclColor(FTheme.TextDim);
  FNoResult.Transparent := True;
  FNoResult.SetBounds(0, UiPx(8), UiPx(InnerWidth), UiPx(20));
  FNoResult.Visible := False;
  FFilter.ItemIndex := 0;
  ArrangeAvatars;
  Y := FriendsSpace + SearchSpace + FilterSpace + ListHeight + SectionGap;

  Half := (InnerWidth - Gap) div 2;
  AddHeading(Page, SSettingsPetName, Y);
  AddHeading(Page, SSettingsUserName, Y).Left := UiPx(Half + Gap);
  Inc(Y, HeadingHeight);
  FPetName := TChicoEdit.Create(Self);
  FPetName.MaxLength := MaxNameLength;
  FPetName.OnChange := PetNameChange;
  Place(FPetName, Page, 0, Y, Half, ControlHeight);
  FUserName := TChicoEdit.Create(Self);
  FUserName.MaxLength := MaxNameLength;
  FUserName.OnChange := UserNameChange;
  Place(FUserName, Page, Half + Gap, Y, InnerWidth - Half - Gap, ControlHeight);

  // Page 2: how the character behaves.
  Page := AddPage;
  FPages[1] := Page;
  Y := 0;
  AddHeading(Page, SSettingsActivity, Y);
  Inc(Y, HeadingHeight);
  FActivity := TChicoSegmented.Create(Self);
  FActivity.Items := [SActivityRare, SActivityNormal, SActivityOften];
  FActivity.OnChange := ActivityChange;
  Place(FActivity, Page, 0, Y, InnerWidth, ControlHeight);
  Inc(Y, ControlHeight + 4);
  FOnWindows := TChicoToggle.Create(Self);
  FOnWindows.Caption := SSettingsOnWindows;
  FOnWindows.OnChange := OnWindowsChange;
  Place(FOnWindows, Page, 0, Y, InnerWidth, ControlHeight);
  Inc(Y, ControlHeight + SectionGap);

  AddHeading(Page, SSettingsSize, Y);
  FSizeValue := AddHeading(Page, '', Y);
  FSizeValue.Alignment := taRightJustify;
  FSizeValue.Font.Color := ToVclColor(FTheme.Text);
  Inc(Y, HeadingHeight);
  FSize := TChicoSlider.Create(Self);
  FSize.SetRange(50, 200, 25);
  FSize.OnChange := SizeChange;
  Place(FSize, Page, 0, Y, InnerWidth, 28);
  Inc(Y, 28 + SectionGap);

  FAutostart := TChicoToggle.Create(Self);
  FAutostart.Caption := SSettingsAutostart;
  FAutostart.OnChange := AutostartChange;
  Place(FAutostart, Page, 0, Y, InnerWidth, ControlHeight);
  Inc(Y, ControlHeight + 4);

  FAutoUpdate := TChicoToggle.Create(Self);
  FAutoUpdate.Caption := SSettingsUpdateAuto;
  FAutoUpdate.OnChange := AutoUpdateChange;
  Place(FAutoUpdate, Page, 0, Y, InnerWidth, ControlHeight);
  Inc(Y, ControlHeight + 6);
  FUpdateStatus := AddHeading(Page, '', Y + 9);
  FUpdateStatus.Font.Name := 'Segoe UI';
  FUpdateStatus.Width := UiPx(InnerWidth - TestButtonWidth - Gap);
  FUpdateButton := TChicoButton.Create(Self);
  FUpdateButton.Caption := SUpdateCheck;
  FUpdateButton.OnClick := UpdateClick;
  Place(FUpdateButton, Page, InnerWidth - TestButtonWidth, Y, TestButtonWidth, ControlHeight);

  // Page 3: the reminders, the usual ones and the user's own.
  Page := AddPage;
  FPages[RemindersPage] := Page;
  Y := 0;
  FReminders := TChicoToggle.Create(Self);
  FReminders.Caption := SSettingsReminders;
  FReminders.OnChange := RemindersChange;
  Place(FReminders, Page, 0, Y, InnerWidth, ControlHeight);
  Inc(Y, ControlHeight + 4);
  FInterval := TChicoSegmented.Create(Self);
  SetLength(Labels, Length(Intervals));
  for I := 0 to High(Intervals) do
    Labels[I] := Format(SMinutesFmt, [Intervals[I]]);
  FInterval.Items := Labels;
  FInterval.OnChange := IntervalChange;
  Place(FInterval, Page, 0, Y, InnerWidth, ControlHeight);
  Inc(Y, ControlHeight + 4);
  // Hours in which it says nothing by itself: from, to.
  FQuiet := TChicoToggle.Create(Self);
  FQuiet.Caption := SQuietHours;
  FQuiet.OnChange := QuietChange;
  Place(FQuiet, Page, 0, Y, InnerWidth - 2 * (QuietTimeWidth + Gap), ControlHeight);
  FQuietFrom := TChicoEdit.Create(Self);
  FQuietFrom.MaxLength := 5;
  FQuietFrom.Text := ClockText(FSettings.QuietFrom);
  FQuietFrom.OnChange := QuietChange;
  Place(FQuietFrom, Page, InnerWidth - 2 * QuietTimeWidth - Gap, Y, QuietTimeWidth, ControlHeight);
  FQuietTo := TChicoEdit.Create(Self);
  FQuietTo.MaxLength := 5;
  FQuietTo.Text := ClockText(FSettings.QuietTo);
  FQuietTo.OnChange := QuietChange;
  Place(FQuietTo, Page, InnerWidth - QuietTimeWidth, Y, QuietTimeWidth, ControlHeight);
  Inc(Y, ControlHeight + SectionGap);

  AddHeading(Page, SOwnHeading, Y);
  FOwnStatus := AddHeading(Page, '', Y);
  FOwnStatus.Alignment := taRightJustify;
  FOwnStatus.Font.Name := 'Segoe UI';
  Inc(Y, HeadingHeight);
  FOwnTime := TChicoEdit.Create(Self);
  FOwnTime.MaxLength := 5;
  FOwnTime.SetPlaceholder('15:00');
  Place(FOwnTime, Page, 0, Y, OwnTimeWidth, ControlHeight);
  FOwnText := TChicoEdit.Create(Self);
  FOwnText.MaxLength := MaxOwnLength;
  FOwnText.SetPlaceholder(SOwnTextHint);
  Place(FOwnText, Page, OwnTimeWidth + Gap, Y, InnerWidth - OwnTimeWidth - Gap, ControlHeight);
  Inc(Y, ControlHeight + Gap);
  FOwnRepeat := TChicoSegmented.Create(Self);
  FOwnRepeat.Items := [SOwnOnce, SOwnDaily];
  FOwnRepeat.ItemIndex := 0;
  Place(FOwnRepeat, Page, 0, Y, Half, ControlHeight);
  AddButton := TChicoButton.Create(Self);
  AddButton.Caption := SOwnAdd;
  AddButton.OnClick := OwnAddClick;
  Place(AddButton, Page, InnerWidth - TestButtonWidth, Y, TestButtonWidth, ControlHeight);
  Inc(Y, ControlHeight + Gap);
  FOwnScroll := TScrollBox.Create(Self);
  FOwnScroll.BorderStyle := bsNone;
  FOwnScroll.ParentBackground := False;
  FOwnScroll.Color := Color;
  FOwnScroll.HorzScrollBar.Visible := False;
  FOwnScroll.VertScrollBar.Tracking := True;
  FOwnScroll.VertScrollBar.Increment := UiPx(OwnRowHeight);
  FOwnScroll.UseWheelForScrolling := True;
  Place(FOwnScroll, Page, 0, Y, InnerWidth + Pad, PageHeight - Y);
  FOwnNone := TLabel.Create(Self);
  FOwnNone.Parent := FOwnScroll;
  FOwnNone.Caption := SOwnNone;
  FOwnNone.Font.Color := ToVclColor(FTheme.TextDim);
  FOwnNone.Transparent := True;
  FOwnNone.SetBounds(0, UiPx(8), UiPx(InnerWidth), UiPx(20));
  FillReminders;

  // Page 4: lines written by Claude.
  Page := AddPage;
  FPages[3] := Page;
  Y := 0;
  FAIEnabled := TChicoToggle.Create(Self);
  FAIEnabled.Caption := SSettingsAIEnabled;
  FAIEnabled.OnChange := AIEnabledChange;
  Place(FAIEnabled, Page, 0, Y, InnerWidth, ControlHeight);
  Inc(Y, ControlHeight + SectionGap);
  AddHeading(Page, SAIKeyHint, Y);
  Inc(Y, HeadingHeight);
  FAIKey := TChicoEdit.Create(Self);
  FAIKey.HideTyping;
  Place(FAIKey, Page, 0, Y, InnerWidth - TestButtonWidth - Gap, ControlHeight);
  TestButton := TChicoButton.Create(Self);
  TestButton.Caption := SSettingsAITest;
  TestButton.OnClick := AITestClick;
  Place(TestButton, Page, InnerWidth - TestButtonWidth, Y, TestButtonWidth, ControlHeight);
  Inc(Y, ControlHeight + 6);
  FAIStatus := AddHeading(Page, '', Y);
  FAIStatus.Font.Name := 'Segoe UI';
  FAIStatus.WordWrap := True;
  FAIStatus.Height := UiPx(StatusHeight);

  Y := PageTop + PageHeight + SectionGap;
  FMore := TChicoButton.Create(Self);
  FMore.Caption := SStoreTitle;
  FMore.OnClick := MoreClick;
  Place(FMore, Self, Pad, Y, MoreButtonWidth, ControlHeight);
  // In the same corner on the behavior page: the language.
  FLanguage := TChicoSegmented.Create(Self);
  FLanguage.Items := [LanguageNames[lgTurkish], LanguageNames[lgEnglish]];
  FLanguage.ItemIndex := Ord(CurrentLanguage);
  FLanguage.OnChange := LanguageChange;
  Place(FLanguage, Self, Pad, Y, MoreButtonWidth, ControlHeight);
  CloseButton := TChicoButton.Create(Self);
  CloseButton.Caption := SClose;
  CloseButton.Accent := True;
  CloseButton.OnClick := CloseClick;
  Place(CloseButton, Self, Pad + InnerWidth - 104, Y, 104, ControlHeight);
  Inc(Y, ControlHeight);

  ClientWidth := UiPx(InnerWidth + 2 * Pad);
  ClientHeight := UiPx(Y + Pad);
  FTabs.ItemIndex := 0;
  ShowPage(0);
end;

procedure TSettingsWindow.ShowPage(AIndex: Integer);
var
  I: Integer;
begin
  for I := 0 to High(FPages) do
    FPages[I].Visible := I = AIndex;
  // Belongs to the characters page.
  FMore.Visible := AIndex = 0;
  FLanguage.Visible := AIndex = 1;
end;

procedure TSettingsWindow.ArrangeAvatars;
var
  I, Shown: Integer;
begin
  FScroll.VertScrollBar.Position := 0;
  Shown := 0;
  for I := 0 to High(FAvatars) do
  begin
    // A search looks through every category; the labels narrow the list
    // only while nothing is being searched for.
    if Trim(FSearch.Text) <> '' then
      FAvatars[I].Visible := MatchesSearch(FSearchKeys[I], FSearch.Text)
    else
      FAvatars[I].Visible := InCategoryTab(FCategories[I], FFilterItems, FFilter.ItemIndex, SCategoryOther);
    if FAvatars[I].Visible then
    begin
      FAvatars[I].SetBounds(UiPx((Shown mod AvatarsPerRow) * (AvatarWidth + Gap)),
        UiPx((Shown div AvatarsPerRow) * (AvatarHeight + Gap)), UiPx(AvatarWidth), UiPx(AvatarHeight));
      Inc(Shown);
    end;
  end;
  FNoResult.Visible := Shown = 0;
end;

procedure TSettingsWindow.UpdateSearchKey(AIndex: Integer);
begin
  FSearchKeys[AIndex] := SearchKey([FIds[AIndex], FDefaultNames[AIndex],
    FSettings.PetName(FIds[AIndex], FDefaultNames[AIndex]), FCategories[AIndex], FPersonalities[AIndex]]);
end;

procedure TSettingsWindow.SearchChange(Sender: TObject);
begin
  if Trim(FSearch.Text) <> '' then
    FFilter.ItemIndex := 0;
  ArrangeAvatars;
end;

procedure TSettingsWindow.FilterChange(Sender: TObject);
begin
  // Picking a category ends a search.
  if Trim(FSearch.Text) <> '' then
    FSearch.Text := '';
  ArrangeAvatars;
  if (FSelected >= 0) and FAvatars[FSelected].Visible then
    FScroll.ScrollInView(FAvatars[FSelected]);
end;

procedure TSettingsWindow.TabChange(Sender: TObject);
begin
  ShowPage(FTabs.ItemIndex);
end;

destructor TSettingsWindow.Destroy;
begin
  FAlive.Die; // a connection test still running reports to nobody
  inherited;
end;

procedure TSettingsWindow.AIEnabledChange(Sender: TObject);
begin
  FSettings.AIEnabled := FAIEnabled.Checked;
  Changed;
end;

procedure TSettingsWindow.AITestClick(Sender: TObject);
var
  Key, Model: string;
  Alive: IAliveFlag;
begin
  // A key typed in replaces the stored one; an empty box tests the stored one.
  if Trim(FAIKey.Text) <> '' then
  begin
    SaveApiKey(FAIKey.Text);
    FAIKey.Text := '';
  end;
  Key := LoadApiKey;
  if Key = '' then
  begin
    FAIStatus.Caption := SAINoKey;
    Exit;
  end;

  FAIStatus.Caption := SAITesting;
  Model := FSettings.AIModel;
  if Model = '' then
    Model := DefaultModel;
  Alive := FAlive;
  TTask.Run(
    procedure
    var
      Answer: TAIResult;
    begin
      try
        Answer := AskClaude(Key, Model, '', 'Reply with the single word: ok', '', 2000);
      except
        Answer := Default(TAIResult);
        Answer.Status := asBadResponse;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            AITested(Answer);
        end);
    end);
end;

procedure TSettingsWindow.AITested(const AResult: TAIResult);
begin
  case AResult.Status of
    asOk: FAIStatus.Caption := SAIOk;
    asNoKey: FAIStatus.Caption := SAINoKey;
    asUnauthorized: FAIStatus.Caption := SAIUnauthorized;
    asNoCredit: FAIStatus.Caption := SAINoCredit;
    asRateLimited: FAIStatus.Caption := SAIRateLimited;
    asNetwork: FAIStatus.Caption := SAINetwork;
  else
    FAIStatus.Caption := SAIFailed;
  end;
  // A key that works is what the user came here to set up.
  if (AResult.Status = asOk) and not FSettings.AIEnabled then
  begin
    FSettings.AIEnabled := True;
    FAIEnabled.Checked := True;
    Changed;
  end;
end;

procedure TSettingsWindow.CreateParams(var Params: TCreateParams);
begin
  inherited;
  // Its own taskbar button, and not owned by the always-on-top pet window,
  // so it behaves like an ordinary window.
  Params.WndParent := 0;
  Params.ExStyle := Params.ExStyle or WS_EX_APPWINDOW;
end;

procedure TSettingsWindow.CreateWnd;
begin
  inherited;
  ApplyWindowChrome(Handle, FTheme);
  if FTheme.Dark then
    SetWindowTheme(FScroll.Handle, 'DarkMode_Explorer', nil);
end;

function TSettingsWindow.AddHeading(AParent: TWinControl; const ACaption: string; ATop: Integer): TLabel;
begin
  Result := TLabel.Create(Self);
  Result.Parent := AParent;
  Result.AutoSize := False;
  Result.SetBounds(0, UiPx(ATop), UiPx(InnerWidth), UiPx(HeadingHeight - 6));
  Result.Caption := ACaption;
  Result.Font.Name := 'Segoe UI Semibold';
  Result.Font.Color := ToVclColor(FTheme.TextDim);
  Result.Transparent := True;
end;

procedure TSettingsWindow.ShowSlot;
var
  I, J, Place: Integer;
  Names: TArray<string>;
  Wanted: string;
begin
  // A place past the first free one is the first free one.
  FSlot := EnsureRange(FSlot, 0, Min(Length(FOnScreen), MaxCompanions));
  SetLength(Names, MaxCompanions + 1);
  for I := 0 to High(Names) do
    Names[I] := SFriendAdd;
  FSelected := -1;
  for I := 0 to High(FAvatars) do
  begin
    Place := -1;
    for J := 0 to High(FOnScreen) do
      if SameText(FIds[I], FOnScreen[J]) then
        Place := J;
    if (Place >= 0) and (Place <= High(Names)) then
      Names[Place] := FSettings.PetName(FIds[I], FDefaultNames[I]);
    // The grid marks the one in the chosen place, and numbers them all
    // once there is more than one.
    FAvatars[I].Selected := Place = FSlot;
    if (Place >= 0) and (Length(FOnScreen) > 1) then
      FAvatars[I].Badge := IntToStr(Place + 1)
    else
      FAvatars[I].Badge := '';
    if FAvatars[I].Selected then
      FSelected := I;
  end;
  FSlots.Items := Names;
  FSlots.ItemIndex := FSlot;
  FRemove.Enabled := (FSlot > 0) and (FSlot < Length(FOnScreen));
  if (FSelected >= 0) and FAvatars[FSelected].Visible then
    FScroll.ScrollInView(FAvatars[FSelected]);
  // Left alone while being typed in, or the caret would jump.
  Wanted := '';
  if FSelected >= 0 then
    Wanted := FSettings.PetName(FIds[FSelected], FDefaultNames[FSelected]);
  if Trim(FPetName.Text) <> Wanted then
    FPetName.Text := Wanted;
end;

procedure TSettingsWindow.SlotChange(Sender: TObject);
begin
  FSlot := FSlots.ItemIndex;
  ShowSlot;
end;

procedure TSettingsWindow.RemoveClick(Sender: TObject);
var
  Slot: Integer;
begin
  if (FSlot < 1) or (FSlot >= Length(FOnScreen)) then
    Exit;
  Slot := FSlot;
  FSlot := 0;
  if Assigned(FOnPlace) then
    FOnPlace(Slot, '');
end;

procedure TSettingsWindow.Sync(const ACharacters: TArray<string>);
begin
  FOnScreen := ACharacters;
  ShowSlot;
  if Trim(FUserName.Text) <> FSettings.UserName then
    FUserName.Text := FSettings.UserName;
  FActivity.ItemIndex := EnsureRange(FSettings.Activity, 0, 2);
  FOnWindows.Checked := FSettings.OnWindows;
  FSize.Value := FSettings.SizePercent;
  FSizeValue.Caption := Format('%%%d', [FSettings.SizePercent]);
  FReminders.Checked := FSettings.RemindersEnabled;
  FInterval.ItemIndex := Nearest(Intervals, FSettings.ReminderMinutes);
  FInterval.Enabled := FSettings.RemindersEnabled;
  FQuiet.Checked := FSettings.QuietEnabled;
  // One may have gone off, or the day may have turned.
  if OwnKey <> FOwnShown then
    QueueFillReminders;
  FAutostart.Checked := IsAutostartEnabled;
  FAutoUpdate.Checked := FSettings.UpdateAuto;
  FAIEnabled.Checked := FSettings.AIEnabled;
  // Only until a test has put its own outcome there.
  if (FAIStatus.Caption = '') or (FAIStatus.Caption = SAINoKey) or (FAIStatus.Caption = SAIKeyStored) then
    if HasApiKey then
      FAIStatus.Caption := SAIKeyStored
    else
      FAIStatus.Caption := SAINoKey;
end;

procedure TSettingsWindow.Changed;
begin
  if Assigned(FOnChanged) then
    FOnChanged(Self);
end;

procedure TSettingsWindow.AvatarClick(Sender: TObject);
begin
  if Assigned(FOnPlace) then
    FOnPlace(FSlot, FIds[(Sender as TControl).Tag]);
end;

procedure TSettingsWindow.UserNameChange(Sender: TObject);
begin
  FSettings.UserName := Trim(FUserName.Text);
  Changed;
end;

procedure TSettingsWindow.PetNameChange(Sender: TObject);
begin
  if FSelected < 0 then
    Exit;
  FSettings.SetPetName(FIds[FSelected], FPetName.Text, FDefaultNames[FSelected]);
  FAvatars[FSelected].Caption := FSettings.PetName(FIds[FSelected], FDefaultNames[FSelected]);
  UpdateSearchKey(FSelected);
  ShowSlot;
  Changed;
end;

procedure TSettingsWindow.ActivityChange(Sender: TObject);
begin
  FSettings.Activity := FActivity.ItemIndex;
  Changed;
end;

procedure TSettingsWindow.OnWindowsChange(Sender: TObject);
begin
  FSettings.OnWindows := FOnWindows.Checked;
  Changed;
end;

procedure TSettingsWindow.SizeChange(Sender: TObject);
begin
  FSettings.SizePercent := FSize.Value;
  FSizeValue.Caption := Format('%%%d', [FSize.Value]);
  Changed;
end;

procedure TSettingsWindow.RemindersChange(Sender: TObject);
begin
  FSettings.RemindersEnabled := FReminders.Checked;
  FInterval.Enabled := FReminders.Checked;
  Changed;
end;

procedure TSettingsWindow.IntervalChange(Sender: TObject);
begin
  FSettings.ReminderMinutes := Intervals[FInterval.ItemIndex];
  Changed;
end;

procedure TSettingsWindow.QuietChange(Sender: TObject);
var
  From, Till: Integer;
begin
  FSettings.QuietEnabled := FQuiet.Checked;
  // A time half typed is left alone until it reads as one.
  if TryParseClock(FQuietFrom.Text, From) then
    FSettings.QuietFrom := From;
  if TryParseClock(FQuietTo.Text, Till) then
    FSettings.QuietTo := Till;
  Changed;
end;

function TSettingsWindow.OwnKey: string;
var
  Item: TOwnReminder;
begin
  Result := FormatDateTime('yyyy-mm-dd', Date);
  for Item in FSettings.OwnReminders do
    Result := Result + Format(#10'%d|%d|%s|%s', [Item.Minute, Ord(Item.Daily), Item.Day, Item.Text]);
end;

procedure TSettingsWindow.FillReminders;
var
  I, Top: Integer;
  Item: TOwnReminder;
  Control: TControl;
  Row: TLabel;
  Remove: TChicoButton;
  When, Today, Tomorrow: string;
begin
  for Control in FOwnRows do
    Control.Free;
  FOwnRows := nil;
  FOwnShown := OwnKey;
  FOwnScroll.VertScrollBar.Position := 0;
  Today := FormatDateTime('yyyy-mm-dd', Date);
  Tomorrow := FormatDateTime('yyyy-mm-dd', Date + 1);
  for I := 0 to High(FSettings.OwnReminders) do
  begin
    Item := FSettings.OwnReminders[I];
    if Item.Daily then
      When := SOwnDaily
    else if Item.Day <= Today then
      When := SOwnToday
    else if Item.Day = Tomorrow then
      When := SOwnTomorrow
    else
      When := Item.Day;
    Top := I * UiPx(OwnRowHeight + 4);
    Row := TLabel.Create(Self);
    Row.Parent := FOwnScroll;
    Row.AutoSize := False;
    Row.ShowAccelChar := False;
    Row.Transparent := True;
    Row.Layout := tlCenter;
    Row.EllipsisPosition := epEndEllipsis;
    Row.Font.Color := ToVclColor(FTheme.Text);
    Row.Caption := Item.TimeText + '  '#$00B7'  ' + When + '  '#$00B7'  ' + Item.Text;
    Row.SetBounds(0, Top, UiPx(InnerWidth - OwnRowHeight - Gap), UiPx(OwnRowHeight));
    Remove := TChicoButton.Create(Self);
    Remove.Parent := FOwnScroll;
    Remove.Caption := #$00D7;
    Remove.Tag := I;
    Remove.OnClick := OwnDeleteClick;
    Remove.SetBounds(UiPx(InnerWidth - OwnRowHeight), Top, UiPx(OwnRowHeight), UiPx(OwnRowHeight));
    FOwnRows := FOwnRows + [Row, Remove];
  end;
  FOwnNone.Visible := Length(FOwnRows) = 0;
end;

procedure TSettingsWindow.QueueFillReminders;
var
  Alive: IAliveFlag;
begin
  // Not at once: this may be running inside a click on one of the rows.
  FOwnShown := OwnKey;
  Alive := FAlive;
  TThread.ForceQueue(nil,
    procedure
    begin
      if Alive.Alive then
        FillReminders;
    end);
end;

procedure TSettingsWindow.OwnAddClick(Sender: TObject);
var
  Minute: Integer;
begin
  FOwnStatus.Caption := '';
  if not TryParseClock(FOwnTime.Text, Minute) then
  begin
    FOwnStatus.Caption := SOwnBadTime;
    FOwnTime.FocusText;
    Exit;
  end;
  if Trim(FOwnText.Text) = '' then
  begin
    FOwnText.FocusText;
    Exit;
  end;
  if not FSettings.AddOwnReminder(Minute, FOwnRepeat.ItemIndex = 1, FOwnText.Text, Now) then
  begin
    FOwnStatus.Caption := SOwnFull;
    Exit;
  end;
  FOwnTime.Text := '';
  FOwnText.Text := '';
  QueueFillReminders;
  Changed;
  FOwnTime.FocusText;
end;

procedure TSettingsWindow.OwnDeleteClick(Sender: TObject);
begin
  FSettings.DeleteOwnReminder((Sender as TControl).Tag);
  QueueFillReminders;
  Changed;
end;

procedure TSettingsWindow.AutostartChange(Sender: TObject);
begin
  SetAutostart(FAutostart.Checked);
end;

procedure TSettingsWindow.AutoUpdateChange(Sender: TObject);
begin
  FSettings.UpdateAuto := FAutoUpdate.Checked;
  Changed;
end;

procedure TSettingsWindow.UpdateClick(Sender: TObject);
begin
  if Assigned(FOnUpdateClick) then
    FOnUpdateClick(Self);
end;

procedure TSettingsWindow.SetUpdateState(const AText, AButton: string; AEnabled: Boolean);
begin
  FUpdateStatus.Caption := AText;
  FUpdateButton.Caption := AButton;
  FUpdateButton.Enabled := AEnabled;
end;

procedure TSettingsWindow.LanguageChange(Sender: TObject);
begin
  FSettings.Language := LanguageCodes[TLanguage(FLanguage.ItemIndex)];
  Changed;
end;

function TSettingsWindow.GetActiveTab: Integer;
begin
  Result := FTabs.ItemIndex;
end;

procedure TSettingsWindow.SetActiveTab(AValue: Integer);
begin
  FTabs.ItemIndex := EnsureRange(AValue, 0, High(FPages));
  ShowPage(FTabs.ItemIndex);
end;

procedure TSettingsWindow.MoreClick(Sender: TObject);
begin
  if Assigned(FOnMoreCharacters) then
    FOnMoreCharacters(Self);
end;

procedure TSettingsWindow.CloseClick(Sender: TObject);
begin
  Close;
end;

procedure TSettingsWindow.KeyPress(var Key: Char);
begin
  inherited;
  // Enter adds the reminder being typed; without this the box would beep.
  if (Key = #13) and (FTabs.ItemIndex = RemindersPage) and
    not (FQuietFrom.ContainsControl(ActiveControl) or FQuietTo.ContainsControl(ActiveControl)) then
  begin
    Key := #0;
    OwnAddClick(Self);
  end;
end;

procedure TSettingsWindow.KeyDown(var Key: Word; Shift: TShiftState);
begin
  inherited;
  if Key <> VK_ESCAPE then
    Exit;
  // The first Esc clears a search, the next one closes the window.
  if Trim(FSearch.Text) <> '' then
  begin
    FSearch.Text := '';
    ArrangeAvatars;
  end
  else
    Close;
end;

end.
