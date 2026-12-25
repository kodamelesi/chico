unit Chico.App.Controller;

interface

uses
  Winapi.Windows, System.Classes, System.SysUtils, System.Types, System.Diagnostics,
  System.Generics.Collections,
  Vcl.ExtCtrls,
  Chico.App.Settings, Chico.App.Pet, Chico.Characters.Pack,
  Chico.Characters.Thumbnails, Chico.Characters.Importer, Chico.Shell.Taskbar, Chico.Shell.Tray,
  Chico.UI.PetWindow, Chico.UI.HintBubble, Chico.UI.QuickPanel, Chico.UI.SettingsForm,
  Chico.UI.WelcomeForm, Chico.UI.StoreForm, Chico.UI.ChatForm, Chico.AI.LineGenerator, Chico.AI.Client, Chico.App.Updater;

type
  /// Ties everything together: owns the character and the windows around
  /// it, keeps the clocks (reminders, pomodoro, updates) and, on a timer,
  /// gives the character its next step.
  TAppController = class
  private
    FWindow: TPetWindow;
    FPets: TObjectList<TPet>; // the characters on screen
    FPet: TPet;               // the first of them, which does the announcing
    FPanelPet: TPet;          // the one the panel was opened on
    FMeetRest: Double;        // seconds until two of them may greet each other again
    FReplier: TPet;           // owes an answer to a greeting
    FReplyTo: string;
    FReplyIn: Double;
    FSettings: TSettings;
    FCatalog: TCharacterCatalog;
    FTray: TTray;
    FThumbnails: TCharacterThumbnails;
    FPanel: TQuickPanel;
    FSettingsWindow: TSettingsWindow;
    FStoreWindow: TStoreWindow;
    FChatWindow: TChatWindow;
    FWelcome: TWelcomeWindow;
    FPanelPos: TPoint;
    FImporter: TCharacterImporter;
    FGenerator: TLineGenerator;
    FSinceStart: Double;
    FGreeted: Boolean;
    FCatalogSignature: string;
    FSinceScan: Double;
    FAppliedReminders: Integer;
    FTimer: TTimer;
    FClock: TStopwatch;
    FGround: TGround;
    FAway: Boolean;
    FPaused: Boolean;      // paused by the user; stays until they undo it
    FIdlePaused: Boolean;  // paused because nobody is at the computer
    FPomodoro: Boolean;    // the pomodoro clock is running
    FPomodoroWork: Boolean; // in a round of work, not a break
    FPomodoroEnds: TDateTime;
    FSinceHousekeeping: Double;
    FSinceReminder: Double;
    FAlive: IAliveFlag;
    FUpdate: TUpdateInfo;
    FUpdateFound: Boolean;
    FUpdateBusy: Boolean;
    FUpdateAsked: Boolean;
    FUpdateText: string;
    procedure Tick(Sender: TObject);
    procedure Housekeep(AElapsed: Double);
    procedure PomodoroPhase(AWork: Boolean; const ATextFmt: string);
    function PomodoroMinutesLeft: Integer;
    function PomodoroStatus: string;
    function PomodoroCaption: string;
    function Focusing: Boolean;
    procedure PanelTogglePomodoro(Sender: TObject);
    procedure ApplyGround(const AGround: TGround);
    procedure SelectCharacter(const AId: string);
    procedure SelectFor(APet: TPet; const AId: string);
    function PetWith(const AId: string; AExcept: TPet = nil): TPet;
    function PetIds: TArray<string>;
    function AnyDragging: Boolean;
    procedure AddPet(APack: TCharacterPack);
    procedure RemovePet(AIndex: Integer);
    procedure StoreCast;
    procedure MeetPets(ADelta: Double);
    function MeetPause: Double;
    procedure WirePet(APet: TPet);
    function CountOthers(APet: TPet; AWindow: HWND): Integer;
    procedure SettingsPlace(ASlot: Integer; const AId: string);
    function NextInterval: Integer;
    procedure WakeTimer;
    procedure SetAway(AValue: Boolean);
    procedure ShowBubble(const AText: string; ASeconds: Double);
    procedure RefreshUI;
    procedure UpdateSettingsIcon;
    procedure ShowPanel(const AScreenPos: TPoint);
    function ReminderKey: Integer;
    procedure ApplyNames;
    function CatalogSignature: string;
    procedure ScanCharacters;
    procedure ReloadCatalog;
    procedure ShowWelcome;
    procedure WelcomeDone(Sender: TObject);
    procedure SettingsMoreCharacters(Sender: TObject);
    function PanelCharacters: TArray<TCharacterPack>;
    procedure GreetOncePerDay;
    procedure CheckForUpdate(AManual: Boolean);
    procedure UpdateChecked(AManual, AFound, AFailed: Boolean; const AInfo: TUpdateInfo);
    procedure InstallUpdate;
    procedure UpdateDownloaded(const AFile: string);
    procedure ShowUpdateState;
    procedure SettingsUpdateClick(Sender: TObject);
    procedure ApplyLanguage;
    procedure RebuildWindows;
    procedure UseLanguage(const ACode: string);
    procedure PanelLanguage(Sender: TObject);
    procedure WelcomeLanguage(Sender: TObject);
    // The character's events
    procedure PetWake(Sender: TObject);
    procedure PetLook(Sender: TObject);
    function PetHoverText: string;
    procedure PetContextMenu(APet: TPet; const AScreenPos: TPoint);
    procedure TrayClick(const AScreenPos: TPoint);
    procedure PetEnvironmentChanged(Sender: TObject);
    // Panel and settings window events
    procedure PanelSelectCharacter(const AId: string);
    procedure PanelTogglePause(Sender: TObject);
    procedure PanelToggleReminders(Sender: TObject);
    procedure PanelChat(Sender: TObject);
    procedure PanelSettings(Sender: TObject);
    procedure PanelExit(Sender: TObject);
    procedure SettingsChanged(Sender: TObject);
  public
    constructor Create(AWindow: TPetWindow);
    destructor Destroy; override;
    /// Loads the settings and characters and puts the character on screen.
    procedure Start;
  end;

implementation

uses
  System.Math, System.IOUtils, System.Threading, System.DateUtils, Vcl.Forms,
  Chico.App.Paths, Chico.App.Strings, Chico.Shell.Fullscreen, Chico.Characters.Store, Chico.AI.KeyStore;

const
  MotionInterval = 16;
  RestInterval = 1000;
  HousekeepingSeconds = 1.0;
  ScanSeconds = 3.0; // how often the characters folder is looked at
  GreetAfterSeconds = 4.0;
  UpdateCheckAfterSeconds = 30.0;
  PanelCharacterCount = 4; // one row of the panel
  IdlePauseSeconds = 60; // without keyboard or mouse, the character rests
  MaxDeltaSeconds = 2.0; // after sleep or a stalled message loop
  OwnReminderSeconds = 20.0; // the user's own reminders stay up longer
  DefaultCharacter = 'cat';
  // Characters that meet.
  MeetWidths = 1.1;         // this close, in character widths
  MeetFirstSeconds = 20.0;  // none right after the start
  MeetMinSeconds = 120.0;   // and then not too often
  MeetMaxSeconds = 300.0;
  MeetLineSeconds = 3.5;
  MeetGapSeconds = 0.4;
  VisitEverySeconds = 15.0; // how long, about, until one sets off to see another

constructor TAppController.Create(AWindow: TPetWindow);
begin
  inherited Create;
  FWindow := AWindow;
  FSettings := TSettings.Create(SettingsFile);
  FPets := TObjectList<TPet>.Create(True);
  FPet := TPet.Create(FWindow, FSettings);
  FPets.Add(FPet);
  FPanelPet := FPet;
  WirePet(FPet);
  FGenerator := TLineGenerator.Create;
  FAlive := NewAliveFlag;

  FThumbnails := TCharacterThumbnails.Create;
  FImporter := TCharacterImporter.Create(CharactersDir);
  FTray := TTray.Create;
  FTray.OnClick := TrayClick;

  FTimer := TTimer.Create(nil);
  FTimer.Enabled := False;
  FTimer.OnTimer := Tick;
end;

destructor TAppController.Destroy;
begin
  FTimer.Free;
  // The windows themselves belong to Application and outlive GDI+, so
  // everything drawn with GDI+ is released here.
  FWelcome.Free;
  FChatWindow.Free;
  FStoreWindow.Free;
  FSettingsWindow.Free;
  FPanel.Free;
  FThumbnails.Free;
  FImporter.Free;
  FTray.Free;
  FPets.Free;
  FAlive.Die; // an update check still running reports to nobody
  FGenerator.Free;
  FCatalog.Free;
  FSettings.Free;
  inherited;
end;

procedure TAppController.Start;
var
  Id: string;
  Friends: TArray<string>;
begin
  FSettings.Load;
  ApplyLanguage;
  // A folder holding only a source drawing becomes a character first.
  FImporter.Scan;
  FCatalog := TCharacterCatalog.Create(CharacterRoots);
  FCatalogSignature := CatalogSignature;
  if FCatalog.Count = 0 then
    raise Exception.Create(SNoCharacters + sLineBreak + FCatalog.Errors.Text);

  FAppliedReminders := ReminderKey;
  FGround := QueryGround;
  FPet.SetGround(FGround);

  // Until the user picks one, the character of the application's icon.
  if (FSettings.CharacterId = '') and (FCatalog.Find(DefaultCharacter) <> nil) then
    FSettings.CharacterId := DefaultCharacter;
  // Read before the first character is settled, which writes who is on screen.
  Friends := FSettings.Companions;
  SelectCharacter(FSettings.CharacterId);
  FPet.Appear;
  // The friends that were on screen last time; one that no longer works
  // is left out.
  for Id in Friends do
    if (FPets.Count <= MaxCompanions) and Assigned(FCatalog.Find(Id)) and (PetWith(Id) = nil) then
      try
        AddPet(FCatalog.Find(Id));
      except
        on ECharacterPack do ;
      end;
  StoreCast;

  FClock := TStopwatch.StartNew;
  FTimer.Interval := MotionInterval;
  FTimer.Enabled := True;

  if not FSettings.NameAsked then
    ShowWelcome;
end;

{ Timer }

procedure TAppController.Tick(Sender: TObject);
var
  Delta: Double;
  Pet: TPet;
begin
  // Left disabled if anything below raises, so a fault is reported once
  // instead of on every tick.
  FTimer.Enabled := False;

  Delta := Min(FClock.Elapsed.TotalSeconds, MaxDeltaSeconds);
  FClock := TStopwatch.StartNew;

  FSinceHousekeeping := FSinceHousekeeping + Delta;
  if FSinceHousekeeping >= HousekeepingSeconds then
  begin
    Housekeep(FSinceHousekeeping);
    FSinceHousekeeping := 0;
  end;

  if not FAway then
  begin
    for Pet in FPets do
      Pet.Update(Delta);
    MeetPets(Delta);
  end;

  FTimer.Interval := NextInterval;
  FTimer.Enabled := True;
end;

procedure TAppController.Housekeep(AElapsed: Double);
var
  Ground: TGround;
  Away: Boolean;
  Due: Integer;
  Own: TOwnReminder;
  Quiet: Boolean;
  Pet: TPet;
begin
  // Polled as well as event-driven: not every taskbar change is announced.
  Ground := QueryGround;
  if Ground <> FGround then
    ApplyGround(Ground);

  Away := UserIsBusyOrAway;
  if Away <> FAway then
    SetAway(Away);

  for Pet in FPets do
    Pet.Hints.NoteIdle(IdleSeconds);

  // Rests while nobody is there and carries on at the first key or mouse
  // move. A pause the user asked for is not touched by this.
  if (IdleSeconds >= IdlePauseSeconds) <> FIdlePaused then
  begin
    FIdlePaused := not FIdlePaused;
    for Pet in FPets do
    begin
      Pet.Resting := FPaused or FIdlePaused;
      if FIdlePaused then
        Pet.Hush;
    end;
    WakeTimer;
  end;

  // Lines from Claude: the pack that came with the character is always
  // used; while the setting is on, fresh ones are ordered in the
  // background and said first.
  FPet.Hints.Generator := FGenerator;
  FGenerator.Live := FSettings.AIEnabled;
  if FSettings.AIEnabled then
    FGenerator.Maintain(FPet.Pack, FSettings.AIModel);

  FSinceStart := FSinceStart + AElapsed;
  if not FGreeted and (FSinceStart >= GreetAfterSeconds) then
    GreetOncePerDay;

  FSinceScan := FSinceScan + AElapsed;
  if FSinceScan >= ScanSeconds then
  begin
    FSinceScan := 0;
    ScanCharacters;
  end;

  if not FAway then
    for Pet in FPets do
      Pet.BringToTop;

  if not FUpdateAsked and (FSinceStart >= UpdateCheckAfterSeconds) then
  begin
    FUpdateAsked := True;
    // The installer that brought this version, if there was one, is done by now.
    if not FUpdateBusy then
      ClearDownloads;
    if FSettings.UpdateAuto and (FSettings.UpdateChecked <> FormatDateTime('yyyy-mm-dd', Date)) then
      CheckForUpdate(False);
  end;

  // The pomodoro clock: work, break, work, ... until it is switched off.
  if FPomodoro and (Now >= FPomodoroEnds) then
    if FPomodoroWork then
      PomodoroPhase(False, SPomoBreak)
    else
      PomodoroPhase(True, SPomoBack);

  // Now and then it says something without being asked; not in the quiet
  // hours and not while the user is working against the clock.
  Quiet := Focusing or FSettings.IsQuiet(Now);
  // Each has its own mind about when.
  if not FPaused and not FIdlePaused and not Quiet then
    for Pet in FPets do
      Pet.Chatter(AElapsed);

  if FSettings.RemindersEnabled and not FPaused and not FIdlePaused and not Quiet then
  begin
    FSinceReminder := FSinceReminder + AElapsed;
    if (FSinceReminder >= FSettings.ReminderMinutes * 60) and not FAway and not FPet.Dragging and
      not FPet.Falling and not FPet.Speaking then
    begin
      FSinceReminder := 0;
      ShowBubble(FPet.Hints.NextTimedText, TimedBubbleSeconds);
    end;
  end;

  // What the user asked to be reminded of. It waits until they are there
  // to see it, and is said even while the character is paused.
  if not FAway and not FIdlePaused and not FPet.Dragging and not FPet.Tapped and FPet.Shown and
    not FPet.Falling then
  begin
    Due := FSettings.DueOwnReminder(Now);
    if Due >= 0 then
    begin
      Own := FSettings.OwnReminders[Due];
      FSettings.OwnReminderShown(Due, Now);
      FSettings.Save;
      ShowBubble(Own.TimeText + ' '#$00B7' ' + Own.Text, OwnReminderSeconds);
      RefreshUI;
    end;
  end;
end;

{ Updates }

procedure TAppController.ShowUpdateState;
var
  Button: string;
begin
  if FUpdateText = '' then
    FUpdateText := Format(SUpdateVersionFmt, [AppVersion]);
  if not FUpdateFound then
    Button := SUpdateCheck
  else if FUpdate.CanInstall then
    Button := SUpdateInstall
  else
    Button := SUpdateOpenPage;
  if Assigned(FSettingsWindow) then
    FSettingsWindow.SetUpdateState(FUpdateText, Button, not FUpdateBusy);
end;

procedure TAppController.CheckForUpdate(AManual: Boolean);
var
  Source: string;
  Alive: IAliveFlag;
begin
  if FUpdateBusy then
    Exit;
  FUpdateBusy := True;
  FUpdateText := SUpdateChecking;
  ShowUpdateState;
  Source := FSettings.UpdateSource;
  Alive := FAlive;
  TTask.Run(
    procedure
    var
      Info: TUpdateInfo;
      Found, Failed: Boolean;
    begin
      Found := False;
      Failed := False;
      try
        Found := FindUpdate(Source, Info);
      except
        Failed := True;
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            UpdateChecked(AManual, Found, Failed, Info);
        end);
    end);
end;

procedure TAppController.UpdateChecked(AManual, AFound, AFailed: Boolean; const AInfo: TUpdateInfo);
begin
  FUpdateBusy := False;
  if AFailed then
    FUpdateText := SUpdateFailed
  else
  begin
    FSettings.UpdateChecked := FormatDateTime('yyyy-mm-dd', Date);
    FSettings.Save;
    FUpdateFound := AFound;
    if AFound then
    begin
      FUpdate := AInfo;
      FUpdateText := Format(SUpdateFoundFmt, [AInfo.Version]);
      // Found while the user was not looking: the character mentions it.
      if not AManual then
        ShowBubble(Format(SUpdateBubbleFmt, [AInfo.Version]), TimedBubbleSeconds);
    end
    else
      FUpdateText := Format(SUpdateNoneFmt, [AppVersion]);
  end;
  ShowUpdateState;
end;

procedure TAppController.InstallUpdate;
var
  Info: TUpdateInfo;
  Alive: IAliveFlag;
begin
  FUpdateBusy := True;
  FUpdateText := SUpdateDownloading;
  ShowUpdateState;
  Info := FUpdate;
  Alive := FAlive;
  TTask.Run(
    procedure
    var
      Installer: string;
    begin
      try
        Installer := DownloadInstaller(Info);
      except
        Installer := '';
      end;
      TThread.Queue(nil,
        procedure
        begin
          if Alive.Alive then
            UpdateDownloaded(Installer);
        end);
    end);
end;

procedure TAppController.UpdateDownloaded(const AFile: string);
begin
  FUpdateBusy := False;
  try
    if AFile = '' then
      raise EUpdate.Create('nothing was downloaded');
    RunInstaller(AFile);
  except
    FUpdateText := SUpdateDownloadFailed;
    ShowUpdateState;
    Exit;
  end;
  // The installer replaces the program and starts it again.
  FWindow.Close;
end;

procedure TAppController.SettingsUpdateClick(Sender: TObject);
begin
  if FUpdateBusy then
    Exit;
  if not FUpdateFound then
    CheckForUpdate(True)
  else if FUpdate.CanInstall then
    InstallUpdate
  else
    OpenUpdatePage(FUpdate);
end;

function TAppController.NextInterval: Integer;
var
  Pet: TPet;
begin
  Result := RestInterval;
  if not FAway then
    for Pet in FPets do
      Result := Min(Result, Pet.NextInterval);
end;

procedure TAppController.WakeTimer;
begin
  if FTimer.Enabled then
    FTimer.Interval := MotionInterval;
end;

{ Environment }

procedure TAppController.ApplyGround(const AGround: TGround);
var
  Pet: TPet;
begin
  FGround := AGround;
  for Pet in FPets do
    Pet.SetGround(AGround);
end;

procedure TAppController.SetAway(AValue: Boolean);
var
  Pet: TPet;
begin
  FAway := AValue;
  for Pet in FPets do
    Pet.Away := AValue;
end;

{ Character }

procedure TAppController.SelectCharacter(const AId: string);
begin
  SelectFor(FPet, AId);
  StoreCast;
  ApplyNames;
  RefreshUI;
end;

procedure TAppController.SelectFor(APet: TPet; const AId: string);
var
  Chosen, Old: TCharacterPack;
  Other: TPet;
begin
  Chosen := FCatalog.Find(AId);
  if Chosen = nil then
    Chosen := FCatalog[0];
  if APet.Pack = Chosen then
    Exit;
  // No character is on screen twice: one that is there already changes
  // places with this one.
  Other := PetWith(Chosen.Id, APet);
  Old := APet.Pack;
  APet.SetPack(Chosen);
  if Assigned(Other) and Assigned(Old) then
    Other.SetPack(Old);
end;

function TAppController.PetWith(const AId: string; AExcept: TPet): TPet;
var
  Pet: TPet;
begin
  Result := nil;
  for Pet in FPets do
    if (Pet <> AExcept) and Assigned(Pet.Pack) and SameText(Pet.Pack.Id, AId) then
      Result := Pet;
end;

function TAppController.PetIds: TArray<string>;
var
  Pet: TPet;
begin
  Result := nil;
  for Pet in FPets do
    Result := Result + [Pet.Pack.Id];
end;

function TAppController.AnyDragging: Boolean;
var
  Pet: TPet;
begin
  Result := False;
  for Pet in FPets do
    if Pet.Dragging then
      Result := True;
end;

function TAppController.CountOthers(APet: TPet; AWindow: HWND): Integer;
var
  Pet: TPet;
begin
  Result := 0;
  for Pet in FPets do
    if (Pet <> APet) and Pet.UsesWindow(AWindow) then
      Inc(Result);
end;

procedure TAppController.WirePet(APet: TPet);
begin
  APet.OnWake := PetWake;
  APet.OnLook := PetLook;
  APet.OnHoverText := PetHoverText;
  APet.OnCountOthers := CountOthers;
  APet.OnContextMenu := PetContextMenu;
  APet.OnEnvironmentChanged := PetEnvironmentChanged;
end;

procedure TAppController.AddPet(APack: TCharacterPack);
var
  Pet: TPet;
begin
  Pet := TPet.CreateBeside(FSettings);
  try
    WirePet(Pet);
    Pet.SetGround(FGround);
    Pet.SetPack(APack);
    Pet.Resting := FPaused or FIdlePaused;
    Pet.Focused := Focusing;
    Pet.Appear;
    if FAway then
      Pet.Away := True;
  except
    Pet.Free;
    raise;
  end;
  FPets.Add(Pet);
end;

procedure TAppController.RemovePet(AIndex: Integer);
begin
  // Never the first one.
  if (AIndex < 1) or (AIndex >= FPets.Count) then
    Exit;
  if FReplier = FPets[AIndex] then
    FReplier := nil;
  if FPanelPet = FPets[AIndex] then
  begin
    FPanelPet := FPet;
    FreeAndNil(FPanel);
  end;
  FPets.Delete(AIndex);
end;

function TAppController.MeetPause: Double;
begin
  if FSettings.MeetSeconds > 0 then
    Exit(FSettings.MeetSeconds);
  Result := MeetMinSeconds + Random * (MeetMaxSeconds - MeetMinSeconds);
end;

procedure TAppController.MeetPets(ADelta: Double);
var
  I, J: Integer;
  First, Second: TPet;
begin
  // The answer to a greeting comes once the greeting has been read.
  if Assigned(FReplier) then
  begin
    FReplyIn := FReplyIn - ADelta;
    if FReplyIn <= 0 then
    begin
      if not FReplier.Dragging and not FReplier.Falling and not FReplier.Speaking then
        FReplier.Say(Format(SMeetReplies[Random(Length(SMeetReplies))], [FReplyTo]), MeetLineSeconds);
      FReplier := nil;
    end;
    Exit;
  end;

  if FMeetRest = 0 then
    FMeetRest := MeetFirstSeconds;
  FMeetRest := FMeetRest - ADelta;
  if (FMeetRest > 0) or (FPets.Count < 2) or FPaused or FIdlePaused or Focusing or FSettings.IsQuiet(Now) then
  begin
    FMeetRest := Max(FMeetRest, 0.001);
    Exit;
  end;

  // Two that come close stop, turn to each other and say hello: one
  // first, then the other, so the bubbles are not on top of each other.
  for I := 0 to FPets.Count - 2 do
    for J := I + 1 to FPets.Count - 1 do
    begin
      First := FPets[I];
      Second := FPets[J];
      if not First.CanMeet or not Second.CanMeet or not First.StandsWith(Second) or
        (Abs(First.Middle - Second.Middle) > MeetWidths * (First.Width + Second.Width) / 2) then
        Continue;
      if Random < 0.5 then
      begin
        First := FPets[J];
        Second := FPets[I];
      end;
      First.TurnTo(Second, MeetLineSeconds);
      Second.TurnTo(First, MeetLineSeconds + MeetGapSeconds);
      First.Say(Format(SMeetLines[Random(Length(SMeetLines))], [Second.DisplayName]), MeetLineSeconds);
      FReplier := Second;
      FReplyTo := First.DisplayName;
      FReplyIn := MeetLineSeconds + MeetGapSeconds;
      FMeetRest := MeetPause;
      Exit;
    end;
  // Nobody close enough: now and then one walks over to another, and
  // the next steps look again.
  FMeetRest := 0.001;
  if Random < ADelta / VisitEverySeconds then
  begin
    First := FPets[Random(FPets.Count)];
    Second := FPets[Random(FPets.Count)];
    if (First <> Second) and First.CanMeet and Second.CanMeet and First.StandsWith(Second) then
      First.Visit(Second);
  end;
end;

procedure TAppController.StoreCast;
var
  Ids, Friends: TArray<string>;
begin
  // Who is on screen, for the next start.
  Ids := PetIds;
  Friends := Copy(Ids, 1);
  if SameText(FSettings.CharacterId, Ids[0]) and
    SameText(string.Join(',', FSettings.Companions), string.Join(',', Friends)) then
    Exit;
  if not SameText(FSettings.CharacterId, Ids[0]) then
  begin
    FSettings.CharacterId := Ids[0];
    FSettings.NoteRecent(Ids[0]);
  end;
  FSettings.Companions := Friends;
  FSettings.Save;
end;

procedure TAppController.RefreshUI;
begin
  if Assigned(FPanel) then
    FPanel.SetState(FPanelPet.Pack.Id, FPaused, FSettings.RemindersEnabled, PomodoroCaption, FPomodoro);
  if Assigned(FSettingsWindow) then
    FSettingsWindow.Sync(PetIds);
end;

procedure TAppController.UpdateSettingsIcon;
var
  Icon: HICON;
begin
  if not Assigned(FSettingsWindow) then
    Exit;
  Icon := FPet.CreateIcon(GetSystemMetrics(SM_CXICON));
  if Icon <> 0 then
    FSettingsWindow.Icon.Handle := Icon;
end;

procedure TAppController.ApplyNames;
var
  Pet: TPet;
begin
  for Pet in FPets do
    Pet.ApplyNames;
  FTray.SetIcon(0, SAppName + ' - ' + FPet.DisplayName);
  // The panel is rebuilt with the new names the next time it opens.
  if Assigned(FPanel) and not FPanel.Visible then
    FreeAndNil(FPanel);
end;

{ Characters folder }

function TAppController.CatalogSignature: string;
var
  Root, Folder, Name: string;
  Builder: TStringBuilder;
  Age: TDateTime;
begin
  // Changes whenever a character is added, removed or edited.
  Builder := TStringBuilder.Create;
  try
    for Root in CharacterRoots do
      if TDirectory.Exists(Root) then
    for Folder in TDirectory.GetDirectories(Root) do
    begin
      Builder.Append(ExtractFileName(Folder));
      for Name in TArray<string>.Create('pet.ini', 'sheet.png') do
        if FileAge(TPath.Combine(Folder, Name), Age) then
          Builder.Append('|').Append(FloatToStr(Age));
      Builder.Append(';');
    end;
    Result := Builder.ToString;
  finally
    Builder.Free;
  end;
end;

procedure TAppController.ScanCharacters;
var
  Signature, Problem: string;
begin
  // Not while the user is in the middle of something that shows the
  // current characters.
  if AnyDragging or (Assigned(FPanel) and FPanel.Visible) or (Assigned(FWelcome) and FWelcome.Visible) then
    Exit;

  FImporter.Scan;
  if (FImporter.Errors.Count > 0) and not FPet.Speaking and not FAway then
  begin
    Problem := FImporter.Errors[0];
    ShowBubble(Format(SImportFailedFmt, [Copy(Problem, 1, Pos(':', Problem) - 1)]), TimedBubbleSeconds);
  end;

  Signature := CatalogSignature;
  if Signature <> FCatalogSignature then
  begin
    FCatalogSignature := Signature;
    ReloadCatalog;
  end;
end;

procedure TAppController.ReloadCatalog;
var
  Fresh, Old: TCharacterCatalog;
  Arrived: string;
  Cast: TArray<string>;
  SettingsWereOpen, Kept: Boolean;
  I: Integer;
begin
  Fresh := TCharacterCatalog.Create(CharacterRoots);
  if Fresh.Count = 0 then
  begin
    Fresh.Free; // keep what is working
    Exit;
  end;

  Arrived := '';
  for I := 0 to Fresh.Count - 1 do
    if FCatalog.Find(Fresh[I].Id) = nil then
      Arrived := FSettings.PetName(Fresh[I].Id, Fresh[I].Name);

  // Everything that holds on to the old packs or their pictures goes first.
  SettingsWereOpen := Assigned(FSettingsWindow) and FSettingsWindow.Visible;
  FreeAndNil(FSettingsWindow);
  FreeAndNil(FPanel);
  FThumbnails.Clear;

  Cast := PetIds;
  Old := FCatalog;
  FCatalog := Fresh;
  for I := 0 to FPets.Count - 1 do
    FPets[I].DropPack;
  try
    try
      SelectFor(FPet, Cast[0]);
    except
      // The character on screen was the one that changed, and for the worse.
      SelectFor(FPet, FCatalog[0].Id);
    end;
    // A friend that is gone, or no longer works, leaves the screen.
    for I := FPets.Count - 1 downto 1 do
    begin
      Kept := Assigned(FCatalog.Find(Cast[I])) and (PetWith(Cast[I]) = nil);
      if Kept then
        try
          FPets[I].SetPack(FCatalog.Find(Cast[I]));
        except
          Kept := False;
        end;
      if not Kept then
        RemovePet(I);
    end;
  finally
    Old.Free;
  end;
  StoreCast;
  ApplyNames;
  RefreshUI;

  if SettingsWereOpen then
    PanelSettings(Self);
  // A download is what brought the new character; the user is still there.
  if Assigned(FStoreWindow) and FStoreWindow.Visible then
    SetForegroundWindow(FStoreWindow.Handle);
  if (Arrived <> '') and not FAway then
    ShowBubble(Format(SNewCharacterFmt, [Arrived]), TimedBubbleSeconds);
  WakeTimer;
end;

{ First run }

procedure TAppController.ShowWelcome;
var
  Source: string;
begin
  if not Assigned(FWelcome) then
  begin
    Source := FSettings.StoreIndex;
    if Source = '' then
      Source := DefaultStoreIndex;
    FWelcome := TWelcomeWindow.CreateWindow(FSettings, FCatalog, FThumbnails, FPet.Pack.Id, Source, UserCharactersDir);
    FWelcome.OnLanguage := WelcomeLanguage;
    FWelcome.OnDone := WelcomeDone;
  end;
  FWelcome.Show;
  SetForegroundWindow(FWelcome.Handle);
end;

procedure TAppController.WelcomeDone(Sender: TObject);
begin
  FSettings.NameAsked := True;
  // From here on the language is the user's choice, not Windows'.
  FSettings.Language := LanguageCodes[CurrentLanguage];
  if FWelcome.Accepted then
  begin
    try
      // One picked from the catalog has just been downloaded.
      if FCatalog.Find(FWelcome.CharacterId) = nil then
      begin
        FCatalogSignature := CatalogSignature;
        ReloadCatalog;
      end;
      SelectCharacter(FWelcome.CharacterId);
    except
      on E: Exception do
        MessageBox(0, PChar(Format(SCharacterFailedFmt, [FWelcome.CharacterId, E.Message])), PChar(SAppName),
          MB_OK or MB_ICONWARNING);
    end;
    FSettings.UserName := FWelcome.UserName;
    FSettings.SetPetName(FPet.Pack.Id, FWelcome.PetName, FPet.Pack.Name);
  end;
  FSettings.Save;
  ApplyNames;
  RefreshUI;
  if FWelcome.Accepted and not FAway then
  begin
    // This is the day's greeting.
    FGreeted := True;
    FSettings.LastGreeting := FormatDateTime('yyyy-mm-dd', Date);
    FSettings.Save;
    ShowBubble(FPet.Hints.Personalize(SNiceToMeetYou), TimedBubbleSeconds);
  end;
end;

procedure TAppController.GreetOncePerDay;
var
  Today: string;
begin
  // Put off while the user is being asked their name or is busy with the
  // character; tried again on the next pass.
  if FAway or FPet.Dragging or FPet.Speaking or not FSettings.NameAsked or FSettings.IsQuiet(Now) or
    (Assigned(FWelcome) and FWelcome.Visible) or (Assigned(FPanel) and FPanel.Visible) then
    Exit;
  FGreeted := True;
  Today := FormatDateTime('yyyy-mm-dd', Date);
  if FSettings.LastGreeting = Today then
    Exit;
  FSettings.LastGreeting := Today;
  FSettings.Save;
  ShowBubble(FPet.Hints.Greeting, TimedBubbleSeconds);
end;

function TAppController.ReminderKey: Integer;
begin
  Result := FSettings.ReminderMinutes;
  if not FSettings.RemindersEnabled then
    Result := -Result;
end;

function TAppController.PanelCharacters: TArray<TCharacterPack>;
var
  Wanted: TArray<string>;
  Id: string;
  I: Integer;

  function IsWanted(const AId: string): Boolean;
  var
    Entry: string;
  begin
    Result := False;
    for Entry in Wanted do
      if SameText(Entry, AId) then
        Result := True;
  end;

begin
  // The panel is for switching quickly: the character it was opened on and the
  // ones used lately, topped up from the start of the list. They keep the
  // order of the full list, so each stays where the user last saw it.
  Wanted := [FPanelPet.Pack.Id];
  for Id in FSettings.Recent do
    if (Length(Wanted) < PanelCharacterCount) and not IsWanted(Id) and Assigned(FCatalog.Find(Id)) then
      Wanted := Wanted + [Id];
  for I := 0 to FCatalog.Count - 1 do
    if (Length(Wanted) < PanelCharacterCount) and not IsWanted(FCatalog[I].Id) then
      Wanted := Wanted + [FCatalog[I].Id];
  Result := nil;
  for I := 0 to FCatalog.Count - 1 do
    if IsWanted(FCatalog[I].Id) then
      Result := Result + [FCatalog[I]];
end;

procedure TAppController.ShowPanel(const AScreenPos: TPoint);
begin
  FPanelPet.Hush;
  // Talking needs a key, which may have been given since the last time.
  if Assigned(FPanel) and (FPanel.HasChat <> HasApiKey) then
    FreeAndNil(FPanel);
  if not Assigned(FPanel) then
  begin
    FPanel := TQuickPanel.CreatePanel(FSettings, PanelCharacters, FThumbnails, HasApiKey);
    FPanel.OnSelectCharacter := PanelSelectCharacter;
    FPanel.OnTogglePause := PanelTogglePause;
    FPanel.OnToggleReminders := PanelToggleReminders;
    FPanel.OnTogglePomodoro := PanelTogglePomodoro;
    FPanel.OnLanguage := PanelLanguage;
    FPanel.OnChat := PanelChat;
    FPanel.OnSettings := PanelSettings;
    FPanel.OnExit := PanelExit;
  end;
  RefreshUI;
  FPanelPos := AScreenPos;
  FPanel.PopupAt(AScreenPos);
end;

{ Drawing }

procedure TAppController.ShowBubble(const AText: string; ASeconds: Double);
begin
  FPet.Say(AText, ASeconds);
end;

{ The character's events }

procedure TAppController.PetWake(Sender: TObject);
begin
  WakeTimer;
end;

procedure TAppController.PetLook(Sender: TObject);
begin
  // The icons show the first character.
  if Sender <> FPet then
    Exit;
  FTray.SetIcon(FPet.CreateIcon(GetSystemMetrics(SM_CXSMICON)), SAppName + ' - ' + FPet.DisplayName);
  UpdateSettingsIcon;
end;

function TAppController.PetHoverText: string;
begin
  // While the clock runs, it says how long is left.
  if FPomodoro then
    Result := PomodoroStatus
  else
    Result := '';
end;

procedure TAppController.PetContextMenu(APet: TPet; const AScreenPos: TPoint);
begin
  // The panel is about the character that was clicked.
  if APet <> FPanelPet then
  begin
    FPanelPet := APet;
    FreeAndNil(FPanel);
  end;
  ShowPanel(AScreenPos);
end;

procedure TAppController.TrayClick(const AScreenPos: TPoint);
begin
  PetContextMenu(FPet, AScreenPos);
end;

procedure TAppController.PetEnvironmentChanged(Sender: TObject);
begin
  // The new work area is not always in place when the message arrives, so
  // it is picked up by the next housekeeping pass, brought forward to now.
  FSinceHousekeeping := HousekeepingSeconds;
  WakeTimer;
end;

{ Panel and settings window events }

procedure TAppController.PanelSelectCharacter(const AId: string);
begin
  SettingsPlace(FPets.IndexOf(FPanelPet), AId);
end;

procedure TAppController.SettingsPlace(ASlot: Integer; const AId: string);
begin
  // Slot 0 is the first character; an empty AId takes a friend off screen.
  try
    if AId = '' then
      RemovePet(ASlot)
    else if (ASlot >= 0) and (ASlot < FPets.Count) then
      SelectFor(FPets[ASlot], AId)
    else if (FPets.Count <= MaxCompanions) and (PetWith(AId) = nil) and Assigned(FCatalog.Find(AId)) then
      AddPet(FCatalog.Find(AId));
  except
    on E: Exception do
      MessageBox(0, PChar(Format(SCharacterFailedFmt, [AId, E.Message])), PChar(SAppName),
        MB_OK or MB_ICONWARNING or MB_SETFOREGROUND);
  end;
  StoreCast;
  ApplyNames;
  RefreshUI;
  WakeTimer;
end;

procedure TAppController.PanelTogglePause(Sender: TObject);
var
  Pet: TPet;
begin
  FPaused := not FPaused;
  for Pet in FPets do
  begin
    Pet.Resting := FPaused or FIdlePaused;
    if FPaused then
      Pet.Hush;
  end;
  FSinceReminder := 0;
  RefreshUI;
  WakeTimer;
end;

{ Pomodoro }

function TAppController.Focusing: Boolean;
begin
  Result := FPomodoro and FPomodoroWork;
end;

procedure TAppController.PomodoroPhase(AWork: Boolean; const ATextFmt: string);
var
  Minutes: Integer;
  Pet: TPet;
begin
  FPomodoroWork := AWork;
  if AWork then
    Minutes := FSettings.PomodoroWork
  else
    Minutes := FSettings.PomodoroBreak;
  FPomodoroEnds := IncMinute(Now, Minutes);
  // Sits and waits through the work, wanders about in the break.
  for Pet in FPets do
  begin
    Pet.Focused := AWork;
    Pet.ResetTalk;
  end;
  if not FAway then
    ShowBubble(Format(ATextFmt, [Minutes]), OwnReminderSeconds);
  RefreshUI;
  WakeTimer;
end;

function TAppController.PomodoroMinutesLeft: Integer;
begin
  Result := Max(1, Ceil(SecondSpan(Now, FPomodoroEnds) / 60));
  if Now >= FPomodoroEnds then
    Result := 0;
end;

function TAppController.PomodoroStatus: string;
begin
  if FPomodoroWork then
    Result := Format(SPomoWorkLeft, [PomodoroMinutesLeft])
  else
    Result := Format(SPomoBreakLeft, [PomodoroMinutesLeft]);
end;

function TAppController.PomodoroCaption: string;
begin
  Result := SPomodoro;
  if FPomodoro then
    Result := Result + ' '#$00B7' ' + Format(SMinutesFmt, [PomodoroMinutesLeft]);
end;

procedure TAppController.PanelTogglePomodoro(Sender: TObject);
var
  Pet: TPet;
begin
  FPomodoro := not FPomodoro;
  if FPomodoro then
    PomodoroPhase(True, SPomoStart)
  else
  begin
    for Pet in FPets do
    begin
      Pet.Focused := False;
      Pet.Hush;
    end;
    RefreshUI;
    WakeTimer;
  end;
end;

procedure TAppController.PanelToggleReminders(Sender: TObject);
begin
  FSettings.RemindersEnabled := not FSettings.RemindersEnabled;
  SettingsChanged(Sender);
end;

procedure TAppController.PanelChat(Sender: TObject);
begin
  // One conversation at a time: another character starts a new one.
  if Assigned(FChatWindow) and not SameText(FChatWindow.CharacterId, FPanelPet.Pack.Id) then
    FreeAndNil(FChatWindow);
  if not Assigned(FChatWindow) then
    FChatWindow := TChatWindow.CreateWindow(FPanelPet.Pack, FPanelPet.DisplayName, FSettings.AIModel,
      LanguageCodes[CurrentLanguage]);
  FChatWindow.Icon.Handle := FPanelPet.CreateIcon(GetSystemMetrics(SM_CXICON));
  FChatWindow.Open;
end;

procedure TAppController.PanelSettings(Sender: TObject);
begin
  if not Assigned(FSettingsWindow) then
  begin
    FSettingsWindow := TSettingsWindow.CreateWindow(FSettings, FCatalog, FThumbnails);
    FSettingsWindow.OnPlace := SettingsPlace;
    FSettingsWindow.OnChanged := SettingsChanged;
    FSettingsWindow.OnMoreCharacters := SettingsMoreCharacters;
    FSettingsWindow.OnUpdateClick := SettingsUpdateClick;
    ShowUpdateState;
    UpdateSettingsIcon;
  end;
  RefreshUI;
  FSettingsWindow.WindowState := wsNormal;
  FSettingsWindow.Show;
  SetForegroundWindow(FSettingsWindow.Handle);
end;

procedure TAppController.SettingsMoreCharacters(Sender: TObject);
var
  Source: string;
  Installed: TArray<string>;
  I: Integer;
begin
  Source := FSettings.StoreIndex;
  if Source = '' then
    Source := DefaultStoreIndex;
  for I := 0 to FCatalog.Count - 1 do
    Installed := Installed + [FCatalog[I].Id];
  // Made anew each time, so it shows what is missing now.
  FreeAndNil(FStoreWindow);
  FStoreWindow := TStoreWindow.CreateWindow(Source, UserCharactersDir, Installed);
  FStoreWindow.Show;
  SetForegroundWindow(FStoreWindow.Handle);
end;

procedure TAppController.PanelExit(Sender: TObject);
begin
  FWindow.Close;
end;

procedure TAppController.ApplyLanguage;
begin
  SetLanguage(LanguageFromCode(FSettings.Language));
  if CurrentLanguage = lgEnglish then
    PackLanguage := 'en'
  else
    PackLanguage := '';
  FGenerator.Language := LanguageCodes[CurrentLanguage];
  FUpdateText := '';
end;

procedure TAppController.UseLanguage(const ACode: string);
var
  Pet: TPet;
begin
  FSettings.Language := ACode;
  FSettings.Save;
  ApplyLanguage;
  for Pet in FPets do
  begin
    Pet.Hints.SetPack(Pet.Pack);
    Pet.Hush;
  end;
  ApplyNames;
end;

procedure TAppController.PanelLanguage(Sender: TObject);
begin
  UseLanguage(LanguageCodes[FPanel.Language]);
  // The panel is made again in the new language and put back where it
  // was; not from inside its own event.
  TThread.ForceQueue(nil,
    procedure
    begin
      RebuildWindows;
      ShowPanel(FPanelPos);
    end);
end;

procedure TAppController.WelcomeLanguage(Sender: TObject);
begin
  UseLanguage(FSettings.Language);
  RebuildWindows;
end;

procedure TAppController.RebuildWindows;
var
  Tab: Integer;
  Open: Boolean;
begin
  // Windows read their texts when they are made, so they are made again.
  FreeAndNil(FPanel);
  FreeAndNil(FChatWindow);
  FreeAndNil(FStoreWindow);
  Open := Assigned(FSettingsWindow) and FSettingsWindow.Visible;
  Tab := 0;
  if Assigned(FSettingsWindow) then
    Tab := FSettingsWindow.ActiveTab;
  FreeAndNil(FSettingsWindow);
  if Open then
  begin
    PanelSettings(nil);
    FSettingsWindow.ActiveTab := Tab;
  end;
end;

procedure TAppController.SettingsChanged(Sender: TObject);
var
  Pet: TPet;
begin
  // The settings object already holds the new values; put them to work.
  FSettings.Save;
  if LanguageFromCode(FSettings.Language) <> CurrentLanguage then
  begin
    ApplyLanguage;
    for Pet in FPets do
    begin
      Pet.Hints.SetPack(Pet.Pack);
      Pet.Hush;
    end;
    // Not from inside an event of the window that is about to be freed.
    TThread.ForceQueue(nil, RebuildWindows);
  end;
  ApplyNames;
  for Pet in FPets do
    Pet.ApplySettings;
  if ReminderKey <> FAppliedReminders then
  begin
    FAppliedReminders := ReminderKey;
    FSinceReminder := 0;
  end;
  RefreshUI;
  WakeTimer;
end;

end.
