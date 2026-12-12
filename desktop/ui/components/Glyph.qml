import QtQuick
import "../style"

Item {
    id: root
    property string glyph
    property string tone: "ink"
    implicitWidth: 19
    implicitHeight: 19
    Image {
        anchors.fill: parent
        source: root.glyph ? "../icons/" + root.glyph + "-" + (Theme.dark && root.tone === "ink" ? "light" : root.tone === "fixedInk" ? "ink" : root.tone) + ".svg" : ""
        sourceSize: Qt.size(root.width * Screen.devicePixelRatio, root.height * Screen.devicePixelRatio)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
