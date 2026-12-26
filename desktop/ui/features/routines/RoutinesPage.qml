import QtQuick
import "../../style"
import "../../components"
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
    function health(value) {
        return value === "missing" ? qsTr("A scheduled program is missing") : value === "other" ? qsTr("Uses another installation") : value === "unknown" ? qsTr("Check the scheduled task") : "";
    }
    function outcome(attempt) {
        if (!attempt)
            return "";
        const names = {
            confirmed: qsTr("Light confirmed"),
            started: qsTr("Transition started"),
            closed: qsTranslate("LightPage", "Light off"),
            failed: qsTr("Start failed"),
            unconfirmed: qsTr("Not confirmed")
        };
        return host.nextTime({
            next: attempt.at
        }) + " · " + (names[attempt.outcome] || "—");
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
                color: Theme.muted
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
                            color: tile.modelData.mode === "sunset" ? Theme.tint : Theme.tint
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
                                textFormat: Text.PlainText
                                Layout.fillWidth: true
                                horizontalAlignment: Text.AlignLeft
                                elide: Text.ElideRight
                                font.pixelSize: 20
                                font.weight: Font.DemiBold
                                color: Theme.text
                            }
                            Label {
                                Layout.fillWidth: true
                                wrapMode: Text.Wrap
                                text: [host.modes[host.modeKeys.indexOf(tile.modelData.mode)], view.weekdays(tile.modelData.days), tile.modelData.mode === "fixed" ? "" : tile.modelData.hint].filter(Boolean).join("  ·  ")
                                color: Theme.muted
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
                        text: tile.modelData.health === "other" || tile.modelData.health === "unknown" ? view.closing(tile.modelData) : view.light(tile.modelData) + "   ·   " + view.closing(tile.modelData)
                        color: Theme.text
                        wrapMode: Text.Wrap
                        Layout.fillWidth: true
                    }
                    Label {
                        Layout.fillWidth: true
                        wrapMode: Text.Wrap
                        text: qsTr("Next start") + "   " + host.nextTime(tile.modelData)
                        color: Theme.note
                        font.weight: Font.DemiBold
                    }
                    SunsetCredit {
                        visible: tile.modelData.mode === "sunset" && !!tile.modelData.next
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: text.length > 0
                        text: view.health(tile.modelData.health)
                        color: Theme.warning
                        wrapMode: Text.Wrap
                        font.weight: Font.DemiBold
                    }
                    Label {
                        Layout.fillWidth: true
                        visible: !!tile.modelData.lastAttempt
                        text: view.outcome(tile.modelData.lastAttempt)
                        color: Theme.muted
                        wrapMode: Text.Wrap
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
                            glyph: "calendar-days"
                            ToolTip.text: qsTranslate("WeeklyPlan", "Next 7 days")
                            onClicked: week.show(tile.modelData, tile.modelData)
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
    WeeklyPlan {
        id: week
        host: view.host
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
