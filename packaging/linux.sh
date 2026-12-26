#!/bin/sh
set -eu
build=${1:-build}
out=${2:-dist}
stage=$(mktemp -d)
mkdir -p "$out" "$stage/usr/lib/hue-light-studio" "$stage/usr/share/applications" "$stage/usr/share/icons/hicolor/scalable/apps" "$stage/usr/share/doc/hue-light-studio" "$stage/DEBIAN"
install -m755 "$build/Hue Light Studio" "$stage/usr/lib/hue-light-studio/hue-light-studio"
install -m755 "$build/lumen-engine" "$stage/usr/lib/hue-light-studio/lumen-engine"
install -m644 packaging/hue-light-studio.desktop "$stage/usr/share/applications/"
install -m644 desktop/ui/mark.svg "$stage/usr/share/icons/hicolor/scalable/apps/hue-light-studio.svg"
install -m644 LICENSE "$stage/usr/share/doc/hue-light-studio/copyright"
manual="$stage/usr/share/doc/hue-light-studio"
cp LICENSE README*.md CONTRIBUTING*.md "$manual/"
cp -R docs licenses "$manual/"
cat > "$stage/DEBIAN/control" <<EOF
Package: hue-light-studio
Version: $(cat "$build/version.txt")
Architecture: $(dpkg --print-architecture)
Maintainer: Hue Light Studio contributors <maintainers@example.invalid>
Description: Desktop Bluetooth lighting control and routines
Depends: libqt6widgets6, libqt6quickcontrols2-6, libqt6svg6, qt6-qpa-plugins, qml6-module-qtquick, qml6-module-qtquick-layouts, qml6-module-qtquick-window, qml6-module-qtquick-controls, qml6-module-qtquick-templates, qml6-module-qtqml-workerscript, libdbus-1-3, bluez, curl, systemd
EOF
dpkg-deb --root-owner-group --build "$stage" "$out/Hue-Light-Studio-Ubuntu-24.04-$(dpkg --print-architecture).deb"
