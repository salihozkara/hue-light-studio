import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: view
    required property var host
    contentWidth: availableWidth
    clip: true
    property var picked: null
    ColumnLayout {
        width: view.availableWidth
        spacing: 15
        Card {
            Layout.fillWidth: true
            implicitHeight: 94
            RowLayout {
                anchors.fill: parent
                anchors.margins: 20
                spacing: 15
                Rectangle {
                    width: 47
                    height: 47
                    radius: 13
                    color: "#eee6de"
                    Glyph {
                        anchors.centerIn: parent
                        glyph: "lightbulb"
                    }
                }
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 3
                    Label {
                        text: qsTr("Selected light")
                        color: "#786d78"
                        font.pixelSize: 12
                    }
                    Label {
                        text: host.lamp ? host.lamp.name : qsTr("No light selected")
                        horizontalAlignment: Text.AlignLeft
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                        font.pixelSize: 20
                        font.weight: Font.DemiBold
                    }
                }
                StudioButton {
                    glyph: "radio"
                    kind: "primary"
                    text: host.scanning ? qsTr("Scanning…") : qsTr("Scan nearby")
                    enabled: !host.scanning
                    onClicked: host.scan()
                }
            }
        }
        Card {
            visible: host.found.length > 0
            Layout.fillWidth: true
            implicitHeight: results.implicitHeight + 38
            ColumnLayout {
                id: results
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 19
                spacing: 10
                Label {
                    text: qsTr("Nearby lights")
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                Repeater {
                    model: host.found
                    delegate: RowLayout {
                        required property var modelData
                        Layout.fillWidth: true
                        Glyph {
                            glyph: "bluetooth"
                        }
                        Label {
                            text: modelData.name
                            Layout.fillWidth: true
                        }
                        StudioButton {
                            text: qsTr("Connect")
                            enabled: !host.pairing && !host.sending
                            onClicked: host.choose(modelData, false)
                        }
                        StudioButton {
                            text: qsTr("Pair")
                            kind: "primary"
                            enabled: !host.pairing && !host.sending
                            onClicked: host.choose(modelData, true)
                        }
                    }
                }
            }
        }
        Card {
            Layout.fillWidth: true
            implicitHeight: guide.implicitHeight + 44
            ColumnLayout {
                id: guide
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 21
                spacing: 16
                Label {
                    text: qsTr("First-time pairing")
                    font.pixelSize: 20
                    font.weight: Font.DemiBold
                    color: "#3a3141"
                }
                Repeater {
                    model: [qsTr("Power the light and turn on Bluetooth on this computer."), qsTr("In the Hue mobile app, open Settings → Voice assistants → Amazon Alexa or Google Home → Make discoverable."), qsTr("Scan nearby, select your light by name and choose Pair. Accept the system prompt if one appears."), qsTr("If the light is already paired, use Connect. You can keep using the mobile app after each command.")]
                    delegate: RowLayout {
                        required property int index
                        required property string modelData
                        spacing: 12
                        Layout.fillWidth: true
                        Rectangle {
                            Layout.preferredWidth: 25
                            Layout.preferredHeight: 25
                            radius: 12
                            color: "#f2e5d8"
                            Label {
                                anchors.centerIn: parent
                                text: index + 1
                                color: "#754c35"
                                font.weight: Font.DemiBold
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            text: modelData
                            wrapMode: Text.Wrap
                            color: "#544b57"
                        }
                    }
                }
            }
        }
    }
}
