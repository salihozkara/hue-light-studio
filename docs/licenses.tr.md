# Lisanslar ve kaynak dosyaları

[Türkçe README](../README.tr.md) · [English](licenses.md)

Projenin kendi kodu ve belgeleri [MIT lisansı](../LICENSE) kapsamındadır. Üçüncü taraf bileşenlerin aşağıdaki lisansları geçerlidir. Bu bağımsız projenin Signify ile bir bağlantısı yoktur.

## Uygulamayla dağıtılan bileşenler

| Bileşen | Koşullar ve kaynaklar |
| --- | --- |
| Rust motorunun bağımlılıkları | [Sürüme göre kaynaklar, hedef platformlar ve lisanslar](../licenses/rust-dependencies.txt). btleplug için BSD koşulları ile Unicode veri lisansı da buradadır. |
| Linux ve macOS’ta option-ext | [Değiştirilmemiş 0.2.0 kaynağı](https://crates.io/api/v1/crates/option-ext/0.2.0/download), [MPL 2.0](https://www.mozilla.org/en-US/MPL/2.0/) kapsamındadır. Tam metin Rust bildirimlerinde bulunur. |
| Windows ve macOS’ta Qt | [Qt bildirimi](../licenses/qt-notice.txt), [LGPLv3](../licenses/LGPL-3.0.txt), [GPLv3](../licenses/GPL-3.0.txt) ve [Qt’nin harici bileşenleri](../licenses/qt-third-party.txt). Ubuntu sistemin Qt paketlerini kullanır. |
| Yazı tipleri ve simgeler | [DM Sans](../licenses/dm-sans.txt), [Noto Sans Arabic](../licenses/noto-sans-arabic.txt) ve [Lucide ile Feather](../licenses/lucide.txt). |
| Yer dizini | CC BY 4.0 kapsamındaki [GeoNames](../licenses/geonames.txt) ile [il](../licenses/province-coordinates-LICENSE.txt) ve [ilçe](../licenses/district-coordinates-LICENSE.txt) koordinatları. |
| Windows görev kaydı | [Özgün MIT bildirimi](../licenses/task-registration-MIT.txt). |

Çevrimiçi takvimler [kullanım kılavuzunda](guide.tr.md) açıklanır. [Open-Meteo](https://open-meteo.com/) gün batımı verileri [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/) kapsamında yerel saate dönüştürülür. [Ücretsiz API koşulları](https://open-meteo.com/en/terms) ticari olmayan kullanımı kapsar. Proje lisansı harici servislere erişim hakkı vermez.

## Qt kütüphanelerini değiştirme

[Qt 6.8.3 kaynak arşivini](https://download.qt.io/archive/qt/6.8/6.8.3/single/qt-everywhere-src-6.8.3.tar.xz) veya [tek tek modülleri](https://download.qt.io/archive/qt/6.8/6.8.3/submodules/) indirebilirsin. Uygulama paylaşımlı Qt kütüphaneleri kullanır. Bunları uyumlu sürümlerle değiştirebilir ve değişikliklerinde hata ayıklayabilirsin. Uygulamayı kapat, bir kopya üzerinde çalış ve uyumlu platform eklentilerini koru. macOS’ta değişen paketi tekrar imzalamak gerekebilir. Alternatif olarak `CMAKE_PREFIX_PATH` ile değiştirdiğin Qt kurulumunu gösterip [yeniden derleyebilirsin](../README.tr.md#derleme-ve-test).

## Bildirimleri güncelleme

1. Cargo ve Python 3.10 veya üzeriyle `python scripts/rust_notices.py` çalıştır. Dört hedefteki normal bağımlılıkları, değişen koşulları ve hak sahiplerini gözden geçir. Betik kilitli kaynak arşivlerini kullanır. Arşivlerinde lisans bulunmayan objc2 ve BlueZ paketleri için sürüm kimliklerini kontrol edip `scripts/license-inputs` dizinindeki metinleri kullanır.
2. Qt yükseltmesinde her dağıtılan modülü incele. `scripts/qt_notices.py` içindeki sürüm ve dosya özetlerini güncelle. Eşleşen qtbase, qtdeclarative, qtsvg ve qttranslations tar.xz kaynak arşivlerini indir. `python scripts/qt_notices.py DİZİN` ile listeyi üretip kontrol et. Her sürüm için kaynak bağlantılarını erişilebilir tut.
3. [Dağıtım testlerini](testing.tr.md) çalıştır. Üretilen paketlerde lisansları ve her iki dildeki kılavuzları doğrula. Belgeleri içinde taşımayan eski paketlerin yanında da bildirimleri yayımla.
