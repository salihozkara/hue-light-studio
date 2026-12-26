# Licenses and source downloads

[English README](../README.md) · [Türkçe](licenses.tr.md)

The [MIT License](../LICENSE) covers the project's own code and documentation. Third-party materials retain the licenses below. This independent project is not affiliated with Signify.

## What ships with the app

| Component | Terms and sources |
| --- | --- |
| Rust engine dependencies | [Versioned source downloads, target list and license texts](../licenses/rust-dependencies.txt). This includes the BSD terms for btleplug and the Unicode data license. |
| option-ext on Linux and macOS | [Unmodified source, version 0.2.0](https://crates.io/api/v1/crates/option-ext/0.2.0/download), under [MPL 2.0](https://www.mozilla.org/en-US/MPL/2.0/). The full text is in the Rust notices. |
| Qt on Windows and macOS | [Qt notice](../licenses/qt-notice.txt), [LGPLv3](../licenses/LGPL-3.0.txt), [GPLv3](../licenses/GPL-3.0.txt) and [Qt third-party components](../licenses/qt-third-party.txt). Ubuntu uses its system Qt packages. |
| Fonts and icons | [DM Sans](../licenses/dm-sans.txt), [Noto Sans Arabic](../licenses/noto-sans-arabic.txt) and [Lucide and Feather](../licenses/lucide.txt). |
| Location index | [GeoNames](../licenses/geonames.txt) under CC BY 4.0, [province](../licenses/province-coordinates-LICENSE.txt) and [district](../licenses/district-coordinates-LICENSE.txt) coordinates. |
| Windows task registration | [Original MIT notice](../licenses/task-registration-MIT.txt). |

The [user guide](guide.md#calendars-and-privacy) describes online calendar services. Sunset times from [Open-Meteo](https://open-meteo.com/) are converted to local time under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Its [free API terms](https://open-meteo.com/en/terms) cover non-commercial use. The project license does not grant access to third-party services.

## Qt replacement

Download the complete [Qt 6.8.3 source archive](https://download.qt.io/archive/qt/6.8/6.8.3/single/qt-everywhere-src-6.8.3.tar.xz) or the [individual modules](https://download.qt.io/archive/qt/6.8/6.8.3/submodules/). The app uses shared Qt libraries. You may replace them with compatible versions and debug your changes. Quit the application, work on a copy and retain matching platform plugins. On macOS a modified bundle may require a new signature. You can also [rebuild](../README.md#build-and-test) with `CMAKE_PREFIX_PATH` set to your replacement kit.

## Maintaining the notices

1. Run `python scripts/rust_notices.py` with Cargo and Python 3.10 or newer. Review new terms, upstream copyright lines and the normal dependencies of all four targets. The generator uses the locked source archives. For objc2 and BlueZ workspace licenses absent from those archives, it checks the crate revisions against the files in `scripts/license-inputs`.
2. For a Qt update, review the license of every deployed module. Update the source version and checksums in `scripts/qt_notices.py`. Download the matching qtbase, qtdeclarative, qtsvg and qttranslations source tar.xz archives. Run `python scripts/qt_notices.py DIRECTORY` and review the resulting inventory. Keep the source downloads available with every release.
3. Run the [distribution tests](testing.md). Check the license texts and both language guides in the actual packages. Publish notices beside any earlier binaries that predate bundled documentation.
