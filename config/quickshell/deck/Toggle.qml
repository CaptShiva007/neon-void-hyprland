import QtQuick

// Hex-cornered quick toggle tile.
Rectangle {
    id: tile
    property string icon
    property string label
    property bool on: false
    property color tone: Theme.cyan
    signal clicked
    signal rightClicked

    width: 86; height: 74
    radius: 4
    color: on ? Theme.a(tone, 0.2) : (hover.containsMouse ? Theme.a(Theme.cyan, 0.08) : Theme.a(Theme.cyan, 0.03))
    border.color: on ? tone : Theme.a(Theme.cyan, hover.containsMouse ? 0.5 : 0.22)
    border.width: on ? 1.5 : 1
    Behavior on color { ColorAnimation { duration: 150 } }

    // corner notch
    Rectangle { width: 10; height: 2; color: tile.on ? tile.tone : Theme.a(Theme.cyan, 0.4); x: 6; y: 6 }
    Rectangle { width: 2; height: 10; color: tile.on ? tile.tone : Theme.a(Theme.cyan, 0.4); x: 6; y: 6 }

    Column {
        anchors.centerIn: parent
        spacing: 6
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tile.icon
            color: tile.on ? tile.tone : Theme.a(Theme.text, 0.75)
            font.family: Theme.mono; font.pixelSize: 22
        }
        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            text: tile.label
            color: tile.on ? tile.tone : Theme.a(Theme.cyan, 0.55)
            font.family: Theme.mono; font.pixelSize: 9; font.letterSpacing: 1.5
        }
    }
    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.RightButton
        cursorShape: Qt.PointingHandCursor
        onClicked: mouse => mouse.button === Qt.RightButton ? tile.rightClicked() : tile.clicked()
    }
}
