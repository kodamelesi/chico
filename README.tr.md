# Chico

[English](README.md) · **Türkçe**

Windows için bir masaüstü arkadaşı: görev çubuğunun üstünde yürüyen, oturan, uyuklayan ve ara ara size bir şeyler söyleyen küçük bir karakter.

![Karakterler](media/characters.png)

## Neler yapar

- **Görev çubuğunda yaşar.** Yürür, oturur, uyur; ara sıra açık pencerelerin üstüne zıplar (ayarlardan kapatılabilir); fareyle tutulup bırakılabilir ve bir uygulama tam ekran olunca aradan çekilir.
- **53 karakter**, beş kategoride (hayvanlar, meslekler, fantastik, nesneler, maceracılar). Ada, kategoriye ya da bir özelliğe göre aranabilir; yenileri uygulamanın içinden indirilebilir.
- **Konuşur.** Her karakterin kendine ait 200 repliği vardır: sabaha, gece geç saate, hafta sonuna ve uzun çalışmaya özel olanlar dahil. Size adınızla seslenebilir, karaktere de istediğiniz adı verebilirsiniz.
- **Hatırlatır.** İsterseniz su içmeyi ve mola vermeyi hatırlatır.
- **Siz dinlenince o da dinlenir.** Klavye ve fare bir dakika boyunca kullanılmazsa durur, döndüğünüzde devam eder.
- **Kendini günceller.** Yeni sürümleri bu deponun yayınlarından alır; denetim kapatılabilir.
- **İki dillidir.** Arayüz Türkçe ve İngilizcedir; başta Windows'un dilini izler, ayarlardan değiştirilir. Her karakterin iki dilde de 200 hazır repliği vardır.
- **Hafiftir.** Tek bir çalıştırılabilir dosya, kurulacak ek bir şey yok, yaklaşık 40 MB bellek.

<img src="media/settings.png" alt="Ayarlar penceresi" width="380">

## Kurulum

[Releases](https://github.com/kodamelesi/chico/releases) sayfasından `ChicoSetup-x.y.z.exe` dosyasını indirip çalıştırın. Yalnızca geçerli kullanıcı için kurulur, yönetici hakkı istemez. Paket küçük kalsın diye sekiz karakterle gelir; kalanlar ayarlardaki **Daha fazla karakter** düğmesinden tek tıkla indirilir. Kurulum dosyası imzalı olmadığı için Windows SmartScreen ilk seferde onay isteyebilir.

64 bit Windows 10 ya da 11 gerekir.

## Claude ile yeni replikler (isteğe bağlı)

Kendi Anthropic API anahtarınızı girerseniz karakter arka planda yeni replikler ister ve önce onları söyler. Bu özellik varsayılan olarak kapalıdır; hazır replikler onsuz da çalışır.

- Anahtar Windows hesabınıza özel olarak şifrelenmiş saklanır (DPAPI), düz metin olarak tutulmaz.
- Adınız gönderilmez: repliklerde bir yer tutucu bulunur ve bilgisayarınızda doldurulur.
- Replikler için günde en çok beş istek yapılır.

Anahtar kayıtlıyken karaktere tıkladığınızda açılan panelde bir de **Sohbet et** düğmesi bulunur. Yazdıklarınız, karakterin adı ve kişiliğiyle birlikte Claude'a gönderilir. Chico adınızı eklemez, sohbeti diske yazmaz. Her mesaj bir istektir ve API hesabınızdan ücretlendirilir; günlük sınır yoktur.

## Gizlilik

Chico yalnızca şunlar için ağa çıkar: günde bir kez GitHub'da güncelleme denetimi, açtığınızda karakter kataloğu ve replikler ya da sohbet için kullanırsanız Claude API'si. Hiçbir veri toplamaz.

## Derleme

Delphi 13 (RAD Studio 37) ve `PATH` üzerinde Win64 derleyicisi gerekir.

```powershell
.\build.ps1
```

Çalıştırılabilir dosya `bin\Chico.exe` olarak yazılır. `Chico.dproj` projeyi IDE'de açar. Kurulum paketi için `installer\Chico.iss` dosyasını [Inno Setup 6](https://jrsoftware.org/isinfo.php) ile derleyin.

Sürüm yayımlarken etiketi `vX.Y.Z` biçiminde verin ve sürüm numarasını hem `installer\Chico.iss` hem `src\Chico.App.Updater.pas` içinde değiştirin.

## Karakter eklemek

Bir karakter, içinde bir kare sayfası (`sheet.png`) ve bir tanım dosyası (`pet.ini`) bulunan bir klasördür. `assets\characters` içine bırakılan klasör, uygulama çalışırken kendiliğinden tanınır. Dosya biçimi, indirme kataloğu ve replik paketleri [assets/characters/README.md](assets/characters/README.md) içinde anlatılır.

Karakterinizi herkesle paylaşmak için [CONTRIBUTING.tr.md](CONTRIBUTING.tr.md) dosyasını izleyin; içinde bir şablon ve çalışmanızı denetleyen bir betik var.

## Lisans

[MIT](LICENSE)
