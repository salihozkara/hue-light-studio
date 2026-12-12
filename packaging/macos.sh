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
QT_QPA_PLATFORM=offscreen QT_QUICK_BACKEND=software "$app/Contents/MacOS/Hue Light Studio" --smoke-test
ditto -c -k --keepParent "$app" "$out/Hue-Light-Studio-macOS-$(uname -m).zip"
