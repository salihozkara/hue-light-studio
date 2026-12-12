import QtQuick
import "style"
import QtQuick.Controls
import QtQuick.Layouts
import "components"
import "shell"
import "features/devices"
import "features/light"
import "features/routines"
import "features/settings"

ApplicationWindow {
    id: root
    visible: !smokeTest
    width: 1140
    height: 790
    minimumWidth: 840
    minimumHeight: 630
    title: "Hue Light Studio"
    locale: Qt.locale(languages.current)
    readonly property bool rightToLeft: locale.textDirection === Qt.RightToLeft
    LayoutMirroring.enabled: rightToLeft
    LayoutMirroring.childrenInherit: true
    color: Theme.canvas
    FontLoader {
        id: studioFont
        source: "fonts/DM-Sans.ttf"
    }
    FontLoader {
        id: arabicFont
        source: "fonts/NotoSansArabic.ttf"
    }
    font.family: root.rightToLeft ? arabicFont.name : studioFont.name
    font.pixelSize: 14
    property int page: 0
    readonly property var lamp: devices.lamp
    readonly property var state: lightController.state
    readonly property color lampColor: lightPage.lampColor
    readonly property color iconColor: state && !state.on ? Qt.darker(lampColor, 1.45) : lampColor
    onIconColorChanged: {
        lightArt.updateIcon(root, iconColor);
        tray.updateIcon(root);
    }
    readonly property var rules: schedules.rules
    readonly property var upcoming: schedules.next
    readonly property var found: devices.found
    property var calls: ({})
    property int ticket: 0
    property string problem: ""
    property string detail: ""
    readonly property bool scanning: devices.scanning
    readonly property bool syncing: lightController.syncing
    readonly property bool sending: lightController.sending
    readonly property bool ruleBusy: schedules.ruleBusy
    readonly property bool pairing: devices.pairing
    DeviceModel {
        id: devices
        host: root
    }
    RoutineModel {
        id: schedules
        host: root
    }
    property var effects: [qsTr("Steady"), qsTr("Candle"), qsTr("Fireplace"), qsTr("Prism"), qsTr("Effect 4"), qsTr("Effect 5"), qsTr("Effect 6"), qsTr("Effect 7"), qsTr("Effect 8"), qsTr("Sunrise"), qsTr("Sparkle"), qsTr("Opal"), qsTr("Glisten"), qsTr("Sunset"), qsTr("Underwater"), qsTr("Cosmos"), qsTr("Sunbeam"), qsTr("Enchant")]
    property var modeKeys: ["fixed", "sunrise", "sunset", "adhan", "imsak", "sun", "dhuhr", "asr", "maghrib", "isha"]
    readonly property bool offerPrayer: preferences.prayerPreference < 0 ? rules.some(r => modeKeys.indexOf(r.mode) >= 3) : preferences.prayerPreference === 1
    property var modes: [qsTr("Fixed time"), qsTr("Sunrise"), qsTr("Sunset"), qsTr("Morning prayer"), qsTr("Imsak"), qsTr("Prayer calendar sunrise"), qsTr("Noon prayer"), qsTr("Afternoon prayer"), qsTr("Evening prayer"), qsTr("Night prayer")]
    function request(payload, callback) {
        let n = ++ticket;
        calls[n] = callback;
        studio.request(n, payload);
    }
    function issue(message, more) {
        problem = Qt.binding(message);
        detail = more || "";
    }
    function refresh() {
        if (!pairing && !scanning)
            lightController.refresh();
    }
    function send(cmd) {
        if (!pairing && !scanning && lamp)
            lightController.send(cmd);
    }
    Connections {
        target: lightController
        function onDispatch(payload) {
            root.request(payload, function (ok, result, msg) {
                if (ok)
                    root.problem = "";
                else if (payload.op === "status")
                    root.issue(() => qsTr("Could not read the light. Check that it is powered and within range."), msg);
                else
                    root.issue(() => qsTr("The light could not confirm the change."), msg);
                lightController.finish(ok, result || {});
            });
        }
    }
    Connections {
        target: tray
        function onRestore() {
            tray.showWindow(root);
        }
        function onPower(on) {
            root.send({
                power: on
            });
        }
        function onExitRequested() {
            Qt.quit();
        }
    }
    function routines() {
        schedules.routines();
    }
    function change(payload, done) {
        schedules.change(payload, done);
    }
    function openEditor(row) {
        editor.start(row);
        editor.open();
    }
    function nextTime(row) {
        if (!row.next)
            return "—";
        let d = new Date(row.next);
        return isNaN(d.getTime()) ? row.next : Qt.locale(languages.current).toString(d, "ddd, d MMM · HH:mm");
    }
    function scan() {
        devices.scan();
    }
    function choose(device, pair) {
        devices.choose(device, pair);
    }
    Connections {
        target: studio
        function onReply(ticket, ok, result, detail) {
            let f = root.calls[ticket];
            delete root.calls[ticket];
            if (f)
                f(ok, result, detail);
        }
    }
    Component.onCompleted: {
        if (!smokeTest) {
            devices.init();
            routines();
        }
    }
    Timer {
        interval: 60000
        repeat: true
        running: !smokeTest && root.visible && root.rules.some(r => r.enabled)
        onTriggered: if (root.upcoming && new Date(root.upcoming.at) <= new Date())
            root.routines()
    }
    Binding {
        target: Theme
        property: "mode"
        value: preferences.theme
    }
    palette.window: Theme.canvas
    palette.windowText: Theme.text
    palette.text: Theme.text
    palette.buttonText: Theme.text
    palette.button: Theme.control
    palette.base: Theme.card
    palette.highlight: Theme.accent
    palette.highlightedText: "#30293a"
    NavigationRail {
        id: sidebar
        host: root
        latin: studioFont.name
        arabic: arabicFont.name
    }
    ColumnLayout {
        anchors.left: sidebar.right
        anchors.right: parent.right
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.leftMargin: root.width < 980 ? 22 : 34
        anchors.rightMargin: root.width < 980 ? 22 : 34
        anchors.topMargin: 25
        anchors.bottomMargin: 20
        spacing: 16
        RowLayout {
            Layout.fillWidth: true
            Label {
                text: root.page === 0 ? qsTr("Light overview") : root.page === 1 ? qsTr("Routines") : root.page === 2 ? qsTr("Devices") : qsTr("Settings")
                color: Theme.text
                font.pixelSize: 30
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            StudioButton {
                visible: tray.available
                glyph: "chevron-right"
                compact: true
                ToolTip.text: qsTr("Hide in system tray")
                onClicked: tray.hideWindow(root, qsTr("Turn on"), qsTr("Turn off"), qsTr("Quit"), !!root.lamp)
            }
            StudioButton {
                visible: root.page === 0 && !!root.lamp
                glyph: "refresh-cw"
                compact: true
                ToolTip.text: qsTr("Refresh light status")
                onClicked: root.refresh()
                enabled: !root.syncing && !root.sending && !root.scanning && !root.pairing
            }
            StudioButton {
                visible: root.page === 1
                text: qsTr("New routine")
                glyph: "plus"
                kind: "primary"
                onClicked: root.openEditor(null)
            }
        }
        Rectangle {
            visible: !!root.problem
            Layout.fillWidth: true
            implicitHeight: errorRow.implicitHeight + 14
            color: Theme.warningBg
            radius: 10
            RowLayout {
                id: errorRow
                anchors.fill: parent
                anchors.margins: 7
                Label {
                    text: root.problem
                    color: Theme.warning
                    wrapMode: Text.Wrap
                    Layout.fillWidth: true
                }
                StudioButton {
                    compact: true
                    text: qsTr("Details")
                    visible: !!root.detail
                    onClicked: details.open()
                }
                StudioButton {
                    compact: true
                    text: qsTr("Dismiss")
                    onClicked: root.problem = ""
                }
            }
        }
        StackLayout {
            currentIndex: root.page
            Layout.fillWidth: true
            Layout.fillHeight: true
            LightPage {
                id: lightPage
                host: root
            }
            RoutinesPage {
                host: root
            }
            DevicesPage {
                host: root
            }
            SettingsPage {
                host: root
            }
        }
    }
    RoutineEditor {
        id: editor
        host: root
        anchors.centerIn: Overlay.overlay
    }
    Dialog {
        id: details
        anchors.centerIn: Overlay.overlay
        width: Math.min(root.width - 60, 520)
        title: qsTr("Details")
        modal: true
        footer: DialogButtonBox {
            StudioButton {
                text: qsTr("Dismiss")
                DialogButtonBox.buttonRole: DialogButtonBox.RejectRole
            }
        }
        Label {
            text: root.detail
            width: parent.width
            wrapMode: Text.WrapAnywhere
        }
    }
}
