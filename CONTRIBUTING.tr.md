# Katkı kılavuzu

[Türkçe README](README.tr.md) · [English](CONTRIBUTING.md)

[Derleme ortamını](README.tr.md) hazırla. Her değişikliği tek bir amaca odakla ve gözlenebilir davranışlar için regresyon testi ekle. Kodda ve commit mesajlarında İngilizce kullan. İngilizce ve Türkçe belgeleri birlikte güncelle.

```sh
cargo fmt --all --check
cargo clippy --release --all-targets --locked -- -D warnings
cargo test --release --locked
python scripts/rust_notices.py --check
python tests/contract/distribution.py
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build --output-on-failure
```

Yeni bağımlılıklar eklemeden önce [modül sınırlarını](docs/architecture.tr.md) ve [lisans kılavuzunu](docs/licenses.tr.md) incele. Paketleme için [test listesini](docs/testing.tr.md) izle. Testlerde gerçek adres, kişisel konum, rutin veya bilgisayar yolu kullanma. Gerçek cihaz testlerini ayrı yürüt ve denediklerini açıkça belirt. Görsel değişikliklere örnek veriyle alınmış ekran görüntüsü veya kısa kayıt ekle.

Yeni arayüz metinleri için Qt Linguist kullan. Her dildeki `desktop/i18n/studio_<locale>.ts` dosyasını [İngilizce README’deki komutla](README.md#source-layout) güncelle, çevir ve sekiz kataloğu da test et. Uygulamaya yapılan katkılar [MIT lisansı](LICENSE) kapsamındadır.
