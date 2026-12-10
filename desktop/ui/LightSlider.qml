import QtQuick
import QtQuick.Controls

Slider {
    id: slider
    property color railColor: "#e8e1d9"
    property color accent: "#ad704e"
    property bool spectrum: false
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
                color: "#f5bb76"
            }
            GradientStop {
                position: 0.47
                color: "#fff0d0"
            }
            GradientStop {
                position: 1
                color: "#a1c8f4"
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
        border.color: slider.activeFocus ? "#352e40" : "#fffdf9"
        border.width: 2
    }
}
