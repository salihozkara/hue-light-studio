import QtQuick
import "../style"
import QtQuick.Controls

TextField {
    id: field
    implicitHeight: 39
    leftPadding: 11
    rightPadding: 10
    color: Theme.text
    placeholderTextColor: Theme.muted
    selectionColor: "#ebcbae"
    selectedTextColor: "#302835"
    background: Rectangle {
        radius: 8
        color: Theme.card
        border.color: field.activeFocus ? Theme.accent : Theme.border
        border.width: field.activeFocus ? 2 : 1
    }
}
