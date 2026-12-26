# Test ve sürüm kontrol listesi

[Türkçe README](../README.tr.md) · [English](testing.md)

Ayrı bir derleme dizini ve geçici profil kullan. `HUE_GO_DATA_DIR` ile `HUE_STUDIO_SETTINGS_DIR` dosyaları ve tercihleri ayırır. Bu değişkenler işletim sisteminin görev zamanlayıcısını değiştirmez. Otomatik testlerde örnek cihazlar ve görevler kullan. Gerçek eşleştirme veya görev kaydı yapma.

## Test kapsamı

- Rust testleri paket dönüşümünü, kayıp onayı, kademeli geçişi, takvim ayrıştırmayı, kapanışı, atlamayı ve çakışmaları denetler.
- `screens` gerçek QML ekranlarını sanal cihazla sınar. Komut sırasını, geri almayı, simgeyi, temayı, sahneleri, haftalık planı, çevirileri ve sağdan sola düzeni kontrol eder. Görsel örnekler için `HUE_TEST_IMAGE_DIR` tanımla.
- `catalogues` Qt Linguist ile İngilizce metinleri çıkarıp bütün çevirileri ve yer tutucuları kontrol eder.
- `bridge` geçici cihaz dosyasıyla Qt’den gerçek motoru çağırır. `engine-rpc` JSON isteklerini ve salt okunur planları sınar.
- `task-targets` örnek Windows görevlerini kullanır. `app-start` gömülü ekranları ve boş profili açar.
- `tests/contract/upgrade.ps1` ayrı bir dizinde Windows kurulumu, yükseltme ve geri alma adımlarını dener.

Gün batımı rutininde ve önizlemesinde Open-Meteo ile CC BY bağlantılarını kontrol et. Sabit saatli rutinlerde görünmemeliler. Paketlemeden önce `python scripts/rust_notices.py --check` ve `python tests/contract/distribution.py` çalıştır.

## Paket denetimleri

- Windows kurulumu temiz bir GitHub makinesinde geçici dizine yapılır. `tests/contract/setup.ps1` Başlat menüsü kısayolunu, kaldırma kaydını ve Qt geliştirme kiti olmadan açılışı denetler. Kaldırma sonrasında kullanıcının eklediği dosya korunmalıdır.
- Intel ve Apple Silicon disk imajları ayrı üretilir. Her makine kendi imajını doğrular, salt okunur bağlar, Uygulamalar bağlantısını ve imzayı kontrol eder, ardından uygulamayı açar.
- Ubuntu DEB paketini APT ile kurup çalıştırır.

## Sürüm hazırlığı

Push ve pull request işlemlerinde paketler üretilip sınanır. Geçici bir kopya indirmek için **Desktop** iş akışını **artifact** seçimiyle elle çalıştır. Bu dosyalar bir gün saklanır.

Sürüm için önce `main` dalındaki commit’in tam SHA değerini hedefleyen bir `vX.Y.Z` taslağı oluştur. Sürüm `engine/Cargo.toml` ile aynı olmalı. Bu dalda **Desktop** iş akışını **draft** seçimiyle başlat. Yalnızca bu elle başlatılan iş eşleşen taslağa dosya yükleyebilir. Eski dosyaların üzerine yazmaz ve sürümü yayımlamaz. Dört hedefi ve yüklenen dosyaları doğrula, SHA256SUMS.txt dosyasını ekle, incelemeden sonra yayımla.

## Dağıtım öncesi

1. Her platformda testleri çalıştır. Kurulu programı geliştirme kütüphaneleri olmadan aç. Sürümleri `engine/Cargo.toml` ile karşılaştır.
2. Geçici bir kullanıcı hesabında sabit saatli bir rutin kaydet. Pencereyi kapat. Doğru programın çağrıldığını ve cihaz yoksa hata kaydedildiğini kontrol et. Güncelleme ve geri alma sonrasında görev yoluna tekrar bak.
3. İzin verilen bir test lambasıyla on ayrı bağlantı dene. Her seferinde kontrolü telefona geri ver. Mobil uygulama kapalı, arka planda ve ön plandayken tekrarla. Bağlantı, yazma, geri okuma ve bırakma sürelerini ayrı ölç.
4. Otomatik kapanışı, çalışırken düzenlemeyi, çakışmayı, atlamayı, saat değişikliklerini, gece yarısını ve uyku dönüşünü dene. Menzil dışını ve yarıda kesilen yazmayı sınayıp fiziksel ışığı gözlemle.
5. Örneklerde sentetik veriler kullan. [Lisansları](licenses.tr.md), dosya özetlerini, imzayı ve noter durumunu incele. Hangi gerçek cihaz testlerinin yapılmadığını belirt.
