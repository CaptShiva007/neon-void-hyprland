import QtQuick
import Quickshell
import Quickshell.Services.Notifications

// One notification, used both for the popups and the deck history.
Rectangle {
    id: card
    required property var notif          // Quickshell Notification
    property real arrived: Date.now()
    property bool popup: false
    readonly property bool hovered: hover.containsMouse || x_.containsMouse
    signal closeRequested                  // popup: hide only; history: dismiss

    readonly property bool critical: notif && notif.urgency === NotificationUrgency.Critical
    readonly property color tone: critical ? Theme.magenta : Theme.cyan
    // real image > app icon file > themed icon; themed names that don't exist resolve to "" (no checkerboard)
    function themed(name) { return name ? Quickshell.iconPath(name, true) : ""; }
    readonly property string iconSrc: {
        if (!notif) return "";
        const img = notif.image || "";
        if (img.startsWith("image://icon/")) { const t = themed(img.slice(13)); if (t) return t; }
        else if (img) return img;
        const ai = notif.appIcon || "";
        if (ai.startsWith("/") || ai.startsWith("file:")) return ai;
        return themed(ai) || themed((notif.appName || "").toLowerCase());
    }

    width: 380
    height: body.implicitHeight + 24
    radius: 4
    color: hover.containsMouse ? Theme.a(Theme.cyan, 0.09) : Theme.card
    border.color: Theme.a(tone, critical ? 0.9 : 0.35)
    border.width: 1

    // accent bar
    Rectangle { width: 3; height: parent.height - 12; y: 6; x: 0; color: card.tone; radius: 1 }

    MouseArea {
        id: hover
        anchors.fill: parent
        hoverEnabled: true
        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
        onClicked: mouse => {
            if (mouse.button === Qt.LeftButton && card.notif && card.notif.actions.length > 0) {
                const def = card.notif.actions.find(a => a.identifier === "default") || null;
                if (def) { def.invoke(); return; }
            }
            card.closeRequested();
        }
    }

    Row {
        id: body
        x: 14; y: 12
        width: parent.width - 28
        spacing: 12
        Image {
            id: ico
            width: 36; height: 36
            sourceSize: Qt.size(72, 72)
            fillMode: Image.PreserveAspectCrop
            source: card.iconSrc
            visible: status === Image.Ready
            asynchronous: true
        }
        Column {
            width: parent.width - (ico.visible ? 48 : 0)
            spacing: 4
            Row {
                width: parent.width
                Text {
                    width: parent.width - when.width
                    text: (card.notif ? (card.notif.appName || "SYSTEM") : "").toUpperCase()
                    color: Theme.a(card.tone, 0.7)
                    font.family: Theme.mono; font.pixelSize: 9; font.letterSpacing: 2
                    elide: Text.ElideRight
                }
                Text {
                    id: when
                    property int tick: 0
                    Timer { interval: 30000; running: !card.popup; repeat: true; onTriggered: when.tick++ }
                    text: {
                        when.tick;
                        const m = Math.floor((Date.now() - card.arrived) / 60000);
                        return m < 1 ? "NOW" : m < 60 ? m + "M" : Math.floor(m / 60) + "H";
                    }
                    color: Theme.a(Theme.cyan, 0.45)
                    font.family: Theme.mono; font.pixelSize: 9
                }
            }
            Text {
                width: parent.width
                text: card.notif ? card.notif.summary : ""
                color: Theme.text
                font.family: Theme.mono; font.pixelSize: 12; font.bold: true
                wrapMode: Text.Wrap; maximumLineCount: 2; elide: Text.ElideRight
            }
            Text {
                width: parent.width
                visible: text.length > 0
                text: card.notif ? card.notif.body : ""
                textFormat: Text.StyledText
                color: Theme.a(Theme.text, 0.7)
                font.family: Theme.mono; font.pixelSize: 11
                wrapMode: Text.Wrap; maximumLineCount: card.popup ? 4 : 3; elide: Text.ElideRight
                onLinkActivated: link => Qt.openUrlExternally(link)
            }
            Flow {
                width: parent.width
                spacing: 6
                visible: card.notif && card.notif.actions.length > 0
                Repeater {
                    model: card.notif ? card.notif.actions.filter(a => a.identifier !== "default") : []
                    Rectangle {
                        required property var modelData
                        height: 22; width: lbl.implicitWidth + 18; radius: 2
                        color: act.containsMouse ? Theme.a(card.tone, 0.25) : Theme.a(card.tone, 0.1)
                        border.color: Theme.a(card.tone, 0.5)
                        Text { id: lbl; anchors.centerIn: parent; text: modelData.text; color: card.tone; font.family: Theme.mono; font.pixelSize: 10 }
                        MouseArea { id: act; anchors.fill: parent; hoverEnabled: true; onClicked: modelData.invoke() }
                    }
                }
            }
        }
    }

    // close ×
    Text {
        anchors.right: parent.right; anchors.top: parent.top; anchors.margins: 6
        text: "✕"
        visible: hover.containsMouse || x_.containsMouse
        color: x_.containsMouse ? Theme.magenta : Theme.a(Theme.text, 0.5)
        font.pixelSize: 11
        MouseArea { id: x_; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: card.notif ? card.notif.dismiss() : null }
    }
}
