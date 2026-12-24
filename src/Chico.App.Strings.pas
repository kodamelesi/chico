unit Chico.App.Strings;

// This file is UTF-8 with a byte order mark; keep the mark, or the compiler
// reads the Turkish letters below as ANSI. build.ps1 restores it if lost.

interface

resourcestring
  SAppName = 'Chico';

  SMenuCharacter = 'Karakter';
  SMenuPause = 'Duraklat';
  SMenuReminders = 'Hatırlatmalar';
  SMenuSettings = 'Ayarlar';
  SMenuExit = 'Çıkış';

  SSettingsTitle = 'Chico Ayarları';
  SSettingsActivity = 'Yürüme sıklığı';
  SActivityRare = 'Seyrek';
  SActivityNormal = 'Normal';
  SActivityOften = 'Sık';
  SSettingsSize = 'Boyut';
  SSettingsReminders = 'Hatırlatmaları göster';
  SMinutesFmt = '%d dk';
  SSettingsAutostart = 'Windows açılınca başlat';
  SClose = 'Kapat';
  SSettingsNames = 'Adlar';
  SSettingsUserName = 'Senin adın';
  SSettingsPetName = 'Karakterin adı';

  SWelcomeTitle = 'Tanışalım';
  SWelcomeHelloFmt = 'Merhaba! Ben %s.';
  SWelcomeAsk = 'Sana nasıl sesleneyim?';
  SWelcomePetName = 'Bana başka bir ad vermek istersen:';
  SWelcomeStart = 'Başlayalım';
  SNiceToMeetYou = 'Tanıştığımıza sevindim, {name}!';
  SNiceToMeetYouNoName = 'Tanıştığımıza sevindim!';

  SGreetingMorning = 'Günaydın {name}!';
  SGreetingAfternoon = 'İyi günler {name}!';
  SGreetingEvening = 'İyi akşamlar {name}!';

  SSettingsAI = 'Yapay zekâ';
  SSettingsBehavior = 'Davranış';
  SCategoryAll = 'Tümü';

  SSettingsUpdateAuto = 'Güncellemeleri otomatik denetle';
  SUpdateVersionFmt = 'Sürüm %s';
  SUpdateCheck = 'Şimdi denetle';
  SUpdateChecking = 'Denetleniyor...';
  SUpdateNoneFmt = 'Sürüm %s güncel.';
  SUpdateFailed = 'Denetlenemedi. Bağlantını kontrol et.';
  SUpdateFoundFmt = 'Yeni sürüm hazır: %s';
  SUpdateInstall = 'Güncelle';
  SUpdateOpenPage = 'Sayfayı aç';
  SUpdateDownloading = 'İndiriliyor...';
  SUpdateDownloadFailed = 'Güncelleme indirilemedi. Yeniden dene.';
  SUpdateBubbleFmt = 'Yeni sürümüm çıkmış: %s! Ayarlardan güncelleyebilirsin.';

  SSearchHint = 'Karakter ara: ad, kategori ya da özellik';
  SSearchNone = 'Aramaya uyan karakter yok.';
  SCategoryOther = 'Diğer';

  SStoreTitle = 'Daha fazla karakter';
  SStoreLoading = 'Katalog alınıyor...';
  SStorePick = 'İndirmek istediğin karaktere tıkla.';
  SStoreEmpty = 'Katalogdaki bütün karakterler zaten sende var.';
  SStoreFailed = 'Katalog alınamadı. Bağlantını kontrol edip yeniden dene.';
  SStoreNotConfigured = 'Katalog adresi henüz ayarlanmadı.';
  SStoreDownloadingFmt = '%s indiriliyor...';
  SStoreInstalledFmt = '%s indirildi.';
  SStoreDownloadFailedFmt = '%s indirilemedi.';
  SSettingsAIEnabled = 'Replikleri Claude yazsın';
  SSettingsAITest = 'Kaydet ve dene';
  SAIKeyHint = 'Claude API anahtarı';
  SAIKeyStored = 'Kayıtlı bir anahtar var. Değiştirmek için yenisini yazın.';
  SAINoKey = 'Anahtar girilmedi; karakter kendi sabit replikleriyle konuşur.';
  SAITesting = 'Deneniyor...';
  SAIOk = 'Bağlantı çalışıyor.';
  SAIUnauthorized = 'Anahtar kabul edilmedi.';
  SAINoCredit = 'Bu anahtarın hesabında kullanılabilir kredi yok.';
  SAIRateLimited = 'Çok sık istek gönderildi; biraz sonra yeniden deneyin.';
  SAINetwork = 'Bağlantı kurulamadı.';
  SAIFailed = 'İstek başarısız oldu.';

  SNewCharacterFmt ='Yeni arkadaş geldi: %s';
  SImportFailedFmt = '"%s" klasöründeki çizimi karaktere çeviremedim.';

  // Default wording of the reminders. A character pack may replace any of
  // them in its pet.ini. {time} and {minutes} are filled in when shown;
  // {name} is the user's name and {pet} the character's. Where the user
  // gave no name, {name} and the comma or space before it are left out.
  SReminderClock = 'Saat {time}.';
  SReminderBreak = '{minutes} dakikadır ekran başındasın {name}. Kısa bir mola iyi gelir.';
  SReminderWater = 'Bir bardak su içmeyi unutma {name}.';

  // Said now and then by every character once it knows the user's name.
  SPersonalLine1 = 'Merhaba {name}!';
  SPersonalLine2 = 'Selam {name}, ben {pet}.';
  SPersonalLine3 = 'Bugün nasılsın {name}?';
  SPersonalLine4 = 'İyi ki buradasın {name}.';

  // Said by a character whose pack has no lines of its own.
  SGenericLine1 = 'Merhaba, ben {pet}!';
  SGenericLine2 = 'Buralarda dolaşıyorum.';
  SGenericLine3 = 'Bugün güzel bir gün.';

  SNoCharacters = 'Kullanılabilir karakter bulunamadı.';
  SCharacterFailedFmt = '"%s" karakteri yüklenemedi:'#13#10'%s';

implementation

end.
