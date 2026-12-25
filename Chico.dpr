program Chico;

{$R 'res\Chico.Manifest.res' 'res\Chico.Manifest.rc'}
{$R 'res\Chico.Icon.res' 'res\Chico.Icon.rc'}

uses
  Winapi.Windows,
  System.SysUtils,
  Vcl.Forms,
  Chico.App.Strings in 'src\Chico.App.Strings.pas',
  Chico.App.Paths in 'src\Chico.App.Paths.pas',
  Chico.App.Settings in 'src\Chico.App.Settings.pas',
  Chico.App.Pet in 'src\Chico.App.Pet.pas',
  Chico.App.Controller in 'src\Chico.App.Controller.pas',
  Chico.App.Updater in 'src\Chico.App.Updater.pas',
  Chico.Graphics.LayeredSurface in 'src\Chico.Graphics.LayeredSurface.pas',
  Chico.Graphics.SpriteSheet in 'src\Chico.Graphics.SpriteSheet.pas',
  Chico.Graphics.Animator in 'src\Chico.Graphics.Animator.pas',
  Chico.Characters.Pack in 'src\Chico.Characters.Pack.pas',
  Chico.Characters.Thumbnails in 'src\Chico.Characters.Thumbnails.pas',
  Chico.Characters.Importer in 'src\Chico.Characters.Importer.pas',
  Chico.Behavior.StateMachine in 'src\Chico.Behavior.StateMachine.pas',
  Chico.Hints.Provider in 'src\Chico.Hints.Provider.pas',
  Chico.Characters.Store in 'src\Chico.Characters.Store.pas',
  Chico.UI.StoreForm in 'src\Chico.UI.StoreForm.pas',
  Chico.AI.Chat in 'src\Chico.AI.Chat.pas',
  Chico.UI.ChatForm in 'src\Chico.UI.ChatForm.pas',
  Chico.AI.KeyStore in 'src\Chico.AI.KeyStore.pas',
  Chico.AI.Client in 'src\Chico.AI.Client.pas',
  Chico.AI.LineGenerator in 'src\Chico.AI.LineGenerator.pas',
  Chico.Shell.Taskbar in 'src\Chico.Shell.Taskbar.pas',
  Chico.Shell.WindowTops in 'src\Chico.Shell.WindowTops.pas',
  Chico.Shell.Fullscreen in 'src\Chico.Shell.Fullscreen.pas',
  Chico.Shell.Autostart in 'src\Chico.Shell.Autostart.pas',
  Chico.Shell.Tray in 'src\Chico.Shell.Tray.pas',
  Chico.UI.Theme in 'src\Chico.UI.Theme.pas',
  Chico.UI.Controls in 'src\Chico.UI.Controls.pas',
  Chico.UI.LayeredForm in 'src\Chico.UI.LayeredForm.pas',
  Chico.UI.PetWindow in 'src\Chico.UI.PetWindow.pas',
  Chico.UI.HintBubble in 'src\Chico.UI.HintBubble.pas',
  Chico.UI.QuickPanel in 'src\Chico.UI.QuickPanel.pas',
  Chico.UI.SettingsForm in 'src\Chico.UI.SettingsForm.pas',
  Chico.UI.WelcomeForm in 'src\Chico.UI.WelcomeForm.pas';

var
  Controller: TAppController;

begin
  // One character per user session is enough.
  SingleInstanceMutex := CreateMutex(nil, False, 'Local\Chico.SingleInstance');
  if GetLastError = ERROR_ALREADY_EXISTS then
    Exit;

  try
    Randomize;
    Application.Initialize;
    Application.Title := SAppName;
    Application.MainFormOnTaskbar := True;
    Application.ShowMainForm := False; // the controller shows it, without activation
    Application.CreateForm(TPetWindow, PetWindow);

    Controller := TAppController.Create(PetWindow);
    try
      Controller.Start;
      Application.Run;
    finally
      // Before the units shut down: it holds GDI+ objects.
      Controller.Free;
    end;
  except
    on E: Exception do
      MessageBox(0, PChar(E.Message), PChar(SAppName), MB_OK or MB_ICONERROR);
  end;
end.
