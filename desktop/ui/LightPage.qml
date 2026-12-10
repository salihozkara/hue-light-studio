import QtQuick
import QtQuick.Controls
import QtQuick.Layouts

ScrollView {
    id: view
    required property var host
    clip: true
    contentWidth: availableWidth
    ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
    ColumnLayout {
        width: view.availableWidth
        spacing: 15
        Rectangle {
            id: hero
            Layout.fillWidth: true
            implicitHeight: view.width < 700 ? 225 : 250
            radius: 20
            clip: true
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop {
                    position: 0
                    color: "#2f2a3b"
                }
                GradientStop {
                    position: 0.50
                    color: "#403449"
                }
                GradientStop {
                    position: 1
                    color: "#634b52"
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
                source: "lamp.png"
                fillMode: Image.PreserveAspectFit
                opacity: host.state && host.state.on ? 1 : 0.62
                Behavior on opacity {
                    NumberAnimation {
                        duration: 180
                    }
                }
            }
            ColumnLayout {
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
                        color: host.state ? (host.state.on ? "#f6c393" : "#b9b1ba") : "#bcabb9"
                    }
                    Label {
                        text: host.state ? (host.state.on ? qsTr("Light on") : qsTr("Light off")) : host.lamp ? qsTr("Status unavailable") : qsTr("No light selected")
                        color: "#eadce1"
                        font.pixelSize: 13
                    }
                }
                Label {
                    text: host.lamp ? host.lamp.name : qsTr("Add your light")
                    elide: Text.ElideRight
                    Layout.fillWidth: true
                    font.pixelSize: view.width < 690 ? 37 : 47
                    font.weight: Font.Medium
                    color: "#fff9f2"
                }
                Label {
                    text: host.sending ? qsTr("Updating light…") : qsTr("Bluetooth Low Energy")
                    color: "#cdbecb"
                    font.pixelSize: 14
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
                            color: "#3d3543"
                            Layout.fillWidth: true
                        }
                    }
                    Label {
                        text: host.state ? Math.round(bright.value) + "%" : "—"
                        font.pixelSize: 33
                        font.weight: Font.Medium
                        color: "#392f3b"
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
                            font.pixelSize: 16
                            font.weight: Font.DemiBold
                            color: "#3d3543"
                            Layout.fillWidth: true
                        }
                    }
                    Label {
                        text: host.state && host.state.kelvin ? Math.round(warm.value) + " K" : "—"
                        font.pixelSize: 33
                        font.weight: Font.Medium
                        color: "#392f3b"
                    }
                    LightSlider {
                        id: warm
                        Layout.fillWidth: true
                        enabled: !!host.state
                        from: 2000
                        to: 6500
                        stepSize: 50
                        spectrum: true
                        value: host.state && host.state.kelvin ? host.state.kelvin : 2700
                        Accessible.name: qsTr("White temperature")
                        onCommitted: amount => {
                            if (host.state && Math.abs(amount - (host.state.kelvin || 0)) > 15)
                                host.send({
                                    kelvin: Math.round(amount)
                                });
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
                    Glyph {
                        glyph: "palette"
                        tone: "accent"
                    }
                    Label {
                        text: qsTr("Colour & effects")
                        font.pixelSize: 17
                        font.weight: Font.DemiBold
                        color: "#3d3543"
                        Layout.fillWidth: true
                    }
                }
                RowLayout {
                    Layout.fillWidth: true
                    spacing: view.width < 650 ? 9 : 14
                    Repeater {
                        model: [["#ffab65", qsTr("Amber")], ["#ed7776", qsTr("Coral")], ["#d974ae", qsTr("Rose")], ["#a38ad5", qsTr("Lavender")], ["#77a8df", qsTr("Blue")], ["#75bdac", qsTr("Mint")]]
                        delegate: Button {
                            id: chip
                            required property var modelData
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
                            onClicked: {
                                let c = chip.modelData[0];
                                host.send({
                                    color: [parseInt(c.slice(1, 3), 16), parseInt(c.slice(3, 5), 16), parseInt(c.slice(5, 7), 16)]
                                });
                            }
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
                    visible: host.state && host.state.effect > 0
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
