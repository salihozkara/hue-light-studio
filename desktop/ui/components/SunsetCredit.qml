import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../style"

RowLayout {
    id: credit
    property color ink: Theme.muted
    spacing: 5

    component SourceLink: AbstractButton {
        required property url destination
        implicitHeight: 22
        implicitWidth: contentItem.implicitWidth + 4
        Accessible.role: Accessible.Link
        onClicked: Qt.openUrlExternally(destination)

        contentItem: Label {
            text: parent.text
            font.family: parent.font.family
            font.pixelSize: 12
            font.underline: true
            color: credit.ink
            verticalAlignment: Text.AlignVCenter
            horizontalAlignment: Text.AlignHCenter
        }
        background: Rectangle {
            color: "transparent"
            radius: 3
            border.width: parent.visualFocus ? 1 : 0
            border.color: credit.ink
        }
        HoverHandler { cursorShape: Qt.PointingHandCursor }
    }

    SourceLink {
        text: "Open-Meteo"
        destination: "https://open-meteo.com/"
    }
    Label {
        text: "·"
        color: credit.ink
    }
    SourceLink {
        text: "CC BY 4.0"
        destination: "https://creativecommons.org/licenses/by/4.0/"
    }
}
