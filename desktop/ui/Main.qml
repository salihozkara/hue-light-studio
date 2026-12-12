import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ApplicationWindow {
    id: root
    visible: true
    width: 1140
    height: 790
    minimumWidth: 840
    minimumHeight: 630
    title: "Hue Light Studio"
    locale: Qt.locale(languages.current)
    readonly property bool rightToLeft: locale.textDirection === Qt.RightToLeft
    LayoutMirroring.enabled: rightToLeft
    LayoutMirroring.childrenInherit: true
    color: "#f8f6f2"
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
    property var lamp: null
    property var reported: null
    property var inFlight: null
    readonly property var state: preview(reported, inFlight, queued)
    readonly property color lampColor: lightPage.lampColor
    readonly property color iconColor: state && !state.on ? Qt.darker(lampColor, 1.45) : lampColor
    onIconColorChanged: lightArt.updateIcon(root, iconColor)
    function preview(confirmed, current, pending) {
        if (!confirmed)
            return null;
        let value = Object.assign({}, confirmed);
        for (let command of (current ? [current] : []).concat(pending)) {
            if ("power" in command)
                value.on = command.power;
            if ("level" in command) {
                value.on = command.level > 0;
                if (value.on)
                    value.brightness = command.level;
            }
            if ("color" in command) {
                value.tint = command.color;
                value.kelvin = null;
                value.effect = 0;
            }
            if ("kelvin" in command) {
                value.kelvin = command.kelvin;
                value.effect = 0;
            }
            if ("effect" in command) {
                value.effect = command.effect[0];
                if (command.effect[1] !== null)
                    value.speed = command.effect[1];
            }
        }
        return value;
    }
    property var rules: []
    property var found: []
    property var calls: ({})
    property int ticket: 0
    property string problem: ""
    property string detail: ""
    property bool scanning: false
    property bool syncing: false
    property bool sending: false
    property var queued: []
    property bool ruleBusy: false
    property int listVersion: 0
    property bool pairing: false
    property var effects: [qsTr("Steady"), qsTr("Candle"), qsTr("Fireplace"), qsTr("Prism"), qsTr("Effect 4"), qsTr("Effect 5"), qsTr("Effect 6"), qsTr("Effect 7"), qsTr("Effect 8"), qsTr("Sunrise"), qsTr("Sparkle"), qsTr("Opal"), qsTr("Glisten"), qsTr("Sunset"), qsTr("Underwater"), qsTr("Cosmos"), qsTr("Sunbeam"), qsTr("Enchant")]
    property var modeKeys: ["fixed", "sunrise", "sunset", "adhan", "imsak", "sun", "dhuhr", "asr", "maghrib", "isha"]
    readonly property bool offerPrayer: studio.prayerPreference < 0 ? rules.some(r => modeKeys.indexOf(r.mode) >= 3) : studio.prayerPreference === 1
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
        if (!lamp || syncing || sending)
            return;
        syncing = true;
        const version = ticket + 1;
        request({
            op: "status"
        }, function (ok, result, msg) {
            syncing = false;
            if (!sending && queued.length === 0 && version === lastRead) {
                if (ok) {
                    reported = result;
                    problem = "";
                } else
                    issue(() => qsTr("Could not read the light. Check that it is powered and within range."), msg);
            }
        });
        lastRead = version;
    }
    property int lastRead: 0
    function send(cmd) {
        if (pairing || !lamp)
            return;
        lastRead = -1;
        let key = Object.keys(cmd)[0];
        let pending = queued.filter(x => Object.keys(x)[0] !== key);
        pending.push(cmd);
        queued = pending;
        pump();
    }
    function pump() {
        if (sending || !queued.length)
            return;
        let pending = queued.slice();
        let cmd = pending.shift();
        inFlight = cmd;
        queued = pending;
        sending = true;
        request({
            op: "control",
            deviceId: lamp.id,
            command: cmd
        }, function (ok, result, msg) {
            if (ok) {
                // The engine verified the requested XY coordinates. Keep the
                // exact swatch even if the lamp also reports a white value.
                reported = cmd.color ? preview(result, cmd, []) : result;
                problem = "";
            } else {
                issue(() => qsTr("The light could not confirm the change."), msg);
            }
            inFlight = null;
            sending = false;
            pump();
        });
    }
    function routines() {
        let generation = ++listVersion;
        request({
            op: "routines"
        }, function (ok, result, msg) {
            if (generation !== listVersion)
                return;
            if (ok)
                rules = result || [];
            else
                issue(() => qsTr("Could not load routines."), msg);
        });
    }
    function change(payload, done) {
        if (ruleBusy)
            return;
        ruleBusy = true;
        request(payload, function (ok, result, msg) {
            ruleBusy = false;
            if (ok) {
                problem = "";
                routines();
                if (done)
                    done();
            } else
                issue(() => qsTr("Could not update the routine."), msg);
        });
    }
    function openEditor(row) {
        editor.start(row);
        editor.open();
    }
    function init() {
        request({
            op: "device"
        }, function (ok, result, msg) {
            if (ok) {
                lamp = result || null;
                if (lamp)
                    refresh();
            } else
                issue(() => qsTr("Could not read the selected device."), msg);
        });
        routines();
    }
    function nextTime(row) {
        if (!row.next)
            return "—";
        let d = new Date(row.next);
        return isNaN(d.getTime()) ? row.next : Qt.locale(languages.current).toString(d, "ddd, d MMM · HH:mm");
    }
    function scan() {
        if (scanning)
            return;
        scanning = true;
        request({
            op: "scan"
        }, function (ok, result, msg) {
            scanning = false;
            if (ok) {
                found = result || [];
                problem = "";
                if (!found.length)
                    issue(() => qsTr("No lights found. Open discovery in the Hue app and scan again."), "");
            } else
                issue(() => qsTr("Bluetooth scan failed."), msg);
        });
    }
    function choose(d, pair) {
        if (pairing || sending)
            return;
        lastRead = -1;
        pairing = true;
        request({
            op: pair ? "pair" : "select",
            device: d
        }, function (ok, result, msg) {
            pairing = false;
            if (ok) {
                lamp = d;
                reported = result;
                problem = "";
                page = 0;
            } else
                issue(() => qsTr("Could not connect. Check the system Bluetooth pairing."), msg);
        });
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
    Component.onCompleted: init()
    Rectangle {
        id: sidebar
        objectName: "sidebar"
        anchors.left: parent.left
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        width: root.width < 980 ? 188 : 205
        color: "#f1ede8"
        Rectangle {
            anchors.right: parent.right
            width: 1
            height: parent.height
            color: "#e0d9d2"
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
                    source: "image://light/mark/" + root.iconColor.toString().slice(1)
                    cache: false
                    Layout.preferredWidth: 34
                    Layout.preferredHeight: 34
                    sourceSize: Qt.size(68, 68)
                }
                Label {
                    text: "Light Studio"
                    font.family: studioFont.name
                    font.pixelSize: root.width < 980 ? 16 : 20
                    font.weight: Font.DemiBold
                    color: "#302b36"
                }
            }
            Repeater {
                model: [
                    {
                        g: "lightbulb",
                        s: qsTr("Light")
                    },
                    {
                        g: "clock-3",
                        s: qsTr("Routines")
                    },
                    {
                        g: "bluetooth",
                        s: qsTr("Devices")
                    },
                    {
                        g: "settings-2",
                        s: qsTr("Settings")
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
                        root.page = index;
                        if (index === 1)
                            root.routines();
                    }
                    background: Rectangle {
                        radius: 11
                        color: root.page === nav.index ? "#e3d8ce" : nav.hovered ? "#eae4de" : "transparent"
                        border.width: nav.activeFocus ? 2 : 0
                        border.color: "#946743"
                    }
                    contentItem: RowLayout {
                        spacing: 11
                        Item {
                            width: 3
                        }
                        Glyph {
                            glyph: nav.modelData.g
                            Rectangle {
                                visible: nav.modelData.g === "lightbulb" && !!root.state && root.state.on
                                z: -1
                                anchors.horizontalCenter: parent.horizontalCenter
                                y: parent.height / 12
                                width: parent.width / 2
                                height: width
                                radius: width / 2
                                color: root.lampColor
                            }
                        }
                        Label {
                            text: nav.modelData.s
                            font.pixelSize: root.width < 980 ? 13 : 15
                            elide: Text.ElideRight
                            font.weight: root.page === nav.index ? Font.DemiBold : Font.Normal
                            color: "#403947"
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
                    visible: root.width >= 980
                    Layout.preferredWidth: 16
                    Layout.preferredHeight: 16
                }
                LanguagePicker {
                    Layout.fillWidth: true
                    Accessible.name: qsTr("Language")
                    latinFamily: studioFont.name
                    arabicFamily: arabicFont.name
                }
            }
        }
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
                color: "#302a36"
                font.pixelSize: 30
                font.weight: Font.DemiBold
                Layout.fillWidth: true
            }
            StudioButton {
                visible: root.page === 0 && !!root.lamp
                glyph: "refresh-cw"
                compact: true
                ToolTip.text: qsTr("Refresh light status")
                onClicked: root.refresh()
                enabled: !root.syncing && !root.sending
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
            color: "#fae6da"
            radius: 10
            RowLayout {
                id: errorRow
                anchors.fill: parent
                anchors.margins: 7
                Label {
                    text: root.problem
                    color: "#6c392b"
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
