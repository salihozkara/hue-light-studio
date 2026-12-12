import QtQuick
import "../style"
import QtQuick.Controls

Slider {
    id: slider
    LayoutMirroring.enabled: false
    property color railColor: Theme.border
    property color accent: Theme.accent
    property bool spectrum: false
    readonly property color warmWhite: "#f5bb76"
    readonly property color neutralWhite: "#fff0d0"
    readonly property color coolWhite: "#a1c8f4"
    readonly property real midpoint: 0.47
    function spectrumColor(amount) {
        const t = Math.min(1, Math.max(0, (amount - from) / (to - from)));
        const base = t < midpoint ? warmWhite : neutralWhite;
        const target = t < midpoint ? neutralWhite : coolWhite;
        const weight = t < midpoint ? t / midpoint : (t - midpoint) / (1 - midpoint);
        return Qt.tint(base, Qt.rgba(target.r, target.g, target.b, weight));
    }
    signal committed(real amount)
    live: true
    stepSize: 1
    implicitHeight: 35
    leftPadding: 9
    rightPadding: 9
    onMoved: keyboardDelay.restart()
    onPressedChanged: if (!pressed) {
        keyboardDelay.stop();
        committed(value);
    }
    Timer {
        id: keyboardDelay
        interval: 150
        onTriggered: if (!slider.pressed)
            slider.committed(slider.value)
    }
    background: Rectangle {
        x: slider.leftPadding
        y: slider.topPadding + slider.availableHeight / 2 - height / 2
        width: slider.availableWidth
        height: slider.spectrum ? 9 : 6
        radius: height / 2
        color: slider.railColor
        gradient: slider.spectrum ? spectrumGradient : null
        Gradient {
            id: spectrumGradient
            orientation: Gradient.Horizontal
            GradientStop {
                position: 0
                color: slider.warmWhite
            }
            GradientStop {
                position: slider.midpoint
                color: slider.neutralWhite
            }
            GradientStop {
                position: 1
                color: slider.coolWhite
            }
        }
        Rectangle {
            visible: !slider.spectrum
            width: slider.visualPosition * parent.width
            height: parent.height
            radius: height / 2
            color: slider.accent
        }
    }
    handle: Rectangle {
        x: slider.leftPadding + slider.visualPosition * slider.availableWidth - width / 2
        y: slider.topPadding + slider.availableHeight / 2 - height / 2
        width: 18
        height: 18
        radius: 9
        color: slider.spectrum ? "#ffffff" : slider.accent
        border.color: slider.activeFocus ? "#352e40" : Theme.card
        border.width: 2
    }
}
