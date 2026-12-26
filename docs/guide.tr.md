# Kullanım kılavuzu

[Türkçe README](../README.tr.md) · [English](guide.md) · [Sürümler](https://github.com/salihozkara/hue-light-studio/releases)

## Bluetooth

Bluetooth destekli Hue Go’yu bilgisayara yaklaştırıp aç. Bilgisayarın Bluetooth’unu aç ve uygulamanın kullanmasına izin ver. Telefonda mevcut eşleştirmeyi koru.

1. Lamba Hue uygulamasıyla eşleşmişse telefonda **Ayarlar → Sesli asistanlar → Amazon Alexa veya Google Home → Keşfedilebilir yap** yolunu izle. İsimler sürüme göre değişebilir. Keşif penceresi kısa sürdüğü için bilgisayarı hazır tut.
2. **Cihazlar** sayfasında **Yakındakileri tara** düğmesine bas. Listeden lambanı adıyla seçip **Eşleştir** düğmesine bas. İşletim sisteminin onay penceresini kabul et. Bilgisayar lambayı zaten tanıyorsa **Bağlan** seçeneğini kullan. Linux’ta BlueZ kimlik doğrulaması isterse sistemin Bluetooth ayarlarından eşleştir.
3. Lamba durumunu yenile ve parlaklığı biraz değiştir. İşlem tamamlanınca telefondan tekrar değiştir. Bilgisayarda yenile düğmesine basıp yeni değeri kontrol et.

**Bağlı görünüyor ama yanıt vermiyor mu?** Bağlantı kurulmuş olsa bile lamba komutu reddedebilir. `0x05` gibi bir kimlik doğrulama hatasında eşleştirmeyi kontrol et. Başka bir uygulama lambayla konuşuyorsa işlemin bitmesini bekle. Yaklaş, keşif penceresini tekrar aç ve yeniden dene. Telefon hâlâ yanıt almıyorsa uygun bir anda Bluetooth’unu kapatıp açabilirsin. Bu işlem diğer Bluetooth cihazlarını da geçici olarak ayırır. Eşleştirmeleri silme veya lambayı sıfırlama. İki uygulamanın aynı anda bağlanması garanti edilmez.

## Kontroller ve ayarlar

- Parlaklığı ve bir renk, beyaz sıcaklığı veya efekt seçimini adlandırıp 12 sahneye kadar kaydedebilirsin. Sahne tek bir Bluetooth bağlantısında uygulanır.
- **Cihazlar** sayfasında seçtiğin lamba hem kontrollerin hem rutinlerin hedefidir. Listeden kaldırmak sistem eşleştirmesini silmez.
- **Ayarlar** bölümünde açık, koyu veya sistem temasını seçebilirsin. JSON dışa aktarma dosyası tema, sahneler, varsayılan konum ve namaz vakti tercihini içerir. Cihaz kimlikleri, eşleştirmeler ve rutinler kapsam dışıdır.
- Sistem tepsisi destekleniyorsa hızlı güç kontrollerini kullanabilir ve simgeye tıklayarak pencereye dönebilirsin. Pencereyi kapatmak uygulamadan çıkar.

Sol menünün altından dili değiştir. Seçim bilgisayarda saklanır. Dokuz arayüz dili çevrimdışı kullanılabilir. Arapçada düzen sağdan sola döner ve saat alanları Arapça rakamları destekler. Dil seçimi rutinleri, konumu ve saat dilimini değiştirmez.

## Rutinler

İlk kurulumda sabit saat, gün doğumu ve gün batımı seçenekleri görünür. **Ayarlar** bölümünden namaz vakitlerini etkinleştirince düzenleyicide vakit seçebilirsin. Bu ayarı kapatsan da mevcut namaz vakti rutinlerini düzenleyebilirsin.

Varsayılan konum yeni rutinler için geçerlidir. Her rutinde farklı şehir veya ilçe seçebilirsin. Türkiye ilçeleri ve GeoNames şehir kataloğunda arama çevrimdışı çalışır. Sabit saat konum gerektirmez.

**Sabah örneği.** Başlangıç saatini ve günleri seç. Kademeli aydınlatmayı seçip süreyi dakika olarak gir. Işığın ne zaman kapanacağını aynı rutinde ayarla.

**Akşam örneği.** Gün batımını seçip konumu belirle. Kapanış için saat seçeneğiyle örneğin 23.00’ü ayarla. Diğer rutinler olduğu gibi kalır.

Sıradaki açılışı atlayabilir veya vakti gelmeden atlamayı geri alabilirsin. Kaydetmeden önce **Önümüzdeki 7 gün** görünümünde gece yarısını aşan kapanışlar dâhil çakışmaları kontrol et. Elle kapatılan rutinlerde bitiş tahmini yoktur. Önizleme lambaya bağlanmadan hesaplanır.

Ana ekran sıradaki açılışı veya kapanışı gösterir. Kademeli geçişte başlangıç seviyesi ve geçiş komutu onaylanınca uygulama bağlantıyı bırakır. Geçişi lamba tamamlar. Son deneme bilgisi fiziksel ışık ölçümü içermez.

| Platform | Bluetooth | Pencere kapalıyken çalıştıran hizmet |
| --- | --- | --- |
| Windows 11 | WinRT GATT | Windows Görev Zamanlayıcı |
| macOS | btleplug ve CoreBluetooth | Kullanıcının launchd aracısı |
| Linux | btleplug ve BlueZ | Kullanıcının systemd zamanlayıcısı |

Bilgisayar açık ve uyanık, oturum etkin, lamba menzilde olmalı. Uygulamanın kurulu olduğu dizini değiştirme. Linux ve macOS kısa bir kesintiden sonra üç dakikaya kadar gecikmiş olayları denetler.

## Takvimler ve gizlilik

Doğrudan kontrol, konum arama, sabit saat ve gün doğumu yerel çalışır. Cihaz seçimi, ayarlar, günlükler ve önbellek kullanıcı profilinde tutulur. Dışa aktarılan ayarlar konum içerebilir. Günlükleri ve ayar dosyalarını paylaşmadan önce incele.

| Tetikleyici | Kaynak ve paylaşılan bilgiler |
| --- | --- |
| Gün batımı | Yedi günlük tahmin için koordinatlar [Open-Meteo](https://open-meteo.com/) servisine gönderilir. [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) kapsamındaki zamanlar bilgisayarın saat dilimine çevrilir. Eksik tarihler yerel hesaplanır. |
| Türkiye’de namaz vakti | [Diyanet](https://namazvakitleri.diyanet.gov.tr/) takvimi ilçe kimliğiyle alınır. Sabah namazı tetikleyicisi Ramazan’da imsak, diğer günlerde takvimdeki güneş saatinden bir saat öncesini kullanır. |
| Diğer ülkelerde namaz vakti | [AlAdhan](https://aladhan.com/) seçilen şehrin koordinatlarını, hesaplama yöntemini, ikindi tercihini ve ayı alır. Sabah için sağlayıcının Fajr saati kullanılır. |

Vakitler bilgisayarın saat dilimine dönüştürülür. Önbellekte bulunmayan takvimi almak için internet gerekir. Önizlemeyi yerel takviminle karşılaştır. Open-Meteo’nun ücretsiz hizmeti kişisel ev otomasyonunu kapsar. Ticari kullanımdan önce [hizmet koşullarına](https://open-meteo.com/en/terms) bak.

## Güncelleme

Uygulamayı kapat ve zamanlanmış bir eylemin çalışmadığı bir anı seç. Windows’ta `Get-FileHash .\Hue-Light-Studio-Windows-x64-Setup.exe -Algorithm SHA256`, macOS’ta `shasum -a 256`, Linux’ta `sha256sum` ile dosya özetini hesapla. Aynı sürümdeki `SHA256SUMS.txt` ile karşılaştır.

Yeni bir kurulum var olan görevleri kendiliğinden taşımaz. Windows’ta **Rutinler** başka bir kuruluma işaret ediyorsa onu yerinde bırak. Yeni kurulumdan çalıştırmak istediğin rutinin günlerini ve ışık ayarını kontrol edip önizle, sonra tekrar kaydet. Windows kurucusunu **Ayarlar → Uygulamalar → Yüklü uygulamalar** bölümünden kaldırabilirsin. Bu işlem tercihleri ve eşleştirmeleri korur.

### Windows ZIP paketi ve geri alma

Windows ZIP paketini ve `install-windows.ps1` betiğini aynı sürümden indir. İndirme dizininden çalıştır. Bu iş için ayrı bir hedef dizin seç ve sonraki güncellemelerde aynı dizini kullan.

```powershell
./install-windows.ps1 -Package ./Hue-Light-Studio-Windows-x64.zip -Destination "$env:LOCALAPPDATA/Programs/HueLightStudioManaged"
```

Betik uygulamayı geçici bir profille sınar, önceki paketi saklar ve adını yazdırır. Dönen `current` dizinindeki programı aç. Geri almak için `-Package` yerine `-Restore` ile saklanan paketin adını ver. [Mimari belgesinde](architecture.tr.md) görev sahipliği ve kapanış ayrıntılarını bulabilirsin.
