# Hue Light Studio

A desktop controller for Philips Hue Go over Bluetooth Low Energy. The Qt 6 Quick Controls interface supports nine languages. A Rust engine handles light commands and schedules. The app connects for a command, verifies the response and releases the connection. No Hue Bridge or account is required.

![Light overview](docs/overview.png)

## Language

Select a language at the bottom of the sidebar. The interface changes immediately and remembers the selection on this computer. English, Turkish, Arabic, Dutch, French, German, Italian, Brazilian Portuguese and Spanish are available offline. Arabic uses a right-to-left layout and accepts Arabic-Indic digits for routine times. Language selection leaves your routines, location and time zone unchanged.

## Connect a light

1. Power on the lamp and enable Bluetooth on the computer.
2. For a light already connected to the official Hue mobile app, open **Settings → Voice assistants → Amazon Alexa or Google Home → Make discoverable**. The menu can vary by app version.
3. In **Devices**, scan and select the light by name. Use **Pair** for a new pairing or **Connect** for a previously paired light. Accept any operating system permission request. On Linux, pair in the system Bluetooth settings if BlueZ asks for authentication.
4. In **Light**, use the power, brightness, colour, temperature and effect controls. The lamp preview and window icon follow colour choices and temperature adjustments immediately. If the light rejects a change, they return to the last confirmed colour. Use **Refresh light status** after changing the colour from another device. The lamp handles timed transitions after the connection closes.

## Routines

A new installation offers fixed time, sunrise and sunset. Under **Settings**, enable **Prayer times** to add one more trigger. Selecting it reveals the individual prayer. An existing prayer routine remains available for editing even when the option is hidden. On the first upgrade, users with a prayer routine are offered the option automatically until they set their own preference.

Choose a **Default location** for new routines or search for a city in an individual routine. Search works offline using Turkish districts and the GeoNames cities15000 catalogue. Fixed-time routines do not use a location. Changes to the default affect future routines only.

Turkish districts use the Diyanet calendar. The Turkish morning-prayer trigger uses imsak during Ramadan and an hour before calendar sunrise otherwise. Elsewhere, prayer routines use the AlAdhan monthly calendar, with an explicit calculation method and Asr school. Fajr uses the provider's Fajr time. The provider receives the selected city coordinates and calculation settings when a month is first fetched. Validated calendars are cached locally. Published times are converted to the computer's time zone for scheduling. Sunrise is calculated locally; sunset uses Open-Meteo when available and a local solar calculation otherwise.

Each routine has its own weekdays, light action and closing policy. Skip one occurrence or undo the skip before it starts.

| Platform | Radio | Runs routines with the window closed |
| --- | --- | --- |
| Windows 11 | WinRT GATT | Windows Task Scheduler |
| macOS | CoreBluetooth through btleplug | Per-user launchd agent |
| Linux | BlueZ through btleplug | systemd user timer |

Routines require an active user session, Bluetooth access and a reachable lamp. Keep the installed program at a stable path. The Linux and macOS runners check due events at intervals and allow a three-minute catch-up after a short interruption. A sleeping or powered-off computer cannot guarantee a wake-up light.

The Windows edition reads the existing Hue Go device and owned tasks. Opening the app does not re-register tasks. Saving a routine binds its Windows actions to the new engine. Live device choices, calendar caches and routine records belong in the user profile.

## Build and test

Install Qt 6.4 or later with Quick, Quick Controls, SVG and Linguist Tools, plus CMake, Ninja, stable Rust and a C++17 toolchain compatible with Qt. On Linux, install the BlueZ/D-Bus development libraries and pkg-config. Add Qt and Cargo to PATH and set CMAKE_PREFIX_PATH to the Qt kit if CMake cannot locate it.

```sh
cargo test --release --locked
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build --output-on-failure
cmake --install build --prefix out
```

Windows, macOS and Ubuntu 24.04 packages are produced by the Desktop workflow. Download the artifact for your operating system. On macOS the development bundle is ad-hoc signed and has not been notarized.

The GUI and its companion `lumen-engine` must stay together. CMake installs both. Use Qt's deployment tools when distributing outside a development kit. The GUI tests use a fixture. Physical Bluetooth testing is separate.

## Source layout

- `desktop/ui` contains the Qt Quick screens. English source strings use Qt Linguist. Add a `desktop/i18n/studio_<locale>.ts` file with `lupdate desktop/ui -extensions qml -locations none -source-language en_US -target-language <locale> -ts desktop/i18n/studio_<locale>.ts`, then translate it in Qt Linguist. CMake discovers the catalogues and embeds them in the app. The catalogue test checks coverage and placeholders.
- `desktop/bridge.cpp` runs bounded asynchronous requests against the packaged Rust executable.
- `engine/src` contains packet encoding, BLE backends, calendar parsing and scheduling. `engine/platform` contains the Windows Task Scheduler adapter.
- `data` contains the bundled district catalogue. Third-party notices are in `licenses`, including the licences for DM Sans and [Noto Sans Arabic](https://github.com/google/fonts/tree/main/ofl/notosansarabic).

Philips Hue is a trademark of its owner. This is an independent project.
