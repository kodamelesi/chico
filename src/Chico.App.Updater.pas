unit Chico.App.Updater;

// Finds a newer release of the application on GitHub, downloads its
// installer and starts it. Everything that fetches blocks; call it from a
// background task.
//
// The installer is only run when its SHA-256 matches the digest GitHub
// publishes for the release file. It is not code-signed, so that digest,
// fetched over https from the repository's own release, is what is trusted.

interface

uses
  System.SysUtils;

const
  /// Keep in step with AppVersion in installer\Chico.iss.
  AppVersion = '1.2.0';
  RepositoryUrl = 'https://github.com/kodamelesi/chico';

type
  EUpdate = class(Exception);

  TUpdateInfo = record
    Version: string;
    /// The release's page, for reading about it or downloading by hand.
    PageUrl: string;
    InstallerUrl: string;
    Sha256: string;
    /// False when the release has no installer that can be checked; the
    /// page is then all there is to offer.
    function CanInstall: Boolean;
  end;

var
  /// The mutex that keeps a second copy from starting. Let go of before the
  /// installer runs, which refuses to work while it exists.
  SingleInstanceMutex: THandle;

/// Compares dotted numbers: 1.10.0 is newer than 1.9.3.
function IsNewerVersion(const ACandidate, ACurrent: string): Boolean;
/// True when a release newer than this application exists. ASource is empty
/// for GitHub or, for trying things out, a file holding a release as JSON.
function FindUpdate(const ASource: string; out AInfo: TUpdateInfo): Boolean;
/// Fetches and checks the installer; returns where it was put.
function DownloadInstaller(const AInfo: TUpdateInfo): string;
/// Removes installers left behind by earlier updates.
procedure ClearDownloads;
/// Starts the installer without questions. The application must quit next.
procedure RunInstaller(const AFile: string);
procedure OpenUpdatePage(const AInfo: TUpdateInfo);

implementation

uses
  Winapi.Windows, Winapi.ShellAPI, System.Classes, System.IOUtils, System.JSON, System.Hash,
  System.Net.HttpClient, System.Net.URLClient;

const
  DownloadFolder = 'ChicoUpdate';
  LatestRelease = 'https://api.github.com/repos/kodamelesi/chico/releases/latest';
  DownloadPrefix = RepositoryUrl + '/releases/download/';
  InstallerPrefix = 'ChicoSetup-';
  MaxReleaseBytes = 2 * 1024 * 1024;
  MaxInstallerBytes = 400 * 1024 * 1024;
  // GitHub turns away requests without one. Says nothing about the user.
  Agent = 'Chico-Updater';

function TUpdateInfo.CanInstall: Boolean;
begin
  Result := (InstallerUrl <> '') and (Length(Sha256) = 64);
end;

function IsPlainVersion(const AVersion: string): Boolean;
var
  C: Char;
begin
  Result := (AVersion <> '') and (Length(AVersion) <= 20) and CharInSet(AVersion[1], ['0'..'9']);
  for C in AVersion do
    if not CharInSet(C, ['0'..'9', '.']) then
      Result := False;
end;

function IsNewerVersion(const ACandidate, ACurrent: string): Boolean;
var
  A, B: TArray<string>;
  I, X, Y: Integer;
begin
  A := ACandidate.Split(['.']);
  B := ACurrent.Split(['.']);
  for I := 0 to 3 do
  begin
    X := 0;
    Y := 0;
    if I < Length(A) then
      X := StrToIntDef(A[I], 0);
    if I < Length(B) then
      Y := StrToIntDef(B[I], 0);
    if X <> Y then
      Exit(X > Y);
  end;
  Result := False;
end;

function IsLocal(const ALocation: string): Boolean;
begin
  Result := not ALocation.Contains('://');
end;

/// Empty when GitHub has no release yet.
function FetchRelease(const ASource: string): string;
var
  Client: THTTPClient;
  Response: IHTTPResponse;
begin
  if ASource <> '' then
  begin
    if not IsLocal(ASource) then
      raise EUpdate.Create('a test source must be a file');
    if TFile.GetSize(ASource) > MaxReleaseBytes then
      raise EUpdate.Create('release description is too large');
    Exit(TFile.ReadAllText(ASource, TEncoding.UTF8));
  end;

  Client := THTTPClient.Create;
  try
    Client.ConnectionTimeout := 10000;
    Client.ResponseTimeout := 30000;
    Response := Client.Get(LatestRelease, nil, [
      TNetHeader.Create('Accept', 'application/vnd.github+json'),
      TNetHeader.Create('User-Agent', Agent)]);
    if Response.StatusCode = 404 then
      Exit('');
    if Response.StatusCode <> 200 then
      raise EUpdate.CreateFmt('GitHub answered %d', [Response.StatusCode]);
    if Response.ContentLength > MaxReleaseBytes then
      raise EUpdate.Create('release description is too large');
    Result := Response.ContentAsString(TEncoding.UTF8);
  finally
    Client.Free;
  end;
end;

function FindUpdate(const ASource: string; out AInfo: TUpdateInfo): Boolean;
var
  Text, Name, Url, Digest: string;
  Json, Item: TJSONValue;
  Assets: TJSONArray;
begin
  AInfo := Default(TUpdateInfo);
  Text := FetchRelease(ASource);
  if Text = '' then
    Exit(False);

  Json := TJSONObject.ParseJSONValue(Text);
  try
    if not (Json is TJSONObject) then
      raise EUpdate.Create('release description is not JSON');
    AInfo.Version := Json.GetValue<string>('tag_name', '');
    if AInfo.Version.StartsWith('v', True) then
      Delete(AInfo.Version, 1, 1);
    // It ends up in a file name, so nothing but digits and dots.
    if not IsPlainVersion(AInfo.Version) then
      raise EUpdate.Create('release has no usable version');

    AInfo.PageUrl := Json.GetValue<string>('html_url', '');
    if not AInfo.PageUrl.StartsWith(RepositoryUrl + '/') then
      AInfo.PageUrl := RepositoryUrl + '/releases';

    if TJSONObject(Json).TryGetValue<TJSONArray>('assets', Assets) then
      for Item in Assets do
      begin
        Name := Item.GetValue<string>('name', '');
        Url := Item.GetValue<string>('browser_download_url', '');
        Digest := Item.GetValue<string>('digest', '');
        if not Name.StartsWith(InstallerPrefix, True) or not Name.EndsWith('.exe', True) or
          not Digest.StartsWith('sha256:', True) then
          Continue;
        // Only from this repository's releases; a test file names a file.
        if ASource = '' then
        begin
          if not Url.StartsWith(DownloadPrefix) then
            Continue;
        end
        else if not IsLocal(Url) or not FileExists(Url) then
          Continue;
        AInfo.InstallerUrl := Url;
        AInfo.Sha256 := Copy(Digest, Length('sha256:') + 1);
        Break;
      end;
  finally
    Json.Free;
  end;
  Result := IsNewerVersion(AInfo.Version, AppVersion);
end;

procedure ClearDownloads;
var
  Folder, Name: string;
begin
  try
    Folder := TPath.Combine(TPath.GetTempPath, DownloadFolder);
    if not TDirectory.Exists(Folder) then
      Exit;
    for Name in TDirectory.GetFiles(Folder, InstallerPrefix + '*.exe') do
      System.SysUtils.DeleteFile(Name);
    // Goes only if nothing else is in it.
    Winapi.Windows.RemoveDirectory(PChar(Folder));
  except
    // Tidying up is never worth an error.
  end;
end;

function DownloadInstaller(const AInfo: TUpdateInfo): string;
var
  Folder: string;
  Client: THTTPClient;
  Target: TFileStream;
  Response: IHTTPResponse;
  Complete: Boolean;
begin
  if not AInfo.CanInstall or not IsPlainVersion(AInfo.Version) then
    raise EUpdate.Create('this release cannot be installed from here');
  Folder := TPath.Combine(TPath.GetTempPath, DownloadFolder);
  ForceDirectories(Folder);
  Result := TPath.Combine(Folder, InstallerPrefix + AInfo.Version + '.exe');
  if FileExists(Result) then
    TFile.Delete(Result);

  Complete := False;
  try
    if IsLocal(AInfo.InstallerUrl) then
      TFile.Copy(AInfo.InstallerUrl, Result)
    else
    begin
      if not AInfo.InstallerUrl.StartsWith(DownloadPrefix) then
        raise EUpdate.Create('installer is not from the repository');
      Client := THTTPClient.Create;
      Target := TFileStream.Create(Result, fmCreate);
      try
        Client.ConnectionTimeout := 10000;
        Client.ResponseTimeout := 120000;
        Response := Client.Get(AInfo.InstallerUrl, Target, [TNetHeader.Create('User-Agent', Agent)]);
        if Response.StatusCode <> 200 then
          raise EUpdate.CreateFmt('download answered %d', [Response.StatusCode]);
      finally
        Target.Free;
        Client.Free;
      end;
    end;
    if TFile.GetSize(Result) > MaxInstallerBytes then
      raise EUpdate.Create('installer is too large');
    if not SameText(THashSHA2.GetHashStringFromFile(Result), AInfo.Sha256) then
      raise EUpdate.Create('installer does not match the release');
    Complete := True;
  finally
    // Nothing unchecked is left lying around to be run by mistake.
    if not Complete and FileExists(Result) then
      System.SysUtils.DeleteFile(Result);
  end;
end;

procedure RunInstaller(const AFile: string);
begin
  if SingleInstanceMutex <> 0 then
  begin
    CloseHandle(SingleInstanceMutex);
    SingleInstanceMutex := 0;
  end;
  if ShellExecute(0, 'open', PChar(AFile), '/SILENT /NORESTART', nil, SW_SHOWNORMAL) <= 32 then
    raise EUpdate.Create('the installer could not be started');
end;

procedure OpenUpdatePage(const AInfo: TUpdateInfo);
begin
  if AInfo.PageUrl.StartsWith(RepositoryUrl) then
    ShellExecute(0, 'open', PChar(AInfo.PageUrl), nil, nil, SW_SHOWNORMAL);
end;

end.
