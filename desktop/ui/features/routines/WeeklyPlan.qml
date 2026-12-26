import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../components"
import "../../style"

Dialog {
    id: plan
    objectName: "weeklyPlan"
    required property var host
    anchors.centerIn: Overlay.overlay
    width: Math.min(552, host.width - 56)
    height: Math.min(590, host.height - 42)
    modal: true
    title: qsTr("Next 7 days")
    property var rows: []
    property int generation: 0
    property bool sunset: false
    property bool loading: false
    property string failure: ""
    onClosed: ++generation
    function show(rule, original) {
        const token = ++generation;
        const peers = host.rules.filter(r => r.enabled && r.id !== rule.id).map(r => ({
                    id: r.id,
                    name: r.name,
                    close: r.close,
                    upcoming: r.upcoming || [],
                    nextOff: r.nextOff || null
                }));
        sunset = rule.mode === "sunset";
        rows = [];
        loading = true;
        failure = "";
        open();
        host.request({
            op: "preview",
            routine: rule,
            original: original,
            peers: peers
        }, function (ok, data, message) {
            if (token !== generation)
                return;
            loading = false;
            if (ok)
                rows = data;
            else
                failure = message || qsTr("Could not calculate times");
        });
    }
    header: Label {
        text: plan.title
        color: Theme.text
        font.pixelSize: 22
        font.weight: Font.DemiBold
        leftPadding: 20
        rightPadding: 20
        topPadding: 16
    }
    leftPadding: 20
    rightPadding: 20
    background: Rectangle {
        color: Theme.card
        radius: 16
        border.color: Theme.border
    }
    contentItem: ScrollView {
        id: scroll
        clip: true
        contentWidth: availableWidth
        ColumnLayout {
            width: scroll.availableWidth
            spacing: 8
            Label {
                text: qsTranslate("SettingsPage", "Routine times and weekdays use this computer’s time zone.")
                Layout.fillWidth: true
                wrapMode: Text.Wrap
                color: Theme.muted
            }
            SunsetCredit {
                objectName: "weeklySunsetCredit"
                visible: plan.sunset && plan.rows.length > 0
            }
            BusyIndicator {
                running: plan.loading
                visible: running
                Layout.alignment: Qt.AlignHCenter
            }
            Label {
                visible: !plan.loading && !plan.rows.length
                text: plan.failure || qsTr("No starts this week")
                textFormat: Text.PlainText
                color: plan.failure ? Theme.warning : Theme.muted
                wrapMode: Text.WrapAnywhere
                Layout.fillWidth: true
            }
            Repeater {
                model: plan.rows
                delegate: Rectangle {
                    required property var modelData
                    Layout.fillWidth: true
                    implicitHeight: day.implicitHeight + 22
                    radius: 12
                    color: modelData.conflicts.length ? Theme.warningBg : Theme.control
                    ColumnLayout {
                        id: day
                        anchors.left: parent.left
                        anchors.right: parent.right
                        anchors.margins: 13
                        anchors.verticalCenter: parent.verticalCenter
                        RowLayout {
                            Layout.fillWidth: true
                            Label {
                                text: Qt.locale(languages.current).toString(new Date(modelData.start), "ddd, d MMM")
                                font.weight: Font.DemiBold
                                Layout.fillWidth: true
                            }
                            Label {
                                text: modelData.start.slice(11, 16)
                                font.pixelSize: 17
                                font.weight: Font.DemiBold
                            }
                            Label {
                                text: modelData.end ? "–  " + modelData.end.slice(11, 16) + (modelData.start.slice(0, 10) === modelData.end.slice(0, 10) ? "" : " (+1)") : qsTranslate("RoutinesPage", "Manual off")
                                color: Theme.muted
                            }
                        }
                        Label {
                            Layout.fillWidth: true
                            visible: modelData.conflicts.length > 0
                            wrapMode: Text.Wrap
                            textFormat: Text.PlainText
                            color: Theme.warning
                            text: qsTr("Overlaps with %1").arg(modelData.conflicts.join(", "))
                        }
                    }
                }
            }
        }
    }
    footer: DialogButtonBox {
        background: Item {}
        StudioButton {
            text: qsTranslate("Main", "Dismiss")
            DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
        }
    }
}
