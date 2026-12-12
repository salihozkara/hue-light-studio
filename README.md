# Hue Light Studio

A desktop controller for Philips Hue Go over Bluetooth Low Energy. The Qt 6 Quick Controls interface supports nine languages. A Rust engine handles light commands and schedules. The app connects for a command, verifies the response and releases the connection. No Hue Bridge or account is required.

![Light overview](docs/overview.png)

## Everyday controls

- Save up to 12 scenes with a name, brightness and colour, white temperature or effect. Select a scene to recall it in a single Bluetooth session.
- **Devices** lists recent lights by name. Selecting one updates the target for controls and routines. Removing an entry from the list leaves the OS pairing alone.
- **Settings** offers light, dark and system themes. Export and import a JSON file with the theme, scenes, default location and prayer preference. The file contains the chosen location. It excludes device identifiers, pairings and schedules.
- On systems with a notification area, use **Hide in system tray** for quick power controls. Click the tray icon to return. Closing the window still exits the controller.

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

Each routine has its own weekdays, light action and closing policy. Skip one occurrence or undo the skip before it starts. Use **Next 7 days** in the editor to preview changes before saving. A warning identifies overlapping times, including overnight closures. Manual stops have no predicted end. The preview shows the proposed schedule, not proof of an actual Bluetooth connection.

The dashboard shows the next start or stop. Each routine can report its last attempt. A gradual transition is reported as started when the initial level and transition command have been acknowledged. The controller releases Bluetooth while the light completes the transition.

| Platform | Radio | Runs routines with the window closed |
| --- | --- | --- |
| Windows 11 | WinRT GATT | Windows Task Scheduler |
| macOS | CoreBluetooth through btleplug | Per-user launchd agent |
| Linux | BlueZ through btleplug | systemd user timer |

Routines require an active user session, Bluetooth access and a reachable lamp. Keep the installed program at a stable path. The Linux and macOS runners check due events at intervals and allow a three-minute catch-up after a short interruption. A sleeping or powered-off computer cannot guarantee a wake-up light.

The Windows edition reads the existing Hue Go device and owned tasks. Opening the app does not re-register tasks. Saving a routine binds its Windows actions to the new engine. Live device choices, calendar caches and routine records belong in the user profile.

## Install

Choose your platform under **Releases** on GitHub. The prerelease packages are unsigned on Windows and ad-hoc signed without Apple notarization on macOS. The operating system may display a warning. Check your download against `SHA256SUMS.txt` before installation.

| Platform | Package | Installation |
| --- | --- | --- |
| Windows 11 x64 | `Hue-Light-Studio-Windows-x64-Setup.exe` | Close the app, run Setup and launch Hue Light Studio from Start. Setup installs for the current user and includes the C++ runtime. |
| macOS on Apple silicon | `Hue-Light-Studio-macOS-arm64.dmg` | Open the disk image, drag Hue Light Studio to Applications and eject the image. |
| macOS on Intel | `Hue-Light-Studio-macOS-x86_64.dmg` | Drag Hue Light Studio to Applications and eject the image. |
| Ubuntu 24.04 amd64 | `Hue-Light-Studio-Ubuntu-24.04-amd64.deb` | Run `sudo apt install ./Hue-Light-Studio-Ubuntu-24.04-amd64.deb` in the download directory. |

Run the app from its installed location before saving routines. Installing a package does not move an existing schedule. Check which installation owns your routines before removing an older copy. Windows Setup adds an entry in **Settings → Apps → Installed apps** and leaves user preferences and pairings in place on removal.

### Portable Windows bundle and managed upgrades

The portable ZIP contains the app and its companion engine. For a stable task path, download the ZIP and the installer script from the same trusted Windows artifact. Close the app and run the script from the download directory. Pick a dedicated destination. Use the same destination for future updates.

```powershell
./install-windows.ps1 -Package ./Hue-Light-Studio-Windows-x64.zip -Destination "$env:LOCALAPPDATA/Programs/HueLightStudioManaged"
```

Launch the returned application under `current`. The installer starts a hidden test profile before and after activation. It preserves the previous bundle and prints its name. To restore it, pass that name to `-Restore` in place of `-Package`. Install between scheduled events. Existing unmanaged folders and scheduled tasks are left in place.

If **Routines** reports another installation, keep that program. Verify the light action and days, preview the next week and decide whether to save the routine from the new installation. Task ownership and automatic closing are covered in [the architecture notes](docs/architecture.md).

## Build and test

Install Qt 6.4 or later with Quick, Quick Controls, Widgets, SVG and Linguist Tools, plus CMake, Ninja, stable Rust and a C++17 toolchain compatible with Qt. On Linux, install the BlueZ/D-Bus development libraries and pkg-config. Add Qt and Cargo to PATH and set CMAKE_PREFIX_PATH to the Qt kit if CMake cannot locate it.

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

Philips Hue is a trademark of its owner. This is an independent project.
