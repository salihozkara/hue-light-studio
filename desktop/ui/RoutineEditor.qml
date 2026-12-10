import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: dlg
    required property var host
    modal: true
    width: Math.min(540, host.width - 50)
    height: Math.min(665, host.height - 42)
    title: stored.id ? qsTr("Edit routine") : qsTr("New routine")
    property var stored: ({})
    property int days: 127
    property string selectedDistrict: ""
    property string selectedLabel: ""
    property var matches: []
    property int searchVersion: 0
    property string warning: ""
    property var lightModes: ["last", "brightness", "fade-minutes", "effect"]
    function start(r) {
        stored = r ? Object.assign({}, r) : {
            id: "",
            name: "",
            enabled: true,
            mode: "fixed",
            time: "07:00",
            district: "",
            hint: "",
            place: "",
            days: 127,
            close: "after:60",
            light: "last",
            value: 0,
            next: null,
            skip: null
        };
        nameBox.text = stored.name;
        trigger.currentIndex = Math.max(0, host.modeKeys.indexOf(stored.mode));
        clock.text = stored.time;
        selectedDistrict = stored.district;
        selectedLabel = stored.hint || "";
        search.text = "";
        matches = [];
        days = stored.days;
        lights.currentIndex = Math.max(0, lightModes.indexOf(stored.light));
        amount.value = stored.value || 20;
        effect.currentIndex = Math.max(0, (stored.value || 1) - 1);
        end.currentIndex = stored.close === "manual" ? 0 : stored.close.startsWith("after:") ? 1 : 2;
        endMinutes.value = end.currentIndex === 1 ? Number(stored.close.slice(6)) : 60;
        endClock.text = end.currentIndex === 2 ? stored.close.slice(3) : "23:00";
        warning = "";
    }
    function searchPlaces() {
        let version = ++searchVersion;
        if (search.text.trim().length < 2) {
            matches = [];
            return;
        }
        host.request({
            op: "districts",
            query: search.text.trim()
        }, function (ok, rows) {
            if (version === searchVersion && ok)
                matches = rows || [];
        });
    }
    function save() {
        let timeRe = /^([01][0-9]|2[0-3]):[0-5][0-9]$/;
        if (!nameBox.text.trim() || !days) {
            warning = qsTr("Enter a name and select at least one day.");
            return;
        }
        if ((trigger.currentIndex === 0 && !timeRe.test(clock.text)) || (end.currentIndex === 2 && !timeRe.test(endClock.text))) {
            warning = qsTr("Use a time in HH:mm format.");
            return;
        }
        let mode = host.modeKeys[trigger.currentIndex];
        if (mode !== "fixed" && !selectedDistrict && !(stored.mode === mode && stored.place)) {
            warning = qsTr("Select a district from the search results.");
            return;
        }
        let r = Object.assign({}, stored, {
            name: nameBox.text.trim(),
            mode: mode,
            time: clock.text,
            days: days,
            district: selectedDistrict,
            hint: selectedLabel,
            light: lightModes[lights.currentIndex],
            value: lights.currentIndex === 0 ? 0 : lights.currentIndex === 3 ? effect.effectId : amount.value,
            close: end.currentIndex === 0 ? "manual" : end.currentIndex === 1 ? "after:" + endMinutes.value : "at:" + endClock.text
        });
        warning = "";
        host.change({
            op: "save",
            routine: r
        }, function () {
            dlg.close();
        });
    }
    background: Rectangle {
        radius: 17
        color: "#fbf9f5"
        border.color: "#dfd6cd"
    }
    header: Label {
        text: dlg.title
        leftPadding: 24
        topPadding: 19
        bottomPadding: 12
        font.pixelSize: 23
        font.weight: Font.DemiBold
        color: "#382f40"
    }
    contentItem: ScrollView {
        id: scroll
        clip: true
        contentWidth: availableWidth
        ColumnLayout {
            width: scroll.availableWidth
            spacing: 9
            Label {
                text: qsTr("Routine name")
                font.weight: Font.DemiBold
            }
            StudioField {
                id: nameBox
                maximumLength: 60
                Layout.fillWidth: true
                Accessible.name: qsTr("Routine name")
                placeholderText: qsTr("e.g. Evening reading")
            }
            Label {
                text: qsTr("Start")
                font.weight: Font.DemiBold
            }
            RowLayout {
                Layout.fillWidth: true
                StudioCombo {
                    id: trigger
                    model: host.modes
                    Layout.fillWidth: true
                    Accessible.name: qsTr("Trigger")
                }
                StudioField {
                    id: clock
                    visible: trigger.currentIndex === 0
                    Layout.preferredWidth: 90
                    maximumLength: 5
                    Accessible.name: qsTr("Start time")
                }
            }
            ColumnLayout {
                visible: trigger.currentIndex !== 0
                Layout.fillWidth: true
                spacing: 5
                Label {
                    text: dlg.selectedLabel || (dlg.selectedDistrict || qsTr("District"))
                    font.weight: Font.DemiBold
                }
                StudioField {
                    id: search
                    Layout.fillWidth: true
                    placeholderText: qsTr("Search district or province")
                    onTextEdited: debounce.restart()
                }
                Timer {
                    id: debounce
                    interval: 180
                    onTriggered: dlg.searchPlaces()
                }
                StudioCombo {
                    visible: dlg.matches.length > 0
                    model: dlg.matches
                    textRole: "label"
                    Layout.fillWidth: true
                    currentIndex: -1
                    displayText: currentIndex < 0 ? qsTr("Select a district") : currentText
                    onActivated: i => {
                        dlg.selectedDistrict = dlg.matches[i].id;
                        dlg.selectedLabel = dlg.matches[i].label;
                        dlg.matches = [];
                        search.text = "";
                    }
                }
            }
            Label {
                text: qsTr("Days")
                font.weight: Font.DemiBold
            }
            RowLayout {
                Layout.fillWidth: true
                spacing: 3
                Repeater {
                    model: [1, 2, 3, 4, 5, 6, 0]
                    delegate: Button {
                        required property int modelData
                        Layout.fillWidth: true
                        implicitWidth: 44
                        checkable: true
                        checked: !!(dlg.days & (1 << modelData))
                        text: Qt.locale(studio.language).standaloneDayName(modelData, Locale.ShortFormat)
                        onClicked: dlg.days = dlg.days ^ (1 << modelData)
                        background: Rectangle {
                            radius: 7
                            color: parent.checked ? "#e7c5a6" : "#f2ede7"
                            border.color: parent.activeFocus ? "#845d48" : "#d9cfc4"
                        }
                    }
                }
            }
            Label {
                text: qsTr("Light action")
                font.weight: Font.DemiBold
            }
            RowLayout {
                Layout.fillWidth: true
                StudioCombo {
                    id: lights
                    model: [qsTr("Last light setting"), qsTr("Brightness (%)"), qsTr("Gradually brighten (min)"), qsTr("Effect")]
                    Layout.fillWidth: true
                }
                SpinBox {
                    id: amount
                    visible: lights.currentIndex === 1 || lights.currentIndex === 2
                    from: 1
                    to: lights.currentIndex === 2 ? 60 : 100
                    editable: true
                }
                StudioCombo {
                    id: effect
                    visible: lights.currentIndex === 3
                    model: host.effects.slice(1)
                    property int effectId: currentIndex + 1
                    Layout.preferredWidth: 122
                }
            }
            Label {
                text: qsTr("Turn off")
                font.weight: Font.DemiBold
            }
            RowLayout {
                Layout.fillWidth: true
                StudioCombo {
                    id: end
                    model: [qsTr("Manually"), qsTr("After a duration (min)"), qsTr("At a fixed time")]
                    Layout.fillWidth: true
                }
                SpinBox {
                    id: endMinutes
                    visible: end.currentIndex === 1
                    from: 1
                    to: 1439
                    editable: true
                }
                StudioField {
                    id: endClock
                    visible: end.currentIndex === 2
                    maximumLength: 5
                    Layout.preferredWidth: 90
                }
            }
            Label {
                visible: !!dlg.warning || !!host.problem
                text: dlg.warning || host.problem
                wrapMode: Text.Wrap
                Layout.fillWidth: true
                color: "#944b30"
            }
        }
    }
    footer: RowLayout {
        spacing: 9
        Item {
            Layout.fillWidth: true
        }
        StudioButton {
            text: qsTr("Cancel")
            onClicked: dlg.close()
        }
        StudioButton {
            text: qsTr("Save routine")
            kind: "primary"
            enabled: !host.ruleBusy
            onClicked: dlg.save()
        }
        Item {
            width: 8
        }
    }
}
