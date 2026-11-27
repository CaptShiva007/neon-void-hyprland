// NEON//VOID lock / unlock transition — a short full-screen glitch over a frozen frame of the desktop.
//   GLITCH=lock   qs -c glitch   signal tears into RGB-split slices (~0.4 s), "SECURE TERMINAL // LOCKING"
//   GLITCH=unlock qs -c glitch   a cyan scan beam sweeps down and re-assembles the picture (~0.45 s)
// It quits on its own; hypr/scripts/lock.sh runs it before hyprlock starts and after hyprlock exits.
import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Wayland

ShellRoot {
    id: root
    readonly property bool unlocking: Quickshell.env("GLITCH") === "unlock"
    readonly property int duration: unlocking ? 450 : 520
    readonly property real t0: Date.now()
    property real k: 0                                    // 0 → 1 over the effect

    property bool ready: false                            // set once the frozen frame has arrived
    NumberAnimation on k {
        from: 0; to: 1; duration: root.duration; running: root.ready
        onFinished: Qt.quit()
    }
    Timer { interval: 2000; running: true; onTriggered: Qt.quit() }       // safety

    PanelWindow {
        id: win
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        WlrLayershell.namespace: "neon-glitch"
        color: "transparent"
        mask: Region {}                                    // never eat clicks

        ScreencopyView {
            id: shot
            anchors.fill: parent
            captureSource: win.screen
            live: false
            visible: false
            onHasContentChanged: if (hasContent) { console.log("glitch: frame after", Date.now() - root.t0, "ms"); root.ready = true; }
        }

        // ---- interference: horizontal slices of the frozen frame, shoved sideways
        readonly property int nslices: 18
        property var offsets: []
        Timer {
            interval: 40; repeat: true; running: shot.hasContent
            onTriggered: {
                // lock: tearing grows then snaps; unlock: tearing only where the beam is
                const o = [];
                for (let i = 0; i < win.nslices; i++) {
                    const band = i / win.nslices;
                    let amp = root.unlocking ? (Math.abs(band - root.k) < 0.12 ? 60 : 0)
                                             : 90 * Math.sin(Math.PI * root.k);
                    o.push(Math.random() < 0.55 ? (Math.random() - 0.5) * 2 * amp : 0);
                }
                win.offsets = o;
            }
        }

        Item {
            anchors.fill: parent
            visible: shot.hasContent

            // chromatic ghosts behind the slices
            MultiEffect {
                anchors.fill: parent
                source: shot
                colorization: 1; colorizationColor: "#ff2a6d"
                opacity: root.unlocking ? 0.25 * (1 - root.k) : 0.45 * Math.sin(Math.PI * root.k)
                x: (root.unlocking ? 6 : 14) * Math.sin(root.k * 37)
            }
            MultiEffect {
                anchors.fill: parent
                source: shot
                colorization: 1; colorizationColor: "#00e5ff"
                opacity: root.unlocking ? 0.25 * (1 - root.k) : 0.45 * Math.sin(Math.PI * root.k)
                x: -(root.unlocking ? 6 : 14) * Math.sin(root.k * 29)
            }

            Repeater {
                model: win.nslices
                delegate: Item {
                    required property int index
                    readonly property real h: win.height / win.nslices
                    y: index * h
                    width: win.width; height: Math.ceil(h)
                    clip: true
                    x: win.offsets[index] || 0
                    opacity: root.unlocking ? 1 - root.k * root.k : 1
                    ShaderEffectSource {
                        y: -parent.y
                        width: win.width; height: win.height
                        sourceItem: shot
                    }
                }
            }

            // scanlines
            Canvas {
                anchors.fill: parent
                opacity: root.unlocking ? 0.25 * (1 - root.k) : 0.35 * root.k
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.fillStyle = "#000000";
                    for (let y = 0; y < height; y += 3) ctx.fillRect(0, y, width, 1);
                }
            }

            // lock: the picture dims toward the lock screen's dark blur
            Rectangle {
                anchors.fill: parent
                color: "#02060c"
                opacity: root.unlocking ? 0 : 0.55 * root.k * root.k
            }

            // unlock: scan beam
            Rectangle {
                visible: root.unlocking
                width: parent.width; height: 3
                y: root.k * parent.height
                color: "#00e5ff"
                opacity: 1 - root.k * 0.6
                Rectangle {
                    anchors.bottom: parent.top
                    width: parent.width; height: 90
                    gradient: Gradient {
                        GradientStop { position: 0; color: "#0000e5ff" }
                        GradientStop { position: 1; color: "#5500e5ff" }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                text: root.unlocking ? "ACCESS GRANTED  //  WELCOME BACK" : "SECURE TERMINAL  //  LOCKING"
                font { family: "JetBrainsMono Nerd Font"; pixelSize: 22; bold: true; letterSpacing: 6 }
                color: root.unlocking ? "#00ff9f" : "#00e5ff"
                opacity: root.unlocking ? Math.max(0, 1 - root.k * 1.6) : (root.k > 0.25 ? 1 : 0)
                x: (parent.width - width) / 2 + (Math.random() < 0.2 ? (Math.random() - 0.5) * 16 : 0) * (root.k < 1)
                style: Text.Outline; styleColor: "#6600e5ff"
            }
        }
    }
}
