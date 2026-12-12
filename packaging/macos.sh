#!/bin/sh
set -eu
build=${1:-build}
out=${2:-dist}
mkdir -p "$out"
stage=$(mktemp -d)
cmake --install "$build" --prefix "$stage"
app="$stage/Hue Light Studio.app"
macdeployqt "$app" "-qmldir=$(pwd)/desktop/ui" -always-overwrite
mkdir -p "$app/Contents/Resources/notices"
cp licenses/* "$app/Contents/Resources/notices/"
codesign --force --deep --sign - "$app"
base="$out/Hue-Light-Studio-macOS-$(uname -m)"
ditto -c -k --keepParent "$app" "$base.zip"

ln -s /Applications "$stage/Applications"
hdiutil create -ov -volname "Hue Light Studio" -srcfolder "$stage" -fs HFS+ -format UDZO "$base.dmg"
hdiutil verify "$base.dmg"
mount=$(mktemp -d)
hdiutil attach -readonly -nobrowse -mountpoint "$mount" "$base.dmg"
trap 'hdiutil detach "$mount"' EXIT
test "$(readlink "$mount/Applications")" = /Applications
installed="$mount/Hue Light Studio.app"
codesign --verify --deep --strict "$installed"
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$installed/Contents/MacOS/Hue Light Studio" --smoke-test
