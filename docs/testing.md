# Test and release checklist

[English README](../README.md) · [Türkçe](testing.tr.md)

Use a separate build tree and temporary profiles. The automated tests never pair a light or register live tasks. The environment variables `HUE_GO_DATA_DIR` and `HUE_STUDIO_SETTINGS_DIR` isolate files and preferences. They do not redirect the operating system scheduler. Use fixtures for scheduling.

## Coverage

- Rust tests exercise packet conversion, a lost acknowledgement, gradual transitions, calendar parsing, closing decisions, skip edits and overlaps.
- `screens` runs the actual QML offscreen with a fake device. It verifies the queue, rollback, live icon, theme, scene recall, weekly preview, translations and right-to-left navigation. Set `HUE_TEST_IMAGE_DIR` to capture synthetic examples.
- `catalogues` extracts English text with Qt Linguist and checks every locale and placeholder.
- `bridge` launches the real packaged engine from Qt using a temporary device file. `engine-rpc` exercises the JSON boundary and read-only plans.
- `task-targets` uses synthetic Windows task objects. `app-start` loads the embedded screens and reads an empty profile through the engine.
- `tests/contract/upgrade.ps1` rehearses a managed install, replacement and restore using the Windows package. Use a unique temporary location with enough space for multiple copies.

Check the Open-Meteo and CC BY links on sunset routines and their preview. Fixed times should not show these links. Run `python scripts/rust_notices.py --check` and `python tests/contract/distribution.py` before packaging.

## Package checks in the Desktop workflow

- Windows runs the per-user installer in a temporary directory on a clean hosted runner. `tests/contract/setup.ps1` verifies the Start menu shortcut, installation record and startup without a Qt kit on PATH. It runs the uninstaller and checks that a file created after installation survives.
- Apple silicon and Intel builds create separate disk images. Each runner verifies the image, mounts it read-only, checks the Applications link and bundle signature, and starts the app from the image.
- Ubuntu installs the DEB with APT and starts the installed executable.

## Staging a release

Pushes and pull requests build and test the packages without retaining installers. To download a temporary CI bundle, run **Desktop** manually with **artifact**. These files expire after one day.

For a release, first create a draft named `vX.Y.Z` targeting the full commit SHA of `main`. The version must match `engine/Cargo.toml`. Run **Desktop** on that branch and select **draft**. Only this manual job can upload to the matching draft. It leaves existing assets intact and never publishes. Check the four jobs, verify each uploaded file, attach SHA256SUMS.txt and publish after review.

## Before distributing

1. Run all tests on Windows, macOS and Linux. Confirm the installed GUI starts without development libraries on PATH. Check the version in `engine/Cargo.toml`, the package labels and the displayed bundle version.
2. In a disposable OS account, save a fixed-time test routine. Close the GUI. Check that the expected program runs and that missing hardware records a failure. Update the app, verify the task path again and restore the previous package.
3. With permission and a test light, check ten independent changes and return control to the mobile app after each. Repeat with the phone app closed, in the background and in the foreground. Measure connection, write, readback and release separately.
4. Verify automatic closing, editing while active, overlapping starts, skipped days, clock changes, midnight, suspend and resume. Test an unreachable lamp before a scheduled start and an interrupted write. A process exit code alone cannot verify physical brightness.
5. Use synthetic device labels and locations in examples. Review dependencies, notices, project licensing, signing and notarization before any public release.
