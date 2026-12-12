import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: view
    required property var host
    contentWidth: availableWidth
    clip: true
    property var deleting: null
    function weekdays(n) {
        if (n === 127)
            return qsTr("Every day");
        return [1, 2, 3, 4, 5, 6, 7].filter(i => n & (1 << (i % 7))).map(i => Qt.locale(languages.current).standaloneDayName(i % 7, Locale.ShortFormat)).join(" · ");
    }
    function light(r) {
        return r.light === "brightness" ? r.value + "%" : r.light === "effect" ? host.effects[r.value] : r.light === "fade-minutes" ? qsTr("Brighten over %1 min").arg(r.value) : qsTr("Last light setting");
    }
    function closing(r) {
        return r.close === "manual" ? qsTr("Manual off") : r.close.startsWith("after:") ? qsTr("Off after %1 min").arg(r.close.slice(6)) : qsTr("Off at %1").arg(r.close.slice(3));
    }
    ColumnLayout {
        width: view.availableWidth
        spacing: 13
        Card {
            visible: host.rules.length === 0
            Layout.fillWidth: true
            implicitHeight: 120
            Label {
                anchors.centerIn: parent
                text: qsTr("Your routines will appear here.")
                color: "#675f69"
            }
        }
        Repeater {
            model: host.rules
            delegate: Card {
                id: tile
                required property var modelData
                Layout.fillWidth: true
                implicitHeight: contents.implicitHeight + 36
                ColumnLayout {
                    id: contents
                    anchors.left: parent.left
                    anchors.right: parent.right
                    anchors.verticalCenter: parent.verticalCenter
                    anchors.margins: 19
                    spacing: 10
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 13
                        Rectangle {
                            Layout.preferredWidth: 45
                            Layout.preferredHeight: 45
                            radius: 13
                            color: tile.modelData.mode === "sunset" ? "#eae1ef" : "#f7e5d3"
                            Glyph {
                                anchors.centerIn: parent
                                glyph: tile.modelData.mode === "sunset" ? "sunset" : tile.modelData.mode === "fixed" ? "clock-3" : "sunrise"
                                tone: "accent"
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: 2
                            Label {
                                text: tile.modelData.name
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignLeft
                                elide: Text.ElideRight
                                font.pixelSize: 20
                                font.weight: Font.DemiBold
                                color: "#352e3b"
                            }
                            Label {
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                text: [host.modes[host.modeKeys.indexOf(tile.modelData.mode)], view.weekdays(tile.modelData.days), tile.modelData.mode === "fixed" ? "" : tile.modelData.hint].filter(Boolean).join("  ·  ")
                                color: "#736a74"
                                font.pixelSize: 13
                            }
                        }
                        Switch {
                            checked: tile.modelData.enabled
                            enabled: !host.ruleBusy
                            Accessible.name: qsTr("Enable routine")
                            onClicked: host.change({
                                op: "routineAction",
                                id: tile.modelData.id,
                                action: checked ? "Enable" : "Disable"
                            })
                        }
                    }
                    Label {
                        text: view.light(tile.modelData) + "   ·   " + view.closing(tile.modelData)
                        color: "#504554"
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: qsTr("Next start") + "   " + host.nextTime(tile.modelData)
                        color: "#775e50"
                        font.weight: Font.DemiBold
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        StudioButton {
                            compact: true
                            text: qsTr("Edit")
                            glyph: "pencil"
                            enabled: !host.ruleBusy
                            onClicked: host.openEditor(tile.modelData)
                        }
                        StudioButton {
                            compact: true
                            visible: tile.modelData.enabled && (!!tile.modelData.next || !!tile.modelData.skip)
                            text: tile.modelData.skip ? qsTr("Undo skip") : qsTr("Skip next")
                            glyph: tile.modelData.skip ? "undo-2" : "skip-forward"
                            enabled: !host.ruleBusy
                            onClicked: host.change({
                                op: "routineAction",
                                id: tile.modelData.id,
                                action: tile.modelData.skip ? "UndoSkip" : "Skip",
                                expected: tile.modelData.skip || tile.modelData.next
                            })
                        }
                        Item {
                            Layout.fillWidth: true
                        }
                        StudioButton {
                            compact: true
                            glyph: "trash-2"
                            ToolTip.text: qsTr("Delete routine")
                            enabled: !host.ruleBusy
                            onClicked: {
                                view.deleting = tile.modelData;
                                confirm.open();
                            }
                        }
                    }
                }
            }
        }
    }
    Dialog {
        id: confirm
        modal: true
        anchors.centerIn: Overlay.overlay
        title: qsTr("Delete routine?")
        footer: DialogButtonBox {
            StudioButton {
                text: qsTr("Cancel")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
            StudioButton {
                text: qsTr("Delete routine")
                DialogButtonBox.buttonRole: DialogButtonBox.AcceptRole
            }
        }
        Label {
            text: view.deleting ? view.deleting.name : ""
        }
        onAccepted: host.change({
            op: "routineAction",
            id: view.deleting.id,
            action: "Delete"
        })
    }
}
