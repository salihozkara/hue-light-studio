# User guide

[English README](../README.md) · [Türkçe](guide.tr.md) · [Releases](https://github.com/salihozkara/hue-light-studio/releases)

## Bluetooth

Power on a Bluetooth-capable Hue Go near the computer. Enable Bluetooth and allow the app to use it. Keep your phone pairing.

1. For a lamp already paired with the Hue app, open **Settings → Voice assistants → Amazon Alexa or Google Home → Make discoverable** on the phone. Menu names vary. Keep the computer ready as the discovery window is brief.
2. In **Devices**, choose **Scan nearby**, select the lamp by its name and choose **Pair**. Accept the operating system prompt. If the computer already knows the lamp, use **Connect**. On Linux, pair through your system Bluetooth settings if BlueZ requests authentication.
3. Refresh light status. Try a small brightness change, wait for it to finish, then use the phone to make another change. Refresh on the computer to see the change.

**Connected but no response?** A connection alone does not guarantee that the light has authorized the command. An authentication error such as `0x05` calls for checking pairing. Let any other active controller finish, move closer and retry within a fresh discovery window. If the phone remains stuck, toggle its Bluetooth when convenient. This also interrupts its other Bluetooth connections. Avoid deleting bonds or resetting the lamp. Simultaneous controllers are not guaranteed.

## Controls and settings

- Save up to 12 scenes with a name, brightness and colour, white temperature or effect. Select a scene to recall it in a single Bluetooth session.
- **Devices** lists recent lights by name. Selecting one updates the target for controls and routines. Removing an entry from the list leaves the OS pairing alone.
- **Settings** offers light, dark and system themes. Export and import a JSON file with the theme, scenes, default location and prayer preference. The file contains the chosen location. It excludes device identifiers, pairings and schedules.
- On systems with a notification area, use **Hide in system tray** for quick power controls. Click the tray icon to return. Closing the window still exits the controller.

Select a language at the bottom of the sidebar. The interface changes immediately and remembers the selection on this computer. English, Turkish, Arabic, Dutch, French, German, Italian, Brazilian Portuguese and Spanish are available offline. Arabic uses a right-to-left layout and accepts Arabic-Indic digits for routine times. Language selection leaves your routines, location and time zone unchanged.

## Routines

A new installation offers fixed time, sunrise and sunset. Under **Settings**, enable **Prayer times** to add one more trigger. Selecting it reveals the individual prayer. An existing prayer routine remains available for editing even when the option is hidden. On the first upgrade, users with a prayer routine are offered the option automatically until they set their own preference.

Choose a **Default location** for new routines or search for a city in an individual routine. Search works offline using Turkish districts and the GeoNames cities15000 catalogue. Fixed-time routines do not use a location. Changes to the default affect future routines only.

For a wake-up routine, choose the start time and days, select the gradual light action, enter the duration in minutes and choose a stop policy. For an evening routine, select **Sunset**, set a city and choose a clock time for the stop. Saving one routine leaves the others in place.

Each routine has its own weekdays, light action and closing policy. Skip one occurrence or undo the skip before it starts. Use **Next 7 days** in the editor to preview changes before saving. A warning identifies overlapping times, including overnight closures. Manual stops have no predicted end. The preview calculates times without connecting to the lamp.

The dashboard shows the next start or stop. Each routine can report its last attempt. A gradual transition is reported as started when the initial level and transition command have been acknowledged. The controller releases Bluetooth while the light completes the transition.

| Platform | Radio | Runs routines with the window closed |
| --- | --- | --- |
| Windows 11 | WinRT GATT | Windows Task Scheduler |
| macOS | CoreBluetooth through btleplug | Per-user launchd agent |
| Linux | BlueZ through btleplug | systemd user timer |

Routines require an active user session, Bluetooth access and a reachable lamp. Keep the installed program at a stable path. The Linux and macOS runners check due events at intervals and allow a three-minute catch-up after a short interruption. A sleeping or powered-off computer cannot guarantee a wake-up light.

The Windows edition reads the existing Hue Go device and owned tasks. Opening the app does not re-register tasks. Saving a routine binds its Windows actions to the new engine. Live device choices, calendar caches and routine records belong in the user profile.

## Calendars and privacy

Direct controls, offline location search, fixed times and sunrise work locally. The application keeps device selection, settings, diagnostics and cached calendars in your profile. Treat exported files and logs as private. The export includes the selected location.

| Trigger | Source and data sent |
| --- | --- |
| Sunset | Coordinates go to [Open-Meteo](https://open-meteo.com/) for a seven-day forecast. Times are converted to local time under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/). Missing dates use a local solar calculation. |
| Prayer in Türkiye | The [Diyanet district calendar](https://namazvakitleri.diyanet.gov.tr/) uses the district identifier. The morning-prayer option uses imsak in Ramadan and one hour before calendar sunrise otherwise. |
| Prayer elsewhere | [AlAdhan](https://aladhan.com/) receives the chosen city coordinates, calculation method, Asr school and month. The Fajr option uses the provider's Fajr time. |

Published prayer times are converted to the computer's time zone. Fetching an uncached calendar needs internet access. Compare the preview with your local timetable. The Open-Meteo free service covers personal home automation. Check [the provider's terms](https://open-meteo.com/en/terms) before commercial use.

## Updates

Run the app from its installed location before saving routines. Installing a package does not move an existing schedule. Check which installation owns your routines before removing an older copy. Windows Setup adds an entry in **Settings → Apps → Installed apps** and leaves user preferences and pairings in place on removal.

Verify downloads with `Get-FileHash .\Hue-Light-Studio-Windows-x64-Setup.exe -Algorithm SHA256`, `shasum -a 256` on macOS or `sha256sum` on Linux. Compare the value with the corresponding line in the same release's `SHA256SUMS.txt`.

### Portable Windows bundle and managed upgrades

The portable ZIP contains the app and its companion engine. For a stable task path, download the ZIP and the installer script from the same trusted Windows artifact. Close the app and run the script from the download directory. Pick a dedicated destination. Use the same destination for future updates.

```powershell
./install-windows.ps1 -Package ./Hue-Light-Studio-Windows-x64.zip -Destination "$env:LOCALAPPDATA/Programs/HueLightStudioManaged"
```

Launch the returned application under `current`. The installer starts a hidden test profile before and after activation. It preserves the previous bundle and prints its name. To restore it, pass that name to `-Restore` in place of `-Package`. Install between scheduled events. Existing unmanaged folders and scheduled tasks are left in place.

If **Routines** reports another installation, keep that program. Verify the light action and days, preview the next week and decide whether to save the routine from the new installation. Task ownership and automatic closing are covered in [the architecture notes](architecture.md).
