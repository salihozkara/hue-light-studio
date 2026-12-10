# Hue Light Studio

A desktop controller for Philips Hue Go over Bluetooth Low Energy. The Qt 6 Quick Controls interface is available in English and Turkish. A Rust engine handles light commands and schedules. The app connects for a command, verifies the response and releases the connection. No Hue Bridge or account is required.

![Light overview](docs/overview.png)

## Connect a light

1. Power on the lamp and enable Bluetooth on the computer.
2. For a light already connected to the official Hue mobile app, open **Settings → Voice assistants → Amazon Alexa or Google Home → Make discoverable**. The menu can vary by app version.
3. In **Devices**, scan and select the light by name. Use **Pair** for a new pairing or **Connect** for a previously paired light. Accept any operating system permission request. On Linux, pair in the system Bluetooth settings if BlueZ asks for authentication.
4. In **Light**, use the power, brightness, colour, temperature and effect controls. The lamp handles timed transitions after the connection closes.

## Routines

Choose a fixed time, sunrise, sunset or a district prayer-calendar event. Each routine has its own weekdays, light action and closing policy. Skip a single occurrence or undo a skip before it starts. The morning-prayer option follows the selected Turkish calendar, using imsak during Ramadan and an hour before calendar sunrise otherwise. Solar times can be calculated locally. Prayer times require a first Diyanet calendar download and are cached by district. The sunset forecast uses Open-Meteo when reachable.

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

- `desktop/ui` contains the Qt Quick screens. English source strings use Qt Linguist. Turkish translations live in `desktop/i18n/studio_tr.ts`.
- `desktop/bridge.cpp` runs bounded asynchronous requests against the packaged Rust executable.
- `engine/src` contains packet encoding, BLE backends, calendar parsing and scheduling. `engine/platform` contains the Windows Task Scheduler adapter.
- `data` contains the bundled district catalogue. Third-party notices are in `licenses`.

Philips Hue is a trademark of its owner. This is an independent project.
