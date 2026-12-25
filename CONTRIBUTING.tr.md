# Karakter göndermek

[English](CONTRIBUTING.md) · **Türkçe**

Chico için bir karakter çizdiniz ve başkaları da kullansın mı istiyorsunuz? Pull request olarak gönderin. Birleştirildiğinde, uygulamanın yeni sürümü beklenmeden herkesin ayarlarındaki **Daha fazla karakter** listesinde görünür.

Windows ve Git yeterlidir. Delphi gerekmez: buradaki hiçbir adım uygulamayı derlemez.

## İyi bir karakter

- **Paylaşma hakkı sizdedir.** Depo [MIT lisanslıdır](LICENSE), karakteriniz de öyle olacaktır. Film, oyun ya da marka karakterlerini ve hakkı size ait olmayan çizimleri göndermeyin.
- **Herkese uygundur.** Chico iş bilgisayarlarında da çalışır: çizimde ve repliklerde şiddet, cinsellik, nefret ya da siyaset olmamalıdır.
- **Küçükken de anlaşılır.** Karakter ekranda yaklaşık 100 piksel yüksekliğindedir. Net biçimler ve belirgin bir dış çizgi, ince ayrıntıdan iyi sonuç verir.

## 1. Klasörü açın

Depoyu fork'layın, kendi kopyanızı klonlayın ve bir dal açın. Sonra karakter için bir klasör oluşturun. Klasör adı karakterin kalıcı kimliğidir; yalnızca küçük İngilizce harf, rakam, `-` ve `_` içerebilir:

```powershell
mkdir assets\characters\karakterim
```

```powershell
copy templates\character\pet.ini assets\characters\karakterim\
```

## 2. Çizin

Şeffaf tek bir PNG üzerine 6 sütun × 3 satır halinde 18 çizim yapın ve klasöre `sheet1.png` adıyla kaydedin:

| Satır | Çizimler |
|---|---|
| 1 | idle (durma) ×4, sit (oturma) ×2 |
| 2 | walk (yürüme) ×6 |
| 3 | sleep (uyuma) ×2, drag (fareyle tutulma) ×2, fall (düşme) ×2 |

[`templates/character/sheet1-guide.png`](templates/character/sheet1-guide.png) yerleşimi uygun bir boyutta (1800 × 900) gösterir. Alt katman olarak kullanın ve kaydetmeden önce gizleyin.

- Karakter **sağa** bakar. Sola yürürken uygulama çizimi kendisi aynalar.
- Çizimler birbirine değmemelidir. Izgaraya tam oturmaları gerekmez; hepsi sizin yerinize aynı çizgiye hizalanır.
- Her çizimin eni ve boyu 310 pikselin altında olmalıdır.
- Arka plan beyaz değil, gerçekten şeffaf olmalıdır.

Sonra bunu uygulamanın okuduğu kare sayfasına (`sheet.png`) dönüştürün:

```powershell
powershell -ExecutionPolicy Bypass -File tools\pack-sheets.ps1
```

`sheet1.png` bilgisayarınızda kalır, Git onu yok sayar. `sheet.png` dosyasını başka kare boyutu ya da kare sayısıyla kendiniz hazırlamak isterseniz biçimi [assets/characters/README.md](assets/characters/README.md) içinde anlatılır.

## 3. Tanımlayın

Klasördeki `pet.ini` dosyasını açıp her `TODO` yerine kendi metninizi yazın: ad, kategori, arama kelimeleri, altı replik, üç hatırlatma ve karakterin kişiliğini anlatan bir iki cümle.

- **Replikler** en çok 90 karakterdir, 80'in altı daha iyidir. Emoji kullanmayın; konuşma balonu çizemez.
- **Yer tutucular** replik gösterilirken doldurulur: `{name}` kullanıcının adı, `{pet}` karakterin adı, `{time}` saat, `{minutes}` son moladan beri geçen dakikadır. Kullanıcı adını vermemiş olabilir; bu yüzden repliğe `{name}` ile başlamayın.
- **İki dil.** Düz satırlar Türkçe, `.en` ile bitenler İngilizcedir. Yalnızca birini biliyorsanız diğerinin `TODO` satırlarını silin ve bunu pull request'te belirtin. Yalnızca `name` boş kalamaz.
- Notlar `;` ile başlayan ayrı bir satıra yazılır. Değerin arkasına yazılan not, değerin parçası olur.

Çok sayıda hazır replik içeren `lines.json` ve `lines.en.json` dosyaları isteğe bağlıdır.

## 4. Denetleyin

```powershell
powershell -ExecutionPolicy Bypass -File tools\check-character.ps1 karakterim
```

`ERROR` satırları düzeltilmelidir. `warning` satırlarına göz atın; bilerek öyle yaptıysanız bırakın.

Sonra hareket ederken görün. Chico kuruluysa iki dosyayı `%APPDATA%\Chico\characters` altında aynı adlı bir klasöre kopyalayın. Karakter birkaç saniye içinde ayarlarda belirir:

```powershell
robocopy assets\characters\karakterim "$env:APPDATA\Chico\characters\karakterim" pet.ini sheet.png
```

İki yöne yürümesini, oturmasını ve uyumasını izleyin, fareyle tutup bırakın, bir de %200 boyutta deneyin.

## 5. Gönderin

Yalnızca karakterinizin klasörünü `pet.ini` ve `sheet.png` ile (hazırladıysanız replik paketleriyle) commit edin ve pull request açın. Her pull request'te tek karakter olması incelemeyi kolaylaştırır. Ekran görüntüsü ya da kısa bir kayıt da işe yarar.

`thumb.png` ve `index.json` dosyalarını eklemeyin. Pull request'ler birbiriyle çakışmasın diye bunlar birleştirmeden sonra üretilir.

## Depo sahibi için

Bir karakteri birleştirdikten sonra:

1. `tools\check-character.ps1 <kimlik>` betiğini bir kez daha çalıştırın.
2. Eksik dili tamamlayın, isterseniz replik paketlerini üretin (`tools\MakeLinePacks.dpr`; ücretlidir).
3. `tools\make-store-index.ps1` ile `thumb.png` ve `index.json` dosyalarını üretin. Bunu her zaman en sona bırakın: katalog her dosyanın özetini tutar ve uygulama özeti tutmayan dosyayı kurmaz.
4. Commit edip gönderin. Katalog varsayılan daldan okunduğu için karakter o andan itibaren indirilebilir.
