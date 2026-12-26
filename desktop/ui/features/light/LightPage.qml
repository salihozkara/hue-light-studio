import QtQuick
import "../../style"
import "../../components"
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: view
    required property var host
    readonly property var swatches: [["#ffab65", qsTr("Amber")], ["#ed7776", qsTr("Coral")], ["#d974ae", qsTr("Rose")], ["#a38ad5", qsTr("Lavender")], ["#77a8df", qsTr("Blue")], ["#75bdac", qsTr("Mint")]]
    property real whitePreview: 0
    readonly property color lampColor: {
        const state = host.state;
        const kelvin = whitePreview || (state && state.kelvin);
        if (kelvin)
            return warm.spectrumColor(kelvin);
        if (!state || !state.tint)
            return "#ffd6a5";
        const color = state.tint;
        // The lamp returns XY chromaticity without intensity. Match the
        // normalized readback to the swatch so confirmation doesn't flash.
        const peak = Math.max(...color);
        for (let swatch of swatches) {
            const ref = rgb(swatch[0]);
            const scale = peak / Math.max(...ref);
            if (peak && ref.every((v, i) => Math.abs(v * scale - color[i]) < 9))
                return swatch[0];
        }
        return Qt.rgba(color[0] / 255, color[1] / 255, color[2] / 255, 1);
    }
    function rgb(hex) {
        return [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16));
    }
    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    ColumnLayout {
        width: view.availableWidth
        spacing: 15
        Rectangle {
            id: hero
            readonly property color glow: host.state && host.state.on ? Qt.tint("#3b3348", Qt.rgba(view.lampColor.r, view.lampColor.g, view.lampColor.b, 0.24)) : "#443b4b"
            Layout.fillWidth: true
            implicitHeight: Math.max(view.width < 700 ? 225 : 250, controls.implicitHeight + 36)
            radius: 20
            clip: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: host.rightToLeft ? hero.glow : "#2f2a3b"
                }
                GradientStop {
                    position: 0.50
                    color: "#403449"
                }
                GradientStop {
                    position: 1
                    color: host.rightToLeft ? "#2f2a3b" : hero.glow
                }
            }
            Image {
                anchors.right: parent.right
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.rightMargin: 18
                anchors.topMargin: 18
                anchors.bottomMargin: 14
                width: parent.width * 0.43
                objectName: "lampImage"
                source: "image://light/lamp/" + view.lampColor.toString().slice(1)
                cache: false
                fillMode: Image.PreserveAspectFit
                opacity: host.state && host.state.on ? 1 : 0.62
                Behavior on opacity {
                    NumberAnimation {
                        duration: 180
                    }
                }
            }
            ColumnLayout {
                id: controls
                anchors.left: parent.left
                anchors.leftMargin: 27
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width * 0.48
                spacing: 7
                RowLayout {
                    spacing: 7
                    Rectangle {
                        width: 8
                        height: 8
                        radius: 4
                        color: host.state && host.state.on ? view.lampColor : "#b9b1ba"
                    }
                    Label {
                        text: host.state ? (host.state.on ? qsTr("Light on") : qsTr("Light off")) : host.lamp ? qsTr("Status unavailable") : qsTr("No light selected")
                        color: "#eadce1"
                        font.pixelSize: 13
                    }
                }
                Label {
                    text: host.lamp ? host.lamp.name : qsTr("Add your light")
                    horizontalAlignment: Text.AlignLeft
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    font.pixelSize: view.width < 690 ? 37 : 47
                    font.weight: Font.Medium
                    color: "#fff9f2"
                }
                Label {
                    text: host.upcoming ? (host.upcoming.closing ? qsTranslate("RoutineEditor", "Turn off") : qsTranslate("RoutinesPage", "Next start")) + "  ·  " + host.nextTime({
                        next: host.upcoming.at
                    }) + "  ·  " + host.upcoming.rule.name : qsTr("Bluetooth Low Energy")
                    textFormat: Text.PlainText
                    maximumLineCount: 2
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    wrapMode: Text.Wrap
                    color: "#cdbecb"
                    font.pixelSize: 14
                }
                SunsetCredit {
                    visible: !!host.upcoming && host.upcoming.rule.mode === "sunset"
                    ink: "#eadce1"
                }
                StudioButton {
                    Layout.topMargin: 13
                    kind: "primary"
                    glyph: host.lamp ? "power" : "plus"
                    enabled: !host.lamp || !!host.state
                    text: host.lamp ? (host.state && host.state.on ? qsTr("Turn off") : qsTr("Turn on")) : qsTr("Find a device")
                    onClicked: if (host.lamp)
                        host.send({
                            power: !host.state.on
                        })
                    else
                        host.page = 2
                }
            }
        }
        RowLayout {
            Layout.fillWidth: true
            spacing: 15
            Card {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 170
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 19
                    spacing: 4
                    RowLayout {
                        Glyph {
                            glyph: "sun"
                            tone: "accent"
                        }
                        Label {
                            text: qsTr("Brightness")
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: Theme.text
                            Layout.fillWidth: true
                        }
                    }
                    Label {
                        text: host.state ? Math.round(bright.value) + "%" : "—"
                        font.pixelSize: 33
                        font.weight: Font.Medium
                        color: Theme.text
                    }
                    LightSlider {
                        id: bright
                        Layout.fillWidth: true
                        enabled: !!host.state
                        from: 0
                        to: 100
                        value: host.state ? (host.state.on ? host.state.brightness : 0) : 0
                        Accessible.name: qsTr("Brightness")
                        onCommitted: amount => {
                            if (host.state && Math.round(amount) !== (host.state.on ? host.state.brightness : 0))
                                host.send({
                                    level: Math.round(amount)
                                });
                        }
                    }
                }
            }
            Card {
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                implicitHeight: 170
                ColumnLayout {
                    anchors.fill: parent
                    anchors.margins: 19
                    spacing: 4
                    RowLayout {
                        Glyph {
                            glyph: "sunset"
                            tone: "accent"
                        }
                        Label {
                            text: qsTr("White temperature")
                            font.pixelSize: view.width < 680 ? 14 : 16
                            wrapMode: Text.Wrap
                            font.weight: Font.DemiBold
                            color: Theme.text
                            Layout.fillWidth: true
                        }
                    }
                    Label {
                        text: view.whitePreview || (host.state && host.state.kelvin) ? Math.round(warm.value) + " K" : "—"
                        font.pixelSize: 33
                        font.weight: Font.Medium
                        color: Theme.text
                    }
                    LightSlider {
                        id: warm
                        objectName: "whiteTemperature"
                        Layout.fillWidth: true
                        enabled: !!host.state
                        from: 2000
                        to: 6500
                        stepSize: 50
                        spectrum: true
                        value: view.whitePreview || (host.state && host.state.kelvin) || 2700
                        Accessible.name: qsTr("White temperature")
                        onMoved: view.whitePreview = value
                        onCommitted: amount => {
                            if (host.state && Math.abs(amount - (host.state.kelvin || 0)) > 15)
                                host.send({
                                    kelvin: Math.round(amount)
                                });
                            view.whitePreview = 0;
                        }
                    }
                }
            }
        }
        Card {
            Layout.fillWidth: true
            implicitHeight: scene.implicitHeight + 34
            ColumnLayout {
                id: scene
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                anchors.margins: 19
                spacing: 13
                RowLayout {
                    Layout.fillWidth: true
                    Glyph {
                        glyph: "palette"
                        tone: "accent"
                    }
                    Label {
                        text: qsTr("Colour & effects")
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                        color: Theme.text
                        Layout.fillWidth: true
                    }
                    StudioButton {
                        objectName: "newScene"
                        kind: "nav"
                        compact: true
                        glyph: "plus"
                        text: qsTranslate("SceneBar", "Save scene")
                        enabled: !!host.state && host.state.on && !host.sending && preferences.scenes.length < 12
                        onClicked: sceneBar.createScene()
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: view.width < 650 ? 9 : 14
                    Repeater {
                        model: view.swatches
                        delegate: Button {
                            id: chip
                            required property var modelData
                            objectName: "swatch-" + modelData[0]
                            readonly property bool selected: !!host.state && !view.whitePreview && !host.state.kelvin && !host.state.effect && Qt.colorEqual(view.lampColor, modelData[0])
                            Accessible.checked: selected
                            Accessible.checkable: true
                            enabled: !!host.state
                            implicitWidth: view.width < 640 ? 28 : 34
                            implicitHeight: implicitWidth
                            Accessible.name: modelData[1]
                            ToolTip.visible: hovered
                            ToolTip.text: modelData[1]
                            background: Rectangle {
                                radius: width / 2
                                color: chip.modelData[0]
                                border.width: chip.activeFocus || chip.hovered ? 3 : 1
                                border.color: chip.activeFocus ? "#42394e" : Qt.darker(color, 1.08)
                            }
                            contentItem: Item {
                                Glyph {
                                    anchors.centerIn: parent
                                    visible: chip.selected
                                    glyph: "check"
                                }
                            }
                            onClicked: host.send({
                                color: view.rgb(modelData[0])
                            })
                        }
                    }
                    Item {
                        Layout.fillWidth: true
                    }
                    StudioCombo {
                        id: effect
                        Layout.preferredWidth: Math.min(178, view.width * 0.25)
                        enabled: !!host.state
                        Accessible.name: qsTr("Effect")
                        model: host.effects
                        currentIndex: host.state ? host.state.effect : 0
                        onActivated: i => host.send({
                                effect: [i, null]
                            })
                    }
                }
                RowLayout {
                    visible: !!host.state && host.state.effect > 0
                    Layout.fillWidth: true
                    Label {
                        text: qsTr("Effect speed")
                    }
                    LightSlider {
                        Layout.fillWidth: true
                        enabled: !!host.state
                        from: 0
                        to: 100
                        value: host.state && host.state.speed !== null ? host.state.speed : 50
                        Accessible.name: qsTr("Effect speed")
                        onCommitted: n => host.send({
                                effect: [host.state.effect, Math.round(n)]
                            })
                    }
                }
            }
        }
        SceneBar {
            id: sceneBar
            Layout.fillWidth: true
            visible: preferences.scenes.length > 0
            host: view.host
            lamp: view
        }
        RowLayout {
            Layout.fillWidth: true
            StudioButton {
                text: qsTr("Timed transition")
                glyph: "timer"
                enabled: !!host.state
                onClicked: transition.open()
            }
            Item {
                Layout.fillWidth: true
            }
            StudioButton {
                text: qsTr("View routines")
                glyph: "calendar-days"
                kind: "nav"
                onClicked: {
                    host.page = 1;
                    host.routines();
                }
            }
        }
    }
    Dialog {
        id: transition
        anchors.centerIn: Overlay.overlay
        modal: true
        title: qsTr("Timed transition")
        width: 365
        ColumnLayout {
            width: parent.width
            spacing: 10
            StudioCombo {
                id: transitionMode
                Layout.fillWidth: true
                model: [qsTr("Gradually brighten"), qsTr("Fade to brightness"), qsTr("Fade to off")]
            }
            Label {
                text: qsTr("Duration (minutes)")
            }
            SpinBox {
                id: minutes
                from: 1
                to: 60
                value: 20
                editable: true
            }
            Label {
                visible: transitionMode.currentIndex === 1
                text: qsTr("Target brightness (%)")
            }
            SpinBox {
                id: target
                visible: transitionMode.currentIndex === 1
                from: 1
                to: 100
                value: 50
            }
            StudioButton {
                Layout.alignment: Qt.AlignRight
                text: qsTr("Start transition")
                kind: "primary"
                onClicked: {
                    let sec = minutes.value * 60;
                    host.send(transitionMode.currentIndex === 0 ? {
                        wake: sec
                    } : transitionMode.currentIndex === 1 ? {
                        fade: [target.value, sec]
                    } : {
                        sleep: sec
                    });
                    transition.close();
                }
            }
        }
    }
}
