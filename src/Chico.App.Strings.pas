unit Chico.App.Strings;

// This file is UTF-8 with a byte order mark; keep the mark, or the compiler
// reads the Turkish letters below as ANSI. build.ps1 restores it if lost.
//
// Every text the application shows, in Turkish and in English. The names
// are variables that SetLanguage fills; a window reads them when it is
// built, so one that is already open has to be made again afterwards.

interface

type
  TLanguage = (lgTurkish, lgEnglish);

const
  SAppName = 'Chico';
  LanguageCodes: array[TLanguage] of string = ('tr', 'en');
  /// How each language calls itself, for the selector in the settings.
  LanguageNames: array[TLanguage] of string = ('Türkçe', 'English');

var
  SFriends, SFriendAdd, SFriendRemove: string;
  // What two characters say when they meet; %s is the other one's name.
  SMeetLines, SMeetReplies: TArray<string>;
  SMenuCharacter, SMenuPause, SMenuReminders, SMenuSettings, SMenuExit: string;

  SSettingsTitle, SSettingsActivity, SActivityRare, SActivityNormal, SActivityOften, SSettingsSize,
  SSettingsReminders, SMinutesFmt, SSettingsAutostart, SClose, SSettingsUserName, SSettingsPetName,
  SSettingsLanguage, SSettingsOnWindows: string;

  SOwnHeading, SOwnTextHint, SOwnOnce, SOwnDaily, SOwnAdd, SOwnNone, SOwnBadTime, SOwnFull, SOwnToday,
  SOwnTomorrow: string;

  SPomodoro, SPomoStart, SPomoBreak, SPomoBack, SPomoWorkLeft, SPomoBreakLeft, SQuietHours: string;

  SWizardLanguage, SWizardCharacter, SWizardCharacterHint, SBack, SNext: string;

  SWelcomeTitle, SWelcomeHelloFmt, SWelcomeAsk, SWelcomePetName, SWelcomeStart, SNiceToMeetYou,
  SNiceToMeetYouNoName: string;

  SGreetingMorning, SGreetingAfternoon, SGreetingEvening: string;

  SSettingsAI, SSettingsBehavior, SCategoryAll, SCategoryOther, SSearchHint, SSearchNone: string;

  SSettingsUpdateAuto, SUpdateVersionFmt, SUpdateCheck, SUpdateChecking, SUpdateNoneFmt, SUpdateFailed,
  SUpdateFoundFmt, SUpdateInstall, SUpdateOpenPage, SUpdateDownloading, SUpdateDownloadFailed,
  SUpdateBubbleFmt: string;

  SStoreTitle, SStoreLoading, SStorePick, SStoreEmpty, SStoreFailed, SStoreNotConfigured,
  SStoreDownloadingFmt, SStoreInstalledFmt, SStoreDownloadFailedFmt, SStoreShowingFmt, SStoreSelectAll,
  SStoreSelectNone, SStoreDownload, SStoreDownloadCountFmt, SStoreProgressFmt, SStoreDoneFmt,
  SStoreDoneFailedFmt: string;

  SSettingsAIEnabled, SSettingsAITest, SAIKeyHint, SAIKeyStored, SAINoKey, SAITesting, SAIOk,
  SAIUnauthorized, SAINoCredit, SAIRateLimited, SAINetwork, SAIFailed: string;

  SChat, SChatTitleFmt, SChatHelloFmt, SChatHint, SChatSend, SChatNote, SChatTypingFmt, SChatNoKey,
  SChatRefused: string;

  SNewCharacterFmt, SImportFailedFmt: string;

  // Default wording of the reminders. A character pack may replace any of
  // them in its pet.ini. {time} and {minutes} are filled in when shown;
  // {name} is the user's name and {pet} the character's. Where the user
  // gave no name, {name} and the comma or space before it are left out.
  SReminderClock, SReminderBreak, SReminderWater: string;

  // Said now and then by every character once it knows the user's name.
  SPersonalLine1, SPersonalLine2, SPersonalLine3, SPersonalLine4: string;

  // Said by a character whose pack has no lines of its own.
  SGenericLine1, SGenericLine2, SGenericLine3: string;

  SNoCharacters, SCharacterFailedFmt: string;

function CurrentLanguage: TLanguage;
procedure SetLanguage(ALanguage: TLanguage);
/// Turkish on a Turkish Windows, English anywhere else.
function SystemLanguage: TLanguage;
/// 'tr' or 'en' gives that language; anything else the system's.
function LanguageFromCode(const ACode: string): TLanguage;

implementation

uses
  Winapi.Windows, System.SysUtils;

var
  FLanguage: TLanguage;

function CurrentLanguage: TLanguage;
begin
  Result := FLanguage;
end;

function SystemLanguage: TLanguage;
begin
  if (GetUserDefaultUILanguage and $3FF) = LANG_TURKISH then
    Result := lgTurkish
  else
    Result := lgEnglish;
end;

function LanguageFromCode(const ACode: string): TLanguage;
begin
  if SameText(Trim(ACode), 'tr') then
    Result := lgTurkish
  else if SameText(Trim(ACode), 'en') then
    Result := lgEnglish
  else
    Result := SystemLanguage;
end;

procedure UseTurkish;
begin
  SMenuCharacter := 'Karakter';
  SFriends := 'Ekrandaki arkadaşlar';
  SFriendAdd := '+ Ekle';
  SFriendRemove := 'Kaldır';
  SMeetLines := ['Selam %s!', 'Oo %s, sen de mi buradasın?', '%s! Nereye böyle?', 'Naber %s?',
    'Hey %s, bir şey buldun mu?', '%s, bugün nasılsın?', 'Yine mi karşılaştık %s?'];
  SMeetReplies := ['Selam %s!', 'İyidir %s, dolaşıyorum.', 'Öylesine geziyorum, sen?', 'Sana da selam %s!',
    'Görüşürüz %s, işim var.', 'Buralar hep benim yolum.'];
  SMenuPause := 'Duraklat';
  SMenuReminders := 'Hatırlatmalar';
  SPomodoro := 'Pomodoro';
  SPomoStart := 'Odaklanma başladı: %d dakika. Kolay gelsin!';
  SPomoBreak := 'Mola zamanı! %d dakika dinlen.';
  SPomoBack := 'Mola bitti. %d dakikalık yeni tur başladı.';
  SPomoWorkLeft := 'Odaklanma: %d dk kaldı.';
  SPomoBreakLeft := 'Mola: %d dk kaldı.';
  SQuietHours := 'Sessiz saatler';
  SOwnHeading := 'Kendi hatırlatmaların';
  SOwnTextHint := 'Ne hatırlatayım?';
  SOwnOnce := 'Bir kez';
  SOwnDaily := 'Her gün';
  SOwnAdd := 'Ekle';
  SOwnNone := 'Henüz hatırlatma yok.';
  SOwnBadTime := 'Saati 15:00 gibi yaz.';
  SOwnFull := 'Liste dolu.';
  SOwnToday := 'Bugün';
  SOwnTomorrow := 'Yarın';
  SMenuSettings := 'Ayarlar';
  SMenuExit := 'Çıkış';

  SSettingsTitle := 'Chico Ayarları';
  SSettingsActivity := 'Yürüme sıklığı';
  SActivityRare := 'Seyrek';
  SActivityNormal := 'Normal';
  SActivityOften := 'Sık';
  SSettingsOnWindows := 'Pencerelerin üstüne çıksın';
  SSettingsSize := 'Boyut';
  SSettingsReminders := 'Hatırlatmaları göster';
  SMinutesFmt := '%d dk';
  SSettingsAutostart := 'Windows açılınca başlat';
  SClose := 'Kapat';
  SSettingsUserName := 'Senin adın';
  SSettingsPetName := 'Karakterin adı';
  SSettingsLanguage := 'Dil';

  SWizardLanguage := 'Hangi dilde konuşalım?';
  SWizardCharacter := 'Bir arkadaş seç';
  SWizardCharacterHint := 'Sonradan ayarlardan değiştirebilirsin.';
  SBack := 'Geri';
  SNext := 'İleri';

  SWelcomeTitle := 'Tanışalım';
  SWelcomeHelloFmt := 'Merhaba! Ben %s.';
  SWelcomeAsk := 'Sana nasıl sesleneyim?';
  SWelcomePetName := 'Bana başka bir ad vermek istersen:';
  SWelcomeStart := 'Başlayalım';
  SNiceToMeetYou := 'Tanıştığımıza sevindim, {name}!';
  SNiceToMeetYouNoName := 'Tanıştığımıza sevindim!';

  SGreetingMorning := 'Günaydın {name}!';
  SGreetingAfternoon := 'İyi günler {name}!';
  SGreetingEvening := 'İyi akşamlar {name}!';

  SSettingsAI := 'Yapay zekâ';
  SSettingsBehavior := 'Davranış';
  SCategoryAll := 'Tümü';
  SCategoryOther := 'Diğer';
  SSearchHint := 'Karakter ara: ad, kategori ya da özellik';
  SSearchNone := 'Aramaya uyan karakter yok.';

  SSettingsUpdateAuto := 'Güncellemeleri otomatik denetle';
  SUpdateVersionFmt := 'Sürüm %s';
  SUpdateCheck := 'Şimdi denetle';
  SUpdateChecking := 'Denetleniyor...';
  SUpdateNoneFmt := 'Sürüm %s güncel.';
  SUpdateFailed := 'Denetlenemedi. Bağlantını kontrol et.';
  SUpdateFoundFmt := 'Yeni sürüm hazır: %s';
  SUpdateInstall := 'Güncelle';
  SUpdateOpenPage := 'Sayfayı aç';
  SUpdateDownloading := 'İndiriliyor...';
  SUpdateDownloadFailed := 'Güncelleme indirilemedi. Yeniden dene.';
  SUpdateBubbleFmt := 'Yeni sürümüm çıkmış: %s! Ayarlardan güncelleyebilirsin.';

  SStoreTitle := 'Daha fazla karakter';
  SStoreLoading := 'Katalog alınıyor...';
  SStorePick := 'Seçmek için tıkla, hemen indirmek için çift tıkla.';
  SStoreShowingFmt := 'Karakterler geliyor... %d / %d';
  SStoreSelectAll := 'Tümünü seç';
  SStoreSelectNone := 'Seçimi kaldır';
  SStoreDownload := 'İndir';
  SStoreDownloadCountFmt := 'İndir (%d)';
  SStoreProgressFmt := '%s indiriliyor... (%d / %d)';
  SStoreDoneFmt := '%d karakter indirildi.';
  SStoreDoneFailedFmt := '%d karakter indirildi, %d indirilemedi.';
  SStoreEmpty := 'Katalogdaki bütün karakterler zaten sende var.';
  SStoreFailed := 'Katalog alınamadı. Bağlantını kontrol edip yeniden dene.';
  SStoreNotConfigured := 'Katalog adresi henüz ayarlanmadı.';
  SStoreDownloadingFmt := '%s indiriliyor...';
  SStoreInstalledFmt := '%s indirildi.';
  SStoreDownloadFailedFmt := '%s indirilemedi.';

  SSettingsAIEnabled := 'Replikleri Claude yazsın';
  SSettingsAITest := 'Kaydet ve dene';
  SAIKeyHint := 'Claude API anahtarı';
  SAIKeyStored := 'Kayıtlı bir anahtar var. Değiştirmek için yenisini yazın.';
  SAINoKey := 'Anahtar girilmedi; karakter kendi hazır replikleriyle konuşur.';
  SAITesting := 'Deneniyor...';
  SAIOk := 'Bağlantı çalışıyor. Karaktere tıklayıp sohbet de edebilirsin.';
  SAIUnauthorized := 'Anahtar kabul edilmedi.';
  SAINoCredit := 'Bu anahtarın hesabında kullanılabilir kredi yok.';
  SAIRateLimited := 'Çok sık istek gönderildi; biraz sonra yeniden deneyin.';
  SAINetwork := 'Bağlantı kurulamadı.';
  SAIFailed := 'İstek başarısız oldu.';

  SChat := 'Sohbet et';
  SChatTitleFmt := '%s ile sohbet';
  SChatHelloFmt := 'Merhaba, ben %s! Ne konuşalım?';
  SChatHint := 'Bir şey yaz...';
  SChatSend := 'Gönder';
  SChatNote := 'Yazdıkların Claude''a gönderilir; bu bilgisayarda saklanmaz.';
  SChatTypingFmt := '%s düşünüyor...';
  SChatNoKey := 'Claude API anahtarı bulunamadı; ayarlardan girebilirsin.';
  SChatRefused := 'Bu konuda konuşamam; başka bir şey sorabilirsin.';

  SNewCharacterFmt := 'Yeni arkadaş geldi: %s';
  SImportFailedFmt := '"%s" klasöründeki çizimi karaktere çeviremedim.';

  SReminderClock := 'Saat {time}.';
  SReminderBreak := '{minutes} dakikadır ekran başındasın {name}. Kısa bir mola iyi gelir.';
  SReminderWater := 'Bir bardak su içmeyi unutma {name}.';

  SPersonalLine1 := 'Merhaba {name}!';
  SPersonalLine2 := 'Selam {name}, ben {pet}.';
  SPersonalLine3 := 'Bugün nasılsın {name}?';
  SPersonalLine4 := 'İyi ki buradasın {name}.';

  SGenericLine1 := 'Merhaba, ben {pet}!';
  SGenericLine2 := 'Buralarda dolaşıyorum.';
  SGenericLine3 := 'Bugün güzel bir gün.';

  SNoCharacters := 'Kullanılabilir karakter bulunamadı.';
  SCharacterFailedFmt := '"%s" karakteri yüklenemedi:'#13#10'%s';
end;

procedure UseEnglish;
begin
  SMenuCharacter := 'Character';
  SFriends := 'Friends on screen';
  SFriendAdd := '+ Add';
  SFriendRemove := 'Remove';
  SMeetLines := ['Hi %s!', 'Oh %s, you are here too?', '%s! Where are you off to?', 'What''s up, %s?',
    'Hey %s, found anything?', '%s, how is your day?', 'We meet again, %s.'];
  SMeetReplies := ['Hi %s!', 'All good, %s, just strolling.', 'Just wandering. You?', 'Hello to you too, %s!',
    'See you, %s, I am busy.', 'This is my usual route.'];
  SMenuPause := 'Pause';
  SMenuReminders := 'Reminders';
  SPomodoro := 'Pomodoro';
  SPomoStart := 'Focus time: %d minutes. You can do it!';
  SPomoBreak := 'Break time! Rest for %d minutes.';
  SPomoBack := 'Break is over. A new %d-minute round has started.';
  SPomoWorkLeft := 'Focus: %d min left.';
  SPomoBreakLeft := 'Break: %d min left.';
  SQuietHours := 'Quiet hours';
  SOwnHeading := 'Your own reminders';
  SOwnTextHint := 'What should I remind you of?';
  SOwnOnce := 'Once';
  SOwnDaily := 'Every day';
  SOwnAdd := 'Add';
  SOwnNone := 'No reminders yet.';
  SOwnBadTime := 'Write the time like 15:00.';
  SOwnFull := 'The list is full.';
  SOwnToday := 'Today';
  SOwnTomorrow := 'Tomorrow';
  SMenuSettings := 'Settings';
  SMenuExit := 'Quit';

  SSettingsTitle := 'Chico Settings';
  SSettingsActivity := 'How often it walks';
  SActivityRare := 'Rarely';
  SActivityNormal := 'Normal';
  SActivityOften := 'Often';
  SSettingsOnWindows := 'Climb onto windows';
  SSettingsSize := 'Size';
  SSettingsReminders := 'Show reminders';
  SMinutesFmt := '%d min';
  SSettingsAutostart := 'Start with Windows';
  SClose := 'Close';
  SSettingsUserName := 'Your name';
  SSettingsPetName := 'Character''s name';
  SSettingsLanguage := 'Language';

  SWizardLanguage := 'Which language shall we speak?';
  SWizardCharacter := 'Pick a companion';
  SWizardCharacterHint := 'You can change it later in the settings.';
  SBack := 'Back';
  SNext := 'Next';

  SWelcomeTitle := 'Nice to meet you';
  SWelcomeHelloFmt := 'Hello! I''m %s.';
  SWelcomeAsk := 'What should I call you?';
  SWelcomePetName := 'If you would like to give me another name:';
  SWelcomeStart := 'Let''s go';
  SNiceToMeetYou := 'Nice to meet you, {name}!';
  SNiceToMeetYouNoName := 'Nice to meet you!';

  SGreetingMorning := 'Good morning {name}!';
  SGreetingAfternoon := 'Good afternoon {name}!';
  SGreetingEvening := 'Good evening {name}!';

  SSettingsAI := 'AI';
  SSettingsBehavior := 'Behavior';
  SCategoryAll := 'All';
  SCategoryOther := 'Other';
  SSearchHint := 'Search: name, category or trait';
  SSearchNone := 'No character matches the search.';

  SSettingsUpdateAuto := 'Check for updates automatically';
  SUpdateVersionFmt := 'Version %s';
  SUpdateCheck := 'Check now';
  SUpdateChecking := 'Checking...';
  SUpdateNoneFmt := 'Version %s is up to date.';
  SUpdateFailed := 'Could not check. Look at your connection.';
  SUpdateFoundFmt := 'A new version is ready: %s';
  SUpdateInstall := 'Update';
  SUpdateOpenPage := 'Open the page';
  SUpdateDownloading := 'Downloading...';
  SUpdateDownloadFailed := 'The update could not be downloaded. Try again.';
  SUpdateBubbleFmt := 'There is a new version of me: %s! You can update in the settings.';

  SStoreTitle := 'More characters';
  SStoreLoading := 'Getting the catalog...';
  SStorePick := 'Click to select, double-click to download at once.';
  SStoreShowingFmt := 'Characters are arriving... %d / %d';
  SStoreSelectAll := 'Select all';
  SStoreSelectNone := 'Clear selection';
  SStoreDownload := 'Download';
  SStoreDownloadCountFmt := 'Download (%d)';
  SStoreProgressFmt := 'Downloading %s... (%d / %d)';
  SStoreDoneFmt := '%d characters downloaded.';
  SStoreDoneFailedFmt := '%d characters downloaded, %d failed.';
  SStoreEmpty := 'You already have every character in the catalog.';
  SStoreFailed := 'The catalog could not be reached. Check your connection and try again.';
  SStoreNotConfigured := 'The catalog address is not set yet.';
  SStoreDownloadingFmt := 'Downloading %s...';
  SStoreInstalledFmt := '%s is downloaded.';
  SStoreDownloadFailedFmt := '%s could not be downloaded.';

  SSettingsAIEnabled := 'Let Claude write the lines';
  SSettingsAITest := 'Save and test';
  SAIKeyHint := 'Claude API key';
  SAIKeyStored := 'A key is stored. Type a new one to replace it.';
  SAINoKey := 'No key entered; the character speaks its ready-made lines.';
  SAITesting := 'Testing...';
  SAIOk := 'The connection works. Click the character to chat with it, too.';
  SAIUnauthorized := 'The key was not accepted.';
  SAINoCredit := 'This key''s account has no credit to use.';
  SAIRateLimited := 'Too many requests; try again in a little while.';
  SAINetwork := 'Could not connect.';
  SAIFailed := 'The request failed.';

  SChat := 'Chat';
  SChatTitleFmt := 'Chat with %s';
  SChatHelloFmt := 'Hello, I''m %s! What shall we talk about?';
  SChatHint := 'Write something...';
  SChatSend := 'Send';
  SChatNote := 'What you write is sent to Claude; it is not kept on this computer.';
  SChatTypingFmt := '%s is thinking...';
  SChatNoKey := 'No Claude API key found; you can enter one in the settings.';
  SChatRefused := 'I cannot talk about that; ask me something else.';

  SNewCharacterFmt := 'A new friend arrived: %s';
  SImportFailedFmt := 'I could not turn the drawing in "%s" into a character.';

  SReminderClock := 'It is {time}.';
  SReminderBreak := 'You have been at the screen for {minutes} minutes, {name}. A short break would do you good.';
  SReminderWater := 'Remember to drink a glass of water, {name}.';

  SPersonalLine1 := 'Hello {name}!';
  SPersonalLine2 := 'Hi {name}, I''m {pet}.';
  SPersonalLine3 := 'How are you today, {name}?';
  SPersonalLine4 := 'Glad you are here, {name}.';

  SGenericLine1 := 'Hello, I''m {pet}!';
  SGenericLine2 := 'Just wandering around here.';
  SGenericLine3 := 'It is a nice day today.';

  SNoCharacters := 'No usable character was found.';
  SCharacterFailedFmt := 'The character "%s" could not be loaded:'#13#10'%s';
end;

procedure SetLanguage(ALanguage: TLanguage);
begin
  FLanguage := ALanguage;
  if ALanguage = lgEnglish then
    UseEnglish
  else
    UseTurkish;
end;

initialization
  SetLanguage(lgTurkish);

end.
