import QtQuick

// A hexagonal action node on the outer orbit of the reactor.
Item {
    id: node
    property real s: 1                 // UI scale
    property string icon
    property string label
    property string key                // hotkey hint
    property color accent: "#00e5ff"
    property bool selected: false
    property bool armed: false         // waiting for confirmation
    signal hovered
    signal clicked

    readonly property color tone: armed ? "#ff9f1c" : accent
    width: 120 * s
    height: 150 * s

    Item {
        id: hex
        width: 104 * s
        height: width
        anchors.horizontalCenter: parent.horizontalCenter
        scale: node.selected ? 1.14 : 1.0
        Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutBack } }

        // soft glow behind the selected node
        Rectangle {
            anchors.centerIn: parent
            width: parent.width * 1.25
            height: width
            radius: width / 2
            color: node.tone
            opacity: node.selected ? 0.16 : 0
            Behavior on opacity { NumberAnimation { duration: 160 } }
        }

        Canvas {
            id: shape
            anchors.fill: parent
            antialiasing: true
            property bool sel: node.selected
            property color tone: node.tone
            onSelChanged: requestPaint()
            onToneChanged: requestPaint()
            onPaint: {
                const ctx = getContext("2d");
                ctx.reset();
                const c = width / 2, r = width / 2 - 3 * node.s;
                const pts = [];
                for (let i = 0; i < 6; i++) {
                    const a = (60 * i - 90) * Math.PI / 180;
                    pts.push([c + r * Math.cos(a), c + r * Math.sin(a)]);
                }
                ctx.beginPath();
                ctx.moveTo(pts[0][0], pts[0][1]);
                for (let i = 1; i < 6; i++) ctx.lineTo(pts[i][0], pts[i][1]);
                ctx.closePath();
                ctx.fillStyle = Qt.rgba(tone.r, tone.g, tone.b, sel ? 0.22 : 0.06);
                ctx.fill();
                ctx.lineWidth = (sel ? 2.5 : 1.5) * node.s;
                ctx.strokeStyle = Qt.rgba(tone.r, tone.g, tone.b, sel ? 1 : 0.55);
                ctx.stroke();
                // inner corner brackets
                ctx.lineWidth = 1 * node.s;
                ctx.strokeStyle = Qt.rgba(tone.r, tone.g, tone.b, 0.35);
                ctx.beginPath();
                ctx.arc(c, c, r * 0.68, -2.6, -0.55);
                ctx.stroke();
                ctx.beginPath();
                ctx.arc(c, c, r * 0.68, 0.55, 2.6);
                ctx.stroke();
            }
        }

        // spinning dashed ring while armed
        Ring {
            anchors.centerIn: parent
            visible: node.armed
            radius: hex.width / 2 + 8 * node.s
            thickness: 2 * node.s
            segments: 6
            gap: 30
            color: "#ff9f1c"
            period: 1400
        }

        Text {
            anchors.centerIn: parent
            text: node.icon
            color: node.tone
            font.family: "JetBrainsMono Nerd Font"
            font.pixelSize: 38 * node.s
            style: Text.Outline
            styleColor: Qt.rgba(node.tone.r, node.tone.g, node.tone.b, 0.25)
        }
    }

    Text {
        anchors.top: hex.bottom
        anchors.topMargin: 10 * s
        anchors.horizontalCenter: parent.horizontalCenter
        text: node.label.toUpperCase()
        color: node.selected ? node.tone : Qt.rgba(node.tone.r, node.tone.g, node.tone.b, 0.7)
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 13 * s
        font.letterSpacing: 3 * s
        font.bold: node.selected
    }
    Text {
        anchors.top: hex.bottom
        anchors.topMargin: 30 * s
        anchors.horizontalCenter: parent.horizontalCenter
        text: "[" + node.key + "]"
        color: Qt.rgba(node.tone.r, node.tone.g, node.tone.b, 0.4)
        font.family: "JetBrainsMono Nerd Font"
        font.pixelSize: 10 * s
    }

    MouseArea {
        anchors.fill: hex
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onEntered: node.hovered()
        onClicked: node.clicked()
    }
}
