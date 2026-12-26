import QtQuick
import "../../style"
import "../../components"
import QtQuick.Controls
import QtQuick.Layouts

Dialog {
    id: dlg
    objectName: "routineEditor"
    required property var host
    modal: true
    width: Math.min(540, host.width - 50)
    height: Math.min(665, host.height - 42)
    title: stored.id ? qsTr("Edit routine") : qsTr("New routine")
    property var stored: ({})
    property int days: 127
    property var location: null
    property string group: "fixed"
    property string prayer: "adhan"
    property int methodId: 3
    property int asrSchool: 0
    readonly property bool editingPrayer: host.modeKeys.indexOf(stored.mode) >= 3
    readonly property bool world: !!location && location.id.indexOf("geo:") === 0
    readonly property var groupKeys: host.offerPrayer || editingPrayer ? ["fixed", "sunrise", "sunset", "prayer"] : ["fixed", "sunrise", "sunset"]
    readonly property var groupLabels: host.modes.slice(0, 3).concat(groupKeys.length === 4 ? [qsTr("Prayer time")] : [])
    readonly property var methodIds: [3, 2, 5, 1]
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
        group = host.modeKeys.indexOf(stored.mode) >= 3 ? "prayer" : stored.mode;
        prayer = group === "prayer" ? stored.mode : "adhan";
        const ref = (stored.place || "").split(":");
        methodId = ref[0] === "aladhan" ? Number(ref[2]) : 3;
        asrSchool = ref[0] === "aladhan" ? Number(ref[3]) : 0;
        clock.text = stored.time;
        location = r ? (stored.district || stored.hint ? {
                id: stored.district || "",
                label: stored.hint || stored.district
            } : null) : (preferences.homeLocation.id ? preferences.homeLocation : null);
        picker.reset();
        days = stored.days;
        lights.currentIndex = Math.max(0, lightModes.indexOf(stored.light));
        amount.value = stored.value || 20;
        effect.currentIndex = Math.max(0, (stored.value || 1) - 1);
        end.currentIndex = stored.close === "manual" ? 0 : stored.close.startsWith("after:") ? 1 : 2;
        endMinutes.value = end.currentIndex === 1 ? Number(stored.close.slice(6)) : 60;
        endClock.text = end.currentIndex === 2 ? stored.close.slice(3) : "23:00";
        warning = "";
    }
    function clockText(value) {
        // The scheduler always takes ASCII HH:mm, including on Arabic keyboards.
        return value.replace(/[٠-٩]/g, digit => String(digit.charCodeAt(0) - 0x660));
    }
    function submit(preview) {
        const startTime = clockText(clock.text);
        const endTime = clockText(endClock.text);
        let timeRe = /^([01][0-9]|2[0-3]):[0-5][0-9]$/;
        if ((!preview && !nameBox.text.trim()) || !days) {
            warning = qsTr("Enter a name and select at least one day.");
            return;
        }
        if ((trigger.currentIndex === 0 && !timeRe.test(startTime)) || (end.currentIndex === 2 && !timeRe.test(endTime))) {
            warning = qsTr("Use a time in HH:mm format.");
            return;
        }
        let mode = group === "prayer" ? prayer : group;
        let district = location ? location.id : "";
        if (mode !== "fixed" && !district && !(stored.mode === mode && stored.place)) {
            warning = qsTr("Choose a city or district for this routine.");
            return;
        }
        let r = Object.assign({}, stored, {
            name: nameBox.text.trim(),
            mode: mode,
            time: startTime,
            days: days,
            district: group === "fixed" ? "" : district,
            hint: group === "fixed" || !location ? "" : location.label,
            place: world && group === "prayer" ? ["aladhan", district.slice(4), methodId, asrSchool].join(":") : district || group === "fixed" ? "" : stored.place,
            light: lightModes[lights.currentIndex],
            value: lights.currentIndex === 0 ? 0 : lights.currentIndex === 3 ? effect.effectId : amount.value,
            close: end.currentIndex === 0 ? "manual" : end.currentIndex === 1 ? "after:" + endMinutes.value : "at:" + endTime
        });
        warning = "";
        if (preview) {
            week.show(r, stored.id ? stored : null);
            return;
        }
        host.change({
            op: "save",
            routine: r
        }, function () {
            dlg.close();
        });
    }
    background: Rectangle {
        radius: 17
        color: Theme.card
        border.color: Theme.border
    }
    header: Label {
        text: dlg.title
        leftPadding: 24
        rightPadding: 24
        topPadding: 19
        bottomPadding: 12
        font.pixelSize: 23
        font.weight: Font.DemiBold
        color: Theme.text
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
                    objectName: "triggerGroup"
                    model: dlg.groupLabels
                    currentIndex: dlg.groupKeys.indexOf(dlg.group)
                    onActivated: i => dlg.group = dlg.groupKeys[i]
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
                visible: dlg.group === "prayer"
                Layout.fillWidth: true
                Label {
                    text: qsTr("Prayer")
                    font.weight: Font.DemiBold
                }
                StudioCombo {
                    objectName: "prayerTime"
                    Layout.fillWidth: true
                    Accessible.name: qsTr("Prayer")
                    model: (dlg.world ? [qsTr("Fajr")].concat(host.modes.slice(4)) : host.modes.slice(3))
                    currentIndex: host.modeKeys.indexOf(dlg.prayer) - 3
                    onActivated: i => dlg.prayer = host.modeKeys[i + 3]
                }
            }
            ColumnLayout {
                visible: dlg.group !== "fixed"
                Layout.fillWidth: true
                Label {
                    text: qsTr("Location")
                    font.weight: Font.DemiBold
                }
                LocationPicker {
                    id: picker
                    host: dlg.host
                    value: dlg.location
                    Layout.fillWidth: true
                    onPicked: place => dlg.location = place
                }
                SunsetCredit {
                    objectName: "editorSunsetCredit"
                    visible: dlg.group === "sunset"
                }
                Label {
                    visible: dlg.group === "prayer" && !!dlg.location
                    text: dlg.world ? qsTr("AlAdhan calculates this calendar for the selected city. A first download needs internet.") : qsTr("Source: Diyanet district calendar")
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: Theme.muted
                }
                Label {
                    visible: dlg.world && dlg.group === "prayer"
                    text: qsTr("Calculation method")
                    font.weight: Font.DemiBold
                }
                StudioCombo {
                    visible: dlg.world && dlg.group === "prayer"
                    Accessible.name: qsTr("Calculation method")
                    Layout.fillWidth: true
                    model: [qsTr("Muslim World League"), qsTr("North America (ISNA)"), qsTr("Egyptian General Authority of Survey"), qsTr("University of Islamic Sciences, Karachi")]
                    currentIndex: dlg.methodIds.indexOf(dlg.methodId)
                    onActivated: i => dlg.methodId = dlg.methodIds[i]
                }
                StudioCombo {
                    visible: dlg.world && dlg.group === "prayer" && dlg.prayer === "asr"
                    Accessible.name: qsTr("Asr calculation")
                    model: [qsTr("Asr · Standard"), qsTr("Asr · Hanafi")]
                    currentIndex: dlg.asrSchool
                    Layout.fillWidth: true
                    onActivated: i => dlg.asrSchool = i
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
                        id: day
                        required property int modelData
                        Layout.fillWidth: true
                        implicitWidth: 44
                        checkable: true
                        checked: !!(dlg.days & (1 << modelData))
                        text: Qt.locale(languages.current).standaloneDayName(modelData, Locale.ShortFormat)
                        contentItem: Label {
                            text: day.text
                            color: day.checked ? "#3d2b23" : Theme.muted
                            font.weight: day.checked ? Font.DemiBold : Font.Normal
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                        onClicked: dlg.days = dlg.days ^ (1 << modelData)
                        background: Rectangle {
                            radius: 7
                            color: parent.checked ? "#e7c5a6" : Theme.control
                            border.color: parent.activeFocus ? Theme.accent : Theme.border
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
                color: Theme.warning
            }
        }
    }
    WeeklyPlan {
        id: week
        host: dlg.host
    }
    footer: RowLayout {
        spacing: 9
        StudioButton {
            objectName: "previewRoutine"
            glyph: "calendar-days"
            compact: true
            text: qsTranslate("WeeklyPlan", "Next 7 days")
            onClicked: dlg.submit(true)
        }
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
            onClicked: dlg.submit(false)
        }
        Item {
            width: 8
        }
    }
}
