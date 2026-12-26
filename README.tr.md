# Hue Light Studio

[**English**](README.md) · [İndir](https://github.com/salihozkara/hue-light-studio/releases/latest) · [Kullanım kılavuzu](docs/guide.tr.md) · [Katkıda bulun](CONTRIBUTING.tr.md)

Bluetooth destekli Philips Hue Go’nu bilgisayarından kontrol et. Rengi değiştir, sevdiğin bir ışığı sahne olarak kaydet veya sabah yavaşça aydınlanan bir odaya uyan. Lamba kontrolü internet, Hue Bridge ve bulut hesabı gerektirmez. Uygulama her komut için kısa bir Bluetooth bağlantısı kurar ve işlem bitince bağlantıyı bırakır.

![Parlaklık, beyaz sıcaklığı ve renk seçeneklerini gösteren lamba ekranı](docs/overview.tr.png)

## Kurulum

| Platform | İndir | İlk adım |
| --- | --- | --- |
| Windows 11 x64 | [Setup.exe](https://github.com/salihozkara/hue-light-studio/releases/latest/download/Hue-Light-Studio-Windows-x64-Setup.exe) | Kurulumu çalıştır, Başlat menüsünden Hue Light Studio’yu aç. |
| Apple Silicon Mac | [ARM64 disk imajı](https://github.com/salihozkara/hue-light-studio/releases/latest/download/Hue-Light-Studio-macOS-arm64.dmg) | Uygulamayı Uygulamalar klasörüne sürükle ve disk imajını çıkar. |
| Intel Mac | [Intel disk imajı](https://github.com/salihozkara/hue-light-studio/releases/latest/download/Hue-Light-Studio-macOS-x86_64.dmg) | Uygulamayı Uygulamalar klasörüne sürükle ve disk imajını çıkar. |
| Ubuntu 24.04 amd64 | [Debian paketi](https://github.com/salihozkara/hue-light-studio/releases/latest/download/Hue-Light-Studio-Ubuntu-24.04-amd64.deb) | İndirme dizininde `sudo apt install ./Hue-Light-Studio-Ubuntu-24.04-amd64.deb` çalıştır. |

Windows kurucusu imzasızdır. Mac uygulamaları geçici imzalıdır ve Apple noter onayından geçmemiştir. Kurmadan önce [SHA-256 değerini](https://github.com/salihozkara/hue-light-studio/releases/latest/download/SHA256SUMS.txt) kontrol et. Rutinlerin bağlı olduğu eski bir kurulumu kaldırmadan önce [güncelleme kılavuzunu](docs/guide.tr.md#güncelleme) oku.

## Lambayı bağla

1. Lambayı aç ve bilgisayarın Bluetooth’unu etkinleştir.
2. Lamba telefonda Hue’ya bağlıysa Hue uygulamasında **Ayarlar → Sesli asistanlar → Amazon Alexa veya Google Home → Keşfedilebilir yap** yolunu izle. Menü adı sürüme göre değişebilir.
3. **Cihazlar** ekranında yakındaki cihazları tara ve lambanı adıyla seç. İlk bağlantıda **Eşleştir**, daha önce eşleştirdiysen **Bağlan** seçeneğini kullan. İşletim sistemi izin isterse onayla. Linux’ta gerekirse Bluetooth ayarlarından eşleştir.
4. **Lamba** ekranında parlaklığı, rengi, beyaz sıcaklığını ve efektleri ayarla. Önizleme ve uygulama simgesi rengi anında yansıtır. Telefonda yaptığın değişiklikleri görmek için durumu yenile.

Windows lambayı gördüğü hâlde eşleştirme başarısız oluyorsa [Bluetooth adımlarına](docs/guide.tr.md#bluetooth) bak. Telefonun eşleştirmesini koru.

## Rutin seç

- **Sabah yavaşça aydınlan.** Sabit saati veya gün doğumunu seç, çalışacağı günleri ve geçiş süresini belirle. Işığın ne zaman kapanacağını ayarla.
- **Gün batımında odayı aydınlat.** Şehir veya ilçe seç, ışık ayarını ve kapanış saatini belirle. Tek seferlik bir değişiklik için sıradaki açılışı atlayabilirsin.
- **Namaz vaktini kullan.** **Ayarlar** bölümünden namaz vakitlerini etkinleştir. Rutin düzenleyicisinde tetikleyici olarak namaz vaktini, ardından istediğin vakti seç.

Çakışmaları görmek için önümüzdeki yedi günü önizle. Bilgisayar uyanık, oturum açık ve lamba Bluetooth menzilinde olmalı. [Kılavuzda](docs/guide.tr.md) zamanlama, ayar aktarımı, çevrimdışı kullanım ve takvim servisleriyle paylaşılan veriler anlatılıyor.

Arayüz Türkçe, İngilizce, Arapça, Almanca, İspanyolca, Fransızca, İtalyanca, Felemenkçe ve Brezilya Portekizcesi olarak kullanılabilir.

## Derleme ve test

Qt 6.4 veya üzerini Quick, Quick Controls, Widgets, SVG ve Linguist Tools ile kur. CMake, Ninja, kararlı Rust, Python 3 ve Qt ile uyumlu bir C++17 derleyicisi gerekir. Linux’ta BlueZ ve D-Bus geliştirme paketleri ile pkg-config de gerekir. Qt ve Cargo’yu PATH’e ekle. Gerekirse CMAKE_PREFIX_PATH ile Qt kurulumunu göster.

```sh
cargo test --release --locked
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build --output-on-failure
cmake --install build --prefix out
```

Windows’ta MSVC x64 ve NSIS 3 ile `./packaging/windows.ps1 -Installer`, Mac’te `sh packaging/macos.sh`, Ubuntu’da `sh packaging/linux.sh` çalıştır. Çıktılar `dist` dizinine yazılır. Sadece Windows ZIP’i ve güncelleme betiği için `-Installer` seçeneğini kaldır. Arayüz ile `lumen-engine` aynı dizinde kalmalı. CMake ikisini birlikte kurar.

## Proje

- `desktop/ui` Qt Quick ekranlarını, `desktop/i18n` Qt Linguist çevirilerini içerir.
- `desktop/src/app` masaüstü kabuğunu, `desktop/src/engine_client` motorla iletişimi, `desktop/src/models` lamba komutlarını yönetir.
- `engine/src` Bluetooth protokolünü, takvimleri ve rutinleri içerir. Windows görev betikleri `engine/platform` altındadır.
- `data` ilçe ve dünya şehirleri dizinlerini içerir.

[Mimari](docs/architecture.tr.md) · [Test ve sürüm kontrolleri](docs/testing.tr.md) · [Katkı kılavuzu](CONTRIBUTING.tr.md)

## Lisans ve veriler

Uygulamanın kaynak kodu [MIT lisansıyla](LICENSE) sunulur. Harici kütüphane, veri, yazı tipi ve simgelerin kendi lisansları geçerlidir. [Dağıtım bildirimlerini ve kaynak bağlantılarını](docs/licenses.tr.md) inceleyebilirsin.

Gün batımı için [Open-Meteo](https://open-meteo.com/) verileri [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) kapsamında kullanılabilir. Uygulama saatleri bilgisayarın saat dilimine dönüştürür ve eksik günleri yerel hesaplamayla tamamlar.

Philips Hue, hak sahibinin ticari markasıdır. Hue Light Studio bağımsız bir projedir.
