import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: page
    required property var host
    clip: true
    contentWidth: availableWidth
    ColumnLayout {
        width: page.availableWidth
        spacing: 15
        Card {
            Layout.fillWidth: true
            implicitHeight: prefs.implicitHeight + 40
            ColumnLayout {
                id: prefs
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 20
                spacing: 9
                RowLayout {
                    Layout.fillWidth: true
                    Glyph {
                        glyph: "clock-3"
                        tone: "accent"
                    }
                    Label {
                        text: qsTr("Prayer times")
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    Switch {
                        objectName: "prayerVisibility"
                        checked: host.offerPrayer
                        Accessible.name: qsTr("Show prayer times in new routines")
                        onToggled: studio.prayerPreference = checked ? 1 : 0
                    }
                }
                Label {
                    text: qsTr("Offer prayer times when creating a routine. Existing routines keep their schedule.")
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    color: "#6d646b"
                }
            }
        }
        Card {
            Layout.fillWidth: true
            implicitHeight: places.implicitHeight + 40
            ColumnLayout {
                id: places
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 20
                spacing: 10
                RowLayout {
                    Layout.fillWidth: true
                    Label {
                        text: qsTr("Default location")
                        font.pixelSize: 18
                        font.weight: Font.DemiBold
                        Layout.fillWidth: true
                    }
                    StudioButton {
                        compact: true
                        visible: !!studio.homeLocation.id
                        text: qsTr("Clear")
                        onClicked: {
                            studio.homeLocation = ({});
                            picker.reset();
                        }
                    }
                }
                Label {
                    text: qsTr("New sunrise, sunset and prayer routines start with this location. You can choose another city in each routine.")
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    color: "#6d646b"
                }
                Label {
                    text: qsTr("Routine times and weekdays use this computer’s time zone.")
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    color: "#6d646b"
                }
                LocationPicker {
                    id: picker
                    host: page.host
                    Layout.fillWidth: true
                    value: studio.homeLocation
                    onPicked: location => studio.homeLocation = location
                }
            }
        }
    }
}
