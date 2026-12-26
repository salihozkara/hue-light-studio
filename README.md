# Hue Light Studio

[**Türkçe**](README.tr.md) · [Download](https://github.com/salihozkara/hue-light-studio/releases/latest) · [User guide](docs/guide.md) · [Contributing](CONTRIBUTING.md)

Control a Bluetooth-enabled Philips Hue Go from your desktop. Set a colour, save a scene or wake up to a gradual sunrise. Light controls work offline without a Hue Bridge or a cloud account. The app opens a short Bluetooth connection for each command and releases it afterwards.

![Light overview with brightness, colour temperature and scenes](docs/overview.png)

## Install

| Platform | Download | Start here |
| --- | --- | --- |
| Windows 11 x64 | [Setup.exe](https://github.com/salihozkara/hue-light-studio/releases/latest/download/Hue-Light-Studio-Windows-x64-Setup.exe) | Run Setup and open Hue Light Studio from Start. |
| macOS on Apple silicon | [ARM64 disk image](https://github.com/salihozkara/hue-light-studio/releases/latest/download/Hue-Light-Studio-macOS-arm64.dmg) | Drag the app into Applications and eject the image. |
| macOS on Intel | [Intel disk image](https://github.com/salihozkara/hue-light-studio/releases/latest/download/Hue-Light-Studio-macOS-x86_64.dmg) | Drag the app into Applications and eject the image. |
| Ubuntu 24.04 amd64 | [Debian package](https://github.com/salihozkara/hue-light-studio/releases/latest/download/Hue-Light-Studio-Ubuntu-24.04-amd64.deb) | Run `sudo apt install ./Hue-Light-Studio-Ubuntu-24.04-amd64.deb`. |

Windows Setup is unsigned. Mac bundles are ad-hoc signed and have not been notarized by Apple. Check the [SHA-256 hashes](https://github.com/salihozkara/hue-light-studio/releases/latest/download/SHA256SUMS.txt) before installing. [Read the update guide](docs/guide.md#updates) before removing an installation that owns routines.

## Connect your light

1. Power on the lamp and enable Bluetooth on the computer.
2. For a light already connected to the official Hue mobile app, open **Settings → Voice assistants → Amazon Alexa or Google Home → Make discoverable**. The menu can vary by app version.
3. In **Devices**, scan and select the light by name. Use **Pair** for a new pairing or **Connect** for a previously paired light. Accept any operating system permission request. On Linux, pair in the system Bluetooth settings if BlueZ asks for authentication.
4. In **Light**, use the power, brightness, colour, temperature and effect controls. The lamp preview and window icon follow colour choices and temperature adjustments immediately. If the light rejects a change, they return to the last confirmed colour. Use **Refresh light status** after changing the colour from another device. The lamp handles timed transitions after the connection closes.

If Windows can see the lamp but refuses to pair, [follow the pairing checklist](docs/guide.md#bluetooth). Keep the pairing on your phone.

## Choose a routine

- **Wake up gradually.** Pick a time or sunrise, choose the weekdays and set a fade duration. Choose when the light should turn off.
- **Light the room at sunset.** Select a city or district, set the light action and choose a closing time. You can skip just the next start.
- **Use a prayer calendar.** Enable **Prayer times** in **Settings** to add it to the trigger list. Select the individual prayer inside the editor.

Preview the next seven days to spot overlapping routines. The computer must be awake and signed in, with the lamp in Bluetooth range. [The guide](docs/guide.md) covers the system scheduler, settings transfer, offline behaviour and the data sent to calendar providers.

The interface is available in English, Türkçe, العربية, Deutsch, Español, Français, Italiano, Nederlands and Português do Brasil.

## Build and test

Install Qt 6.4 or later with Quick, Quick Controls, Widgets, SVG and Linguist Tools, plus CMake, Ninja, Python 3, stable Rust and a C++17 toolchain compatible with Qt. On Linux, install the BlueZ/D-Bus development libraries and pkg-config. Add Qt and Cargo to PATH and set CMAKE_PREFIX_PATH to the Qt kit if CMake cannot locate it.

```sh
cargo test --release --locked
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build --output-on-failure
cmake --install build --prefix out
```

The Desktop workflow builds packages for all four targets. With a release build in `build`, run `./packaging/windows.ps1 -Installer` with MSVC x64 and NSIS 3, `sh packaging/macos.sh` on a Mac or `sh packaging/linux.sh` on Ubuntu. Packages are written to `dist`. Omit `-Installer` for just the Windows ZIP and managed upgrade script.

The GUI and its companion `lumen-engine` must stay together. CMake installs both. Use Qt's deployment tools when distributing outside a development kit. The GUI tests use a fixture. Physical Bluetooth testing is separate.

## Source layout

- `desktop/ui` contains the Qt Quick screens. English source strings use Qt Linguist. Add a `desktop/i18n/studio_<locale>.ts` file with `lupdate desktop/ui -extensions qml -locations none -source-language en_US -target-language <locale> -ts desktop/i18n/studio_<locale>.ts`, then translate it in Qt Linguist. CMake discovers the catalogues and embeds them in the app. The catalogue test checks coverage and placeholders.
- `desktop/src/app` contains the application shell, language and preference services and tray integration. `desktop/src/engine_client` runs bounded requests. `desktop/src/models` owns interactive light control.
- `engine/src` contains packet encoding, BLE backends, calendar parsing and scheduling. `engine/platform` contains the Windows Task Scheduler adapter.
- `data` contains the bundled district catalogue. Third-party notices are in `licenses`, including the licences for DM Sans and [Noto Sans Arabic](https://github.com/google/fonts/tree/main/ofl/notosansarabic).

See [architecture](docs/architecture.md), [testing and release checks](docs/testing.md) and [contributing](CONTRIBUTING.md).

## License and data

The application code is available under the [MIT License](LICENSE). Third-party libraries, data, fonts and icons retain their own licenses. See [distribution notices and source downloads](docs/licenses.md).

Sunset estimates can use [Open-Meteo](https://open-meteo.com/) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). The app converts provider times to the computer's time zone and fills missing dates with local calculations.

Philips Hue is a trademark of its owner. This is an independent project.
