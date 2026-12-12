import QtQuick
import "../../style"
import "../../components"
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: page
    required property var host
    clip: true
    contentWidth: availableWidth
    property int lastTransfer: 0
    ColumnLayout {
        width: page.availableWidth
        spacing: 15
        Card {
            Layout.fillWidth: true
            implicitHeight: appearance.implicitHeight + 36
            RowLayout {
                id: appearance
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 19
                spacing: 10
                Glyph {
                    glyph: "palette"
                    tone: "accent"
                }
                Label {
                    text: qsTr("Appearance")
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                    Layout.fillWidth: true
                }
                StudioCombo {
                    objectName: "themePicker"
                    Accessible.name: qsTr("Appearance")
                    Layout.preferredWidth: Math.min(225, page.width * 0.44)
                    model: [qsTr("Light theme"), qsTr("Dark theme"), qsTr("System theme")]
                    currentIndex: preferences.theme
                    onActivated: i => preferences.theme = i
                }
            }
        }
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
                        onToggled: preferences.prayerPreference = checked ? 1 : 0
                    }
                }
                Label {
                    text: qsTr("Offer prayer times when creating a routine. Existing routines keep their schedule.")
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    color: Theme.muted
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
                        visible: !!preferences.homeLocation.id
                        text: qsTr("Clear")
                        onClicked: {
                            preferences.homeLocation = ({});
                            picker.reset();
                        }
                    }
                }
                Label {
                    text: qsTr("New sunrise, sunset and prayer routines start with this location. You can choose another city in each routine.")
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    color: Theme.muted
                }
                Label {
                    text: qsTr("Routine times and weekdays use this computer’s time zone.")
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                    color: Theme.muted
                }
                LocationPicker {
                    id: picker
                    host: page.host
                    Layout.fillWidth: true
                    value: preferences.homeLocation
                    onPicked: location => preferences.homeLocation = location
                }
            }
        }
        Card {
            Layout.fillWidth: true
            implicitHeight: transfer.implicitHeight + 38
            ColumnLayout {
                id: transfer
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 19
                spacing: 10
                Label {
                    text: qsTr("Settings file")
                    font.pixelSize: 18
                    font.weight: Font.DemiBold
                }
                Label {
                    text: qsTr("Import replaces your theme, scenes, default location and prayer preference. Lights and routines stay unchanged.")
                    color: Theme.muted
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                }
                RowLayout {
                    Layout.fillWidth: true
                    StudioButton {
                        text: qsTr("Export")
                        onClicked: page.lastTransfer = preferences.transfer(true, text)
                    }
                    StudioButton {
                        text: qsTr("Import")
                        onClicked: {
                            page.lastTransfer = preferences.transfer(false, text);
                            if (page.lastTransfer === 1)
                                picker.reset();
                        }
                    }
                    Label {
                        visible: page.lastTransfer !== 0
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        color: page.lastTransfer < 0 ? Theme.warning : Theme.note
                        text: page.lastTransfer < 0 ? qsTr("Check the settings file") : qsTr("Done")
                    }
                }
            }
        }
    }
}
