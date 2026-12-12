import QtQuick
import "../style"
import QtQuick.Controls
import QtQuick.Layouts

ColumnLayout {
    id: picker
    required property var host
    property var value: null
    property var results: []
    property int generation: 0
    property bool searching: false
    property bool failed: false
    signal picked(var location)
    spacing: 6
    function reset() {
        ++generation;
        debounce.stop();
        input.clear();
        results = [];
        searching = false;
        failed = false;
    }
    function changed() {
        ++generation;
        results = [];
        failed = false;
        searching = input.text.trim().length >= 2;
        if (searching)
            debounce.restart();
        else
            debounce.stop();
    }
    Label {
        visible: !!picker.value && !!picker.value.label
        text: (picker.value && picker.value.label) || ""
        wrapMode: Text.Wrap
        Layout.fillWidth: true
        font.weight: Font.DemiBold
        color: Theme.text
    }
    StudioField {
        id: input
        Accessible.name: qsTr("Search city or district")
        placeholderText: qsTr("Search city or district")
        Layout.fillWidth: true
        maximumLength: 100
        onTextEdited: picker.changed()
        Keys.onDownPressed: if (picker.results.length) {
            choices.currentIndex = 0;
            choices.forceActiveFocus();
        }
    }
    Timer {
        id: debounce
        interval: 220
        onTriggered: {
            const version = picker.generation;
            picker.host.request({
                op: "locations",
                query: input.text.trim()
            }, function (ok, rows) {
                if (version !== picker.generation)
                    return;
                picker.searching = false;
                picker.failed = !ok;
                picker.results = ok ? rows : [];
            });
        }
    }
    Label {
        visible: input.text.trim().length >= 2 && !picker.searching && !picker.results.length
        text: picker.failed ? qsTr("Location search failed.") : qsTr("No matching locations.")
        wrapMode: Text.Wrap
        Layout.fillWidth: true
    }
    ListView {
        id: choices
        visible: picker.results.length > 0
        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(3, count) * 36
        clip: true
        model: picker.results
        keyNavigationEnabled: true
        ScrollBar.vertical: ScrollBar {}
        function choose(row) {
            picker.reset();
            picker.picked(row);
            input.forceActiveFocus();
        }
        Keys.onReturnPressed: if (currentIndex >= 0)
            choose(model[currentIndex])
        delegate: ItemDelegate {
            required property var modelData
            width: choices.width
            height: 36
            text: modelData.label
            onClicked: choices.choose(modelData)
        }
    }
}
