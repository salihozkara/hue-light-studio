import QtQuick
import "../style"
import QtQuick.Controls

ComboBox {
    id: combo
    implicitHeight: 39
    leftPadding: mirrored ? 31 : 13
    rightPadding: mirrored ? 13 : 31
    font.pixelSize: 14
    hoverEnabled: true
    contentItem: Text {
        text: combo.displayText
        font: combo.font
        color: combo.enabled ? Theme.text : Theme.muted
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    indicator: Glyph {
        glyph: "chevron-right"
        rotation: combo.popup.visible ? -90 : 90
        width: 14
        height: 14
        x: combo.mirrored ? 11 : combo.width - width - 11
        y: (combo.height - height) / 2
    }
    background: Rectangle {
        color: combo.down ? Theme.hover : combo.hovered ? Theme.hover : Theme.control
        border.width: combo.activeFocus ? 2 : 1
        border.color: combo.activeFocus ? Theme.accent : Theme.border
        radius: 9
    }
}
