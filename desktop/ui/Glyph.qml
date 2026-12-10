import QtQuick

Item {
    id: root
    property string glyph
    property string tone: "ink"
    implicitWidth: 19
    implicitHeight: 19
    Image {
        anchors.fill: parent
        source: root.glyph ? "icons/" + root.glyph + "-" + root.tone + ".svg" : ""
        sourceSize: Qt.size(root.width * Screen.devicePixelRatio, root.height * Screen.devicePixelRatio)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }
}
