# Mimari

[Türkçe README](../README.tr.md) · [English](architecture.md)

Qt Quick arayüzü ile Rust motoru birlikte dağıtılır. Arayüzün yanındaki motor her çağrıda standart girdi ve çıktı üzerinden bir isteği işler. Pencere kapalıyken işletim sistemi motoru doğrudan çağırabilir.

## Modüller

| Dizin | Sorumluluk |
| --- | --- |
| `desktop/ui/shell`, `components`, `style` | Gezinme, ortak kontroller ve tema renkleri |
| `desktop/ui/features` | Lamba, rutin, cihaz ve ayar ekranları ile görünüm modelleri |
| `desktop/src/app` | Uygulama ömrü, çeviriler, sistem tepsisi ve yerel tercihler |
| `desktop/src/models` | Lamba komut sırası ve bekleyen değişikliklerin önizlemesi |
| `desktop/src/engine_client` | İstek başına eşzamansız QProcess, sonuç ve zaman aşımı |
| `engine/src/ipc.rs` | İşlem seçimi ve parametre doğrulama |
| `engine/src/lighting` | Protokol, kısa bağlantılar, yazma onayı ve geri okuma |
| `engine/src/routines` | Doğrulama, planlama, çakışmalar, çalıştırma ve sonuçlar |
| `engine/src/calendar` | Arama, güneş olayları, takvim servisleri ve önbellek |
| `engine/src/platform` | WinRT, btleplug, Windows görevleri, systemd ve launchd |
| `engine/platform/windows` | Derleme sırasında gömülen Görev Zamanlayıcı betikleri |

## Etkileşimli komutlar

QML, lamba denetleyicisini çağırır. Denetleyici önizlemeyi hemen günceller. Durum okuma ve yazma işlemlerini sıraya alarak her kontrol grubu için son değeri tutar. Lamba bir komutu reddederse yalnızca reddedilen değişikliği önizlemeden çıkarır. Rust, komutu uygulamadan önce seçili cihazı tekrar kontrol eder.

Bir sahne parlaklığı ve renk modunu tek bağlantıda uygular. Efekt rutini de açma ve efekt komutlarını aynı bağlantıda gönderir. Yazmalarda yanıt istenir. Onay kaybolursa sabit bir ayar durum sorgusuyla kontrol edilebilir. Süreli geçiş bu nedenle tekrar başlatılmaz. Motor boşta Bluetooth bağlantısı tutmaz.

## Bir rutinin yaşam döngüsü

1. Rust günleri, ışık eylemini ve kapanışı doğrular. Önizleme ile zamanlayıcı aynı takvim ve planlama işlevlerini kullanır. Etkin rutinlerin bir haftalık bilinen açılışları karşılaştırılır. Bir rutinin bitişi diğerinin başlangıcına denk gelebilir.
2. Windows, görevi kaydeden çalıştırılabilir dosyayı kullanır. Görevin eksik olması, beklenmeyen bir hedefe veya başka kuruluma işaret etmesi bildirilir. Linux ve macOS kullanıcı düzeyinde düzenli denetim yapar.
3. Linux ve macOS’ta motor kısa süreli dosya kilidiyle zamanı gelen işleri üstlenir. Takvimleri yenilemeden önce Bluetooth komutlarını iletir. Kaydetmeden önce durumun değişmediğini kontrol eder. Belirsiz bir yazma sonucunun kademeli geçişi yeniden başlatmasını önlemek için başarısız deneme de kaydedilir.
4. Sonuçlar kullanıcı profilinde saklanır. Başarılı açılış sıradaki otomatik kapanışın sahibidir. Kapanışta sahiplik, cihaz, sonuç ve zaman aralığı kontrol edilir. Daha yeni, onaylanmış rutin önceliklidir. Linux ve macOS’ta elle kapatma seçimi bekleyen kapanışı iptal eder. Windows’ta ayrı bir kapanış görevi vardır ve planlı kapanış yoksa devre dışıdır.
5. Yeni Windows görevleri rutin kimliğini çalıştırma sırasında taşır. Eski görevlerde sonuç bilgisi olmayabilir. Uygulamayı açmak kayıtlı görevleri yeniden yazmaz. Bir rutini değiştirmeden önce bağlı olduğu kurulumu kontrol et. Devre dışı bırakma ve silme ayrı işlemlerdir.

## Veri ve ağ

Qt, dili, temayı, konumu, namaz vakti tercihini, son cihazları ve sahneleri saklar. Rust cihaz seçimini, denemeleri, zamanlama verilerini, tanılama kayıtlarını ve takvim önbelleğini kullanıcı profilinde tutar. [Kullanım kılavuzu](guide.tr.md) dışa aktarılan alanları ve hangi servise hangi verinin gönderildiğini açıklar. Cihaz kimliklerini ve tam görev yollarını ekran etiketlerine veya genel test verilerine koyma.
