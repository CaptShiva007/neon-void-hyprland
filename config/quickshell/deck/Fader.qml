import QtQuick

// Labelled slider: drag or scroll. `value` is 0..1; emits moved(v) while the user changes it.
Item {
    id: f
    property string icon
    property string label
    property real value: 0
    property color tone: Theme.cyan
    property bool dim: false          // e.g. muted
    signal moved(real v)
    signal iconClicked

    width: 380; height: 44

    Text {
        id: ic
        anchors.verticalCenter: track.verticalCenter
        text: f.icon
        color: f.dim ? Theme.a(Theme.text, 0.35) : f.tone
        font.family: Theme.mono; font.pixelSize: 18
        width: 28
        MouseArea { anchors.fill: parent; cursorShape: Qt.PointingHandCursor; onClicked: f.iconClicked() }
    }
    Text {
        anchors.left: track.left; anchors.bottom: track.top; anchors.bottomMargin: 6
        text: f.label
        color: Theme.a(Theme.cyan, 0.55)
        font.family: Theme.mono; font.pixelSize: 9; font.letterSpacing: 2
    }
    Text {
        anchors.right: track.right; anchors.bottom: track.top; anchors.bottomMargin: 6
        text: Math.round(f.value * 100) + "%"
        color: f.dim ? Theme.a(Theme.text, 0.35) : f.tone
        font.family: Theme.mono; font.pixelSize: 10
    }
    Rectangle {
        id: track
        anchors.left: ic.right; anchors.leftMargin: 8; anchors.right: parent.right
        anchors.bottom: parent.bottom; anchors.bottomMargin: 6
        height: 6; radius: 3
        color: Theme.a(Theme.cyan, 0.1)
        Rectangle {
            width: parent.width * Math.max(0, Math.min(1, f.value))
            height: parent.height; radius: 3
            gradient: Gradient {
                orientation: Gradient.Horizontal
                GradientStop { position: 0; color: Theme.a(f.tone, f.dim ? 0.2 : 0.45) }
                GradientStop { position: 1; color: f.dim ? Theme.a(f.tone, 0.3) : f.tone }
            }
        }
        Rectangle {   // knob
            x: parent.width * Math.max(0, Math.min(1, f.value)) - width / 2
            anchors.verticalCenter: parent.verticalCenter
            width: 12; height: 12; radius: 6
            color: Theme.bg; border.color: f.tone; border.width: 2
        }
        MouseArea {
            anchors.fill: parent; anchors.margins: -10
            cursorShape: Qt.PointingHandCursor
            function set(mx) { f.moved(Math.max(0, Math.min(1, (mx - 10) / track.width))); }
            onPressed: mouse => set(mouse.x)
            onPositionChanged: mouse => { if (pressed) set(mouse.x); }
            onWheel: wheel => f.moved(Math.max(0, Math.min(1, f.value + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))))
        }
    }
}
