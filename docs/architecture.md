# Architecture

[English README](../README.md) · [Türkçe](architecture.tr.md)

One Qt Quick application and one Rust package ship together. The executable next to the GUI serves one request at a time over standard input and output. The operating system can also invoke it directly when the window is closed.

## Boundaries

| Directory | Responsibility |
| --- | --- |
| `desktop/ui/shell`, `components`, `style` | Navigation, reusable controls and theme colours |
| `desktop/ui/features` | Light, routines, devices and settings views, plus their presentation models |
| `desktop/src/app` | Application lifetime, Qt translations, native tray and local preferences |
| `desktop/src/models` | Light command queue and projection of pending edits over confirmed state |
| `desktop/src/engine_client` | One asynchronous QProcess, one completion and a deadline per request |
| `engine/src/ipc.rs` | Typed operation dispatch and input validation |
| `engine/src/lighting` | Protocol, short sessions, write acknowledgement and readback |
| `engine/src/routines` | Model validation, occurrence planning, overlap detection, dispatch and results |
| `engine/src/calendar` | Search, solar events, validated calendar providers and caching |
| `engine/src/platform` | WinRT, btleplug, Windows task integration, systemd and launchd |
| `engine/platform/windows` | Task Scheduler scripts embedded at build time |

## Interactive operations

The QML view calls the light controller. The controller updates the preview immediately. It serializes state reads and writes, retaining the newest pending value per control group. A rejected command drops out of the projection, so later edits stay visible. Rust checks the selected device again before applying the request.

A scene applies brightness and a colour mode during one short connection. An effect routine powers on and sets its effect within one session too. Writes use responses. A lost acknowledgement can trigger a state check for a static setting. A timed transition is never replayed on that basis. The engine does not hold a session while the user is idle.

## Routine lifecycle

1. Rust validates weekdays, the light action and the closing policy. The preview uses the same calendar and plan functions as scheduling. Other enabled routines supply up to a week of known openings. A shared boundary can indicate a simultaneous start and stop.
2. Windows registers owned tasks using the executable that saved the change. Its adapter checks task targets on read and reports missing, unexpected or other paths. Linux and macOS run a periodic check using a per-user scheduler.
3. The portable worker claims due occurrences under a short file lock. It dispatches Bluetooth work before refreshing calendars. It compares the snapshot again before storing changes. A failed attempt is recorded and consumed, preventing an ambiguous write from restarting a gradual transition.
4. The runner stores an attempt record in the local profile. A successful opening owns the next scheduled stop. The close checks the owner, device, outcome and scheduled window. A newer confirmed routine supersedes an earlier one. A manual close policy cancels a pending automatic close on the portable runner. Windows uses a separate stop task, disabled when there are no planned stops.
5. Only newly registered Windows actions carry the routine ID through the execution path. Older installations cannot supply execution evidence. Opening the app never rewrites scheduled tasks. Inspect the original task definitions and retain the referenced bundles before intentionally changing any routine. Disabling a routine and deleting one are explicit user operations.

## Data and network

Qt preferences store the language, theme, location, prayer visibility, recent device names and identifiers, and scenes. The export is deliberately limited to a subset listed in the README. Rust stores device selection, attempt records, scheduler data, diagnostics and calendar caches in the user profile.

Normal light control, fixed time and local sunrise calculations require no network service. Calendar requests may disclose a selected district or coordinates to the provider. The [user guide](guide.md#calendars-and-privacy) describes each provider. Hardware identifiers and full task paths do not belong in UI labels or public fixtures.
