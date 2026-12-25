# Karakter paketleri

Bu klasördeki her alt klasör bir karakterdir. Klasör adı karakterin kimliğidir; içinde bir sprite sheet ve bir `pet.ini` bulunur. Yeni karakter eklemek için klasörü buraya koyup uygulamayı yeniden başlatmak yeterlidir.

Geçersiz bir paket atlanır, diğer karakterler çalışmaya devam eder. Bir karakteri denetlemek için: `powershell -File tools\check-character.ps1 <klasör adı>`.

Karakterinizi bu depoya göndermek istiyorsanız adım adım anlatım [CONTRIBUTING.tr.md](../../CONTRIBUTING.tr.md) dosyasındadır.

## Sprite sheet

Eşit boyutlu karelerden oluşan bir PNG ızgarasıdır. Her satır bir animasyondur, kareler soldan sağa sıralanır. Arka plan şeffaf olmalıdır.

## pet.ini

UTF-8 olarak kaydedilir. Ondalık ayırıcı her zaman noktadır. Notlar `;` ile başlayan ayrı bir satıra yazılır; değerin arkasına yazılan not değerin parçası olur.

```ini
[pet]
; menüde görünen ad
name=Kedi
; varsayılan: sheet.png (katalogdaki karakterlerde hep bu olmalı)
sheet=sheet.png
; zorunlu: bir karenin genişliği ve yüksekliği (piksel)
frameWidth=96
frameHeight=96
; çizimin baktığı yön: right (varsayılan) veya left
facing=right
; %100 boyutta ekranda saniyede piksel, varsayılan 60
walkSpeed=70
; karenin altında, ayakların altında kalan boş satır sayısı
footOffset=6
; bu karaktere özel ek ölçek
scale=1
; 1 ise ölçeklerken yumuşatma yapılmaz
pixelArt=0

[animations]
; ad = satır, kare sayısı, saniyedeki kare
; idle ve walk zorunludur; diğerleri yoksa idle oynar
idle=0,4,3
walk=1,6,10
sit=2,2,1.5
sleep=3,2,1
drag=4,2,6
fall=5,2,8

[lines]
; fare üzerine gelince söylenen replikler; anahtar adları önemsizdir
1=Miyav!

[reminders]
; isteğe bağlı: hatırlatmaların bu karaktere özel söylenişi
clock=Saat {time} olmuş, miyav.
break={minutes} dakikadır çalışıyorsun.
water=Bir yudum su iç.
```

`{time}` o anki saatle, `{minutes}` son moladan beri geçen dakikayla değiştirilir.

## Büyük boyutlarda netlik

Kareler ekranda %100 boyutta çizildikleri piksel sayısıyla gösterilir; %150 ve %200 boyutta ya da yüksek ölçekli ekranlarda büyütülür. Net kalması için sheet'i daha büyük çizip `scale` ile küçültün: örneğin 192 piksellik kareler ve `scale=0.5`.

## Tek çizimle karakter eklemek

Yeni bir klasör açıp içine yalnızca `sheet1.png` koymak yeterlidir; uygulama klasörü birkaç saniyede bir yoklar, çizimi kendisi `sheet.png` olarak paketler, `pet.ini` yoksa bir tane yazar ve karakter yeniden başlatmadan panelde belirir. Sonradan `sheet1.png` değiştirilirse yeniden paketlenir.

`sheet1.png` 6 sütun × 3 satırda 18 çizim içermelidir (tam ızgaraya oturması gerekmez, çizimler birbirine değmemelidir):

| Satır | Çizimler |
|---|---|
| 1 | idle ×4, sit ×2 |
| 2 | walk ×6 |
| 3 | sleep ×2, drag ×2, fall ×2 |

Üretilen `pet.ini` içinde ad klasör adından gelir ve replik yoktur; ikisini de dosyadan değiştirebilirsiniz. Repliklerde `{name}` kullanıcının adı, `{pet}` karakterin adıyla doldurulur.

## İndirilebilir karakter kataloğu

Ayarlar penceresindeki "Daha fazla karakter" düğmesi, bu klasördeki `index.json` dosyasını okur ve bilgisayarda olmayan karakterleri listeler. Seçilen karakter `%APPDATA%\Chico\characters` altına iner; uygulama onu kendiliğinden tanır.

Karakter ekledikten ya da değiştirdikten sonra kataloğu yeniden üretin:

```
powershell -File tools\make-store-index.ps1
```

Betik her karakter klasörüne `thumb.png` yazar ve `index.json` içine dosyaların SHA-256 özetlerini koyar. Uygulama, özeti tutmayan dosyayı kurmaz. Klasör adı yalnızca küçük harf, rakam, `-` ve `_` içerebilir.

Kataloğun adresi `src\Chico.Characters.Store.pas` içindeki `DefaultStoreIndex` sabitidir. Denemek için `%APPDATA%\Chico\settings.ini` dosyasına `[store]` bölümü altında `index=<index.json yolu ya da https adresi>` yazılabilir.

## Kategoriler

`pet.ini` dosyasının `[pet]` bölümüne `category=Hayvanlar` gibi bir satır yazılırsa karakter o kategoride listelenir. Kategori adı yazıldığı gibi gösterilir; yeni bir ad yazmak yeni bir kategori açar. Satırı olmayan karakterler "Diğer" altında görünür. Kategoriyi değiştirdikten sonra kataloğu yeniden üretin.

## Arama

Karakter listesindeki arama kutusu adı, kategoriyi, `[personality]` tanımını ve `[pet]` bölümündeki `tags=` satırını tarar. `tags=ejderha, ateş, kanatlı` gibi virgülle ayrılmış kelimeler yazarak karakterin hangi aramalarda çıkacağını belirleyebilirsiniz. Büyük-küçük harf ve Türkçe harfler önemsizdir: "kopek" yazınca "Köpek" bulunur.

## İkinci dil (İngilizce)

Uygulama İngilizce kullanılırken karakterin adı, kategorisi ve etiketleri `[pet]` bölümündeki `name.en=`, `category.en=` ve `tags.en=` satırlarından, replikleri `[lines.en]`, hatırlatmaları `[reminders.en]` bölümünden okunur. Bunlar yoksa asıl metinler gösterilir. Hazır replik paketinin İngilizcesi `lines.en.json` dosyasıdır (`MakeLinePacks` komutuna sayıdan sonra `en` yazılarak üretilir). Toplu yazım için `tools\character-texts.en.json` ve `tools\apply-character-texts.ps1 -Language en` kullanılır.

## Hazır replik paketi (lines.json)

Karakter klasöründeki `lines.json`, Claude ile önceden üretilmiş replikleri tutar; uygulama bunları API anahtarı olmadan kullanır. Her satır bir etiket (`any`, `morning`, `afternoon`, `evening`, `night`, `weekend`, `longwork`, `break`, `water`) ve bir metinden oluşur. Dosyayı `tools\MakeLinePacks.dpr` üretir:

```
dcc64 -B -Q -Ebin -NUdcu\tools -Usrc tools\MakeLinePacks.dpr
bin\MakeLinePacks.exe assets\characters 200 [karakter ...]
```

Yeterli repliği olan karakter atlanır. Her istek ücretlidir (50 replik yaklaşık 5 sent). Ardından `tools\make-store-index.ps1` çalıştırılmalıdır; dosya kataloğa üçüncü dosya olarak girer.
