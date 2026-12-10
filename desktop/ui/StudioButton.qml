import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Button {
    id: button
    property string glyph: ""
    property string kind: "normal"
    property bool compact: false
    hoverEnabled: true
    implicitHeight: compact ? 35 : 42
    implicitWidth: contentItem.implicitWidth + (text ? 30 : 20)
    font.pixelSize: 14
    font.weight: Font.DemiBold
    Accessible.name: text || ToolTip.text
    ToolTip.visible: hovered && ToolTip.text.length > 0
    ToolTip.delay: 500
    background: Rectangle {
        radius: 10
        color: !button.enabled ? "#ece9e8" : button.kind === "primary" ? (button.down ? "#aa6c4c" : button.hovered ? "#f6c79f" : "#f2b98e") : button.kind === "dark" ? (button.hovered ? "#51475c" : "#42394f") : button.kind === "nav" ? (button.hovered ? "#eee8e2" : "transparent") : button.hovered ? "#eee9e3" : "#faf8f5"
        border.width: button.activeFocus ? 2 : button.kind === "normal" ? 1 : 0
        border.color: button.activeFocus ? "#a56841" : "#dfd8d2"
    }
    contentItem: RowLayout {
        spacing: 8
        Item {
            Layout.fillWidth: true
        }
        Glyph {
            visible: button.glyph !== ""
            glyph: button.glyph
            tone: button.kind === "dark" ? "light" : "ink"
            Layout.preferredWidth: 17
            Layout.preferredHeight: 17
        }
        Text {
            visible: button.text !== ""
            text: button.text
            font: button.font
            color: !button.enabled ? "#928b86" : button.kind === "dark" ? "#fff8ef" : "#30293a"
            verticalAlignment: Text.AlignVCenter
        }
        Item {
            Layout.fillWidth: true
        }
    }
}
