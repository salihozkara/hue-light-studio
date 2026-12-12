import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import "../../components"
import "../../style"

Flow {
    id: bar
    required property var host
    required property var lamp
    spacing: 8
    function apply(scene) {
        host.send({
            scene: {
                color: lamp.rgb(scene.color),
                brightness: scene.brightness,
                kelvin: scene.kelvin,
                effect: scene.effect
            }
        });
    }
    function save() {
        let label = nameBox.text.trim();
        if (!label || !host.state || !host.state.on)
            return;
        let next = preferences.scenes.filter(s => s.name !== label);
        next.push({
            name: label,
            brightness: Math.max(1, host.state.brightness),
            color: lamp.lampColor.toString(),
            kelvin: host.state.kelvin || 0,
            effect: host.state.effect || 0
        });
        preferences.scenes = next;
        dialog.close();
    }
    Repeater {
        model: preferences.scenes
        delegate: RowLayout {
            required property var modelData
            required property int index
            spacing: 0
            StudioButton {
                objectName: "scene-" + index
                text: modelData.name
                compact: true
                enabled: !!host.state
                leftPadding: 22
                implicitWidth: Math.min(220, contentItem.implicitWidth + 42)
                ToolTip.text: modelData.name + " · " + modelData.brightness + "%"
                onClicked: bar.apply(modelData)
                Rectangle {
                    width: 12
                    height: 12
                    radius: 6
                    anchors.left: parent.left
                    anchors.leftMargin: 9
                    anchors.verticalCenter: parent.verticalCenter
                    color: modelData.color
                }
            }
            StudioButton {
                compact: true
                kind: "nav"
                glyph: "trash-2"
                ToolTip.text: qsTr("Remove scene")
                onClicked: preferences.scenes = preferences.scenes.filter(s => s.name !== modelData.name)
            }
        }
    }
    function createScene() {
        nameBox.clear();
        dialog.open();
        nameBox.forceActiveFocus();
    }
    Dialog {
        id: dialog
        title: qsTr("Save scene")
        modal: true
        width: 360
        anchors.centerIn: Overlay.overlay
        contentItem: StudioField {
            id: nameBox
            objectName: "sceneName"
            placeholderText: qsTr("Scene name")
            maximumLength: 32
            onAccepted: if (saveButton.enabled)
                bar.save()
        }
        footer: DialogButtonBox {
            StudioButton {
                text: qsTranslate("RoutineEditor", "Cancel")
                onClicked: dialog.close()
            }
            StudioButton {
                id: saveButton
                objectName: "saveScene"
                text: qsTr("Save scene")
                enabled: !!nameBox.text.trim() && !preferences.scenes.some(s => s.name === nameBox.text.trim()) && !!host.state && host.state.on && !host.sending
                kind: "primary"
                onClicked: bar.save()
            }
        }
    }
}
