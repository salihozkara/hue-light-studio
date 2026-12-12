import QtQuick
import "../style"
import QtQuick.Controls
import QtQuick.Layouts

StudioCombo {
    id: language
    required property string latinFamily
    required property string arabicFamily
    objectName: "languagePicker"
    font.pixelSize: 13
    popup: Popup {
        width: Math.max(language.width, 164)
        height: Math.min(contentItem.implicitHeight + 2 * padding, language.Window.height - 24)
        y: -height - 5
        padding: 5
        margins: 8
        background: Rectangle {
            radius: 10
            color: Theme.card
            border.color: Theme.border
        }
        contentItem: ListView {
            clip: true
            implicitHeight: contentHeight
            model: language.delegateModel
            currentIndex: language.highlightedIndex
            highlightMoveDuration: 0
            ScrollIndicator.vertical: ScrollIndicator {}
        }
    }
    delegate: ItemDelegate {
        id: choice
        required property int index
        required property string modelData
        width: language.popup.availableWidth
        height: 38
        highlighted: language.highlightedIndex === index
        readonly property bool selected: language.currentIndex === index
        Accessible.name: modelData
        background: Rectangle {
            radius: 6
            color: choice.highlighted ? Theme.tint : "transparent"
        }
        contentItem: RowLayout {
            spacing: 4
            Label {
                text: choice.modelData
                color: Theme.text
                font.family: languages.codes[choice.index] === "ar" ? language.arabicFamily : language.latinFamily
                font.pixelSize: 14
                font.weight: choice.selected ? Font.DemiBold : Font.Normal
                Layout.fillWidth: true
                horizontalAlignment: Text.AlignLeft
            }
            Glyph {
                visible: choice.selected
                glyph: "check"
                tone: "accent"
                Layout.preferredWidth: 15
                Layout.preferredHeight: 15
            }
        }
    }
    model: languages.codes.map(code => {
        // Regional names in CLDR can be too long for the sidebar.
        if (code === "en")
            return "English";
        if (code === "es")
            return "Español";
        if (code === "pt_BR")
            return "Português (BR)";
        const name = Qt.locale(code).nativeLanguageName;
        return name.charAt(0).toUpperCase() + name.slice(1);
    })
    currentIndex: languages.codes.indexOf(languages.current)
    onActivated: i => languages.current = languages.codes[i]
}
