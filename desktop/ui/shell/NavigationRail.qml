import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../components"
import "../style"

Rectangle {
    id: shell
    required property var host
    required property string latin
    required property string arabic
    objectName: "sidebar"
    anchors.left: parent.left
    anchors.top: parent.top
    anchors.bottom: parent.bottom
    width: shell.host.width < 980 ? 188 : 205
    color: Theme.rail
    Rectangle {
        anchors.right: parent.right
        width: 1
        height: parent.height
        color: Theme.border
    }
    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 17
        spacing: 8
        RowLayout {
            Layout.fillWidth: true
            Layout.topMargin: 15
            Layout.bottomMargin: 37
            spacing: 9
            Image {
                objectName: "studioMark"
                source: "image://light/mark/" + shell.host.iconColor.toString().slice(1)
                cache: false
                Layout.preferredWidth: 34
                Layout.preferredHeight: 34
                sourceSize: Qt.size(68, 68)
            }
            Label {
                text: "Light Studio"
                font.family: shell.latin
                font.pixelSize: shell.host.width < 980 ? 16 : 20
                font.weight: Font.DemiBold
                color: Theme.text
            }
        }
        Repeater {
            model: [
                {
                    g: "lightbulb",
                    s: qsTranslate("Main", "Light")
                },
                {
                    g: "clock-3",
                    s: qsTranslate("Main", "Routines")
                },
                {
                    g: "bluetooth",
                    s: qsTranslate("Main", "Devices")
                },
                {
                    g: "settings-2",
                    s: qsTranslate("Main", "Settings")
                }
            ]
            delegate: Button {
                id: nav
                required property int index
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: 46
                Accessible.name: modelData.s
                hoverEnabled: true
                onClicked: {
                    shell.host.page = index;
                    if (index === 1)
                        shell.host.routines();
                }
                background: Rectangle {
                    radius: 11
                    color: shell.host.page === nav.index ? Theme.selected : nav.hovered ? Theme.hover : "transparent"
                    border.width: nav.activeFocus ? 2 : 0
                    border.color: Theme.accent
                }
                contentItem: RowLayout {
                    spacing: 11
                    Item {
                        width: 3
                    }
                    Glyph {
                        glyph: nav.modelData.g
                        Rectangle {
                            visible: nav.modelData.g === "lightbulb" && !!shell.host.state && shell.host.state.on
                            z: -1
                            anchors.horizontalCenter: parent.horizontalCenter
                            y: parent.height / 12
                            width: parent.width / 2
                            height: width
                            radius: width / 2
                            color: shell.host.lampColor
                        }
                    }
                    Label {
                        text: nav.modelData.s
                        font.pixelSize: shell.host.width < 980 ? 13 : 15
                        elide: Text.ElideRight
                        font.weight: shell.host.page === nav.index ? Font.DemiBold : Font.Normal
                        color: Theme.text
                        Layout.fillWidth: true
                    }
                }
            }
        }
        Item {
            Layout.fillHeight: true
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 8
            Glyph {
                glyph: "languages"
                visible: shell.host.width >= 980
                Layout.preferredWidth: 16
                Layout.preferredHeight: 16
            }
            LanguagePicker {
                Layout.fillWidth: true
                Accessible.name: qsTranslate("Main", "Language")
                latinFamily: shell.latin
                arabicFamily: shell.arabic
            }
        }
    }
}
