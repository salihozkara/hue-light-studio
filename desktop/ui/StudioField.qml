import QtQuick
import QtQuick.Controls

TextField {
    id: field
    implicitHeight: 39
    leftPadding: 11
    rightPadding: 10
    color: "#3b3343"
    placeholderTextColor: "#817783"
    selectionColor: "#ebcbae"
    selectedTextColor: "#302835"
    background: Rectangle {
        radius: 8
        color: "#fffdfb"
        border.color: field.activeFocus ? "#9c6944" : "#dcd4ca"
        border.width: field.activeFocus ? 2 : 1
    }
}
