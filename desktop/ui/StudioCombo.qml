import QtQuick
import QtQuick.Controls

ComboBox {
    id: combo
    implicitHeight: 39
    leftPadding: 13
    rightPadding: 31
    font.pixelSize: 14
    hoverEnabled: true
    contentItem: Text {
        text: combo.displayText
        font: combo.font
        color: combo.enabled ? "#423848" : "#807783"
        elide: Text.ElideRight
        verticalAlignment: Text.AlignVCenter
    }
    indicator: Glyph {
        glyph: "chevron-right"
        rotation: combo.popup.visible ? -90 : 90
        width: 14
        height: 14
        x: combo.width - width - 11
        y: (combo.height - height) / 2
    }
    background: Rectangle {
        color: combo.down ? "#e9e2d9" : combo.hovered ? "#f1ece6" : "#faf7f3"
        border.width: combo.activeFocus ? 2 : 1
        border.color: combo.activeFocus ? "#956b4b" : "#dbd3ca"
        radius: 9
    }
}
