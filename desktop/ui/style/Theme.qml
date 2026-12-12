pragma Singleton
import QtQuick

QtObject {
    property int mode: 0
    readonly property SystemPalette system: SystemPalette {}
    readonly property bool dark: mode === 1 || (mode === 2 && system.window.hslLightness < 0.5)
    readonly property color canvas: dark ? "#191720" : "#f8f6f2"
    readonly property color rail: dark ? "#211e28" : "#f1ede8"
    readonly property color card: dark ? "#282531" : "#fffefb"
    readonly property color control: dark ? "#322e3b" : "#faf8f5"
    readonly property color hover: dark ? "#3c3744" : "#eee9e3"
    readonly property color selected: dark ? "#4b3e40" : "#e3d8ce"
    readonly property color border: dark ? "#443e4c" : "#e3ddd6"
    readonly property color text: dark ? "#f4edf4" : "#352e3b"
    readonly property color muted: dark ? "#c0b6c6" : "#6b6170"
    readonly property color accent: dark ? "#f1b888" : "#aa6846"
    readonly property color note: dark ? "#fac69b" : "#805033"
    readonly property color tint: dark ? "#49383a" : "#f7e5d3"
    readonly property color warning: dark ? "#ffe0cb" : "#80402c"
    readonly property color warningBg: dark ? "#4e302b" : "#fae6da"
}
