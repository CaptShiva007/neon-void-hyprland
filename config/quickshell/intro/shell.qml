//@ pragma UseQApplication
// NEON//VOID startup sequence — runs once right after login (hyprland.lua autostart), ~3.5 s:
// the reactor rings assemble, a SUBSYSTEMS readout ticks through real checks (probe.sh),
// then the screen splits open and waybar slides in underneath.
// Any key or click skips it. `qs -c intro` replays it.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root

    readonly property color cyan: "#00e5ff"
    readonly property color magenta: "#ff2a6d"
    readonly property color purple: "#bd00ff"
    readonly property color green: "#00ff9f"
    readonly property color amber: "#fcee0c"
    readonly property color red: "#ff003c"
    readonly property string mono: "JetBrainsMono Nerd Font"

    property var lines: []        // [{label, detail, state}]
    property int shown: 0         // lines revealed so far
    property bool revealing: false
    property real t0: Date.now()

    Process {
        running: true
        command: [Quickshell.shellPath("probe.sh")]
        stdout: StdioCollector {
            onStreamFinished: {
                root.lines = this.text.trim().split("\n").filter(l => l.length).map(l => {
                    const p = l.split("|");
                    return { label: p[0], detail: p[1] || "", state: parseInt(p[2] || "1") };
                });
            }
        }
    }

    // pacing: rings 0–0.7 s, lines from 0.75 s every 150 ms, verdict, then reveal
    Timer {
        id: lineTimer
        interval: 150; repeat: true
        running: !root.revealing
        onTriggered: {
            if (Date.now() - root.t0 < 750) return;
            if (root.shown < root.lines.length) root.shown++;
            else if (root.lines.length > 0 && !verdictTimer.running && !root.revealing) verdictTimer.start();
        }
    }
    Timer { id: verdictTimer; interval: 750; onTriggered: root.reveal() }
    Timer { interval: 6000; running: true; onTriggered: root.reveal() }      // safety: never hang around
    Timer { id: quitTimer; interval: 750; onTriggered: Qt.quit() }

    function reveal() {
        if (revealing) return;
        revealing = true;
        // the bar starts as the screen opens, so Hyprland's layer animation slides it in
        Quickshell.execDetached(["sh", "-c", "pgrep -x waybar >/dev/null || exec waybar"]);
        quitTimer.start();
    }

    readonly property bool nominal: lines.length > 0 && lines.every(l => l.state > 0)

    PanelWindow {
        id: win
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: root.revealing ? WlrKeyboardFocus.None : WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "neon-intro"
        color: "transparent"

        readonly property real s: Math.max(0.6, height / 1080)

        Item {
            id: stage
            anchors.fill: parent
            focus: true
            Keys.onPressed: root.reveal()

            // ---- the two halves of the "blast door" that split open on reveal
            Rectangle {
                id: topHalf
                width: parent.width; height: parent.height / 2 + 1
                y: root.revealing ? -height : 0
                Behavior on y { NumberAnimation { duration: 650; easing.type: Easing.InCubic } }
                gradient: Gradient {
                    GradientStop { position: 0; color: "#020810" }
                    GradientStop { position: 1; color: "#03101c" }
                }
                Rectangle { anchors.bottom: parent.bottom; width: parent.width; height: 2; color: root.cyan; opacity: root.revealing ? 1 : 0.0 }
            }
            Rectangle {
                id: bottomHalf
                width: parent.width; height: parent.height / 2 + 1
                y: root.revealing ? parent.height : parent.height / 2
                Behavior on y { NumberAnimation { duration: 650; easing.type: Easing.InCubic } }
                gradient: Gradient {
                    GradientStop { position: 0; color: "#03101c" }
                    GradientStop { position: 1; color: "#000408" }
                }
                Rectangle { anchors.top: parent.top; width: parent.width; height: 2; color: root.cyan; opacity: root.revealing ? 1 : 0.0 }
            }

            // faint scanlines over everything
            Canvas {
                anchors.fill: parent
                opacity: root.revealing ? 0 : 0.10
                Behavior on opacity { NumberAnimation { duration: 250 } }
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.fillStyle = "#00e5ff";
                    for (let y = 0; y < height; y += 4) ctx.fillRect(0, y, width, 1);
                }
            }

            MouseArea { anchors.fill: parent; onClicked: root.reveal() }

            // ---- content (fades + zooms out on reveal)
            Item {
                id: content
                anchors.fill: parent
                opacity: root.revealing ? 0 : 1
                scale: root.revealing ? 1.08 : 1
                Behavior on opacity { NumberAnimation { duration: 300 } }
                Behavior on scale { NumberAnimation { duration: 400; easing.type: Easing.InQuad } }

                // reactor, left of centre
                Item {
                    id: reactor
                    readonly property real r: 210 * win.s
                    x: parent.width * 0.36 - width / 2
                    y: parent.height / 2 - height / 2
                    width: r * 2.6; height: width

                    Repeater {
                        model: [
                            { radius: 1.00, thickness: 1.2, ticks: 120, tickLen: 6, segments: 1, gap: 0,   color: "#7300e5ff", period: 60000, reverse: false, delay: 0 },
                            { radius: 0.94, thickness: 4.5, ticks: 0,   tickLen: 0, segments: 3, gap: 26,  color: "#e600e5ff", period: 26000, reverse: false, delay: 80 },
                            { radius: 0.86, thickness: 1.6, ticks: 0,   tickLen: 0, segments: 48, gap: 3.5, color: "#99bd00ff", period: 34000, reverse: true,  delay: 160 },
                            { radius: 0.78, thickness: 14,  ticks: 0,   tickLen: 0, segments: 14, gap: 5,  color: "#2e00e5ff", period: 48000, reverse: false, delay: 240 },
                            { radius: 0.67, thickness: 3,   ticks: 0,   tickLen: 0, segments: 2, gap: 80,  color: "#e6ff2a6d", period: 7000,  reverse: false, delay: 320 }
                        ]
                        delegate: Ring {
                            id: ring
                            required property var modelData
                            anchors.centerIn: parent
                            radius: reactor.r * modelData.radius
                            thickness: modelData.thickness * win.s
                            ticks: modelData.ticks
                            tickLen: modelData.tickLen * win.s
                            segments: modelData.segments
                            gap: modelData.gap
                            color: modelData.color
                            period: modelData.period
                            reverse: modelData.reverse
                            opacity: 0
                            scale: 1.7
                            Component.onCompleted: assemble.start()
                            SequentialAnimation {
                                id: assemble
                                PauseAnimation { duration: modelData.delay }
                                ParallelAnimation {
                                    NumberAnimation { target: ring; property: "opacity"; to: 1; duration: 520; easing.type: Easing.OutCubic }
                                    NumberAnimation { target: ring; property: "scale"; to: 1; duration: 620; easing.type: Easing.OutBack; easing.overshoot: 1.2 }
                                }
                            }
                        }
                    }

                    // core glow
                    Rectangle {
                        anchors.centerIn: parent
                        width: reactor.r * 1.1; height: width; radius: width / 2
                        color: "transparent"
                        border.color: root.cyan; border.width: 1
                        opacity: 0.35
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width * 0.96; height: width; radius: width / 2
                            color: "#0d00e5ff"
                            SequentialAnimation on opacity {
                                loops: Animation.Infinite
                                NumberAnimation { from: 0.5; to: 1; duration: 900; easing.type: Easing.InOutSine }
                                NumberAnimation { from: 1; to: 0.5; duration: 900; easing.type: Easing.InOutSine }
                            }
                        }
                    }

                    // title types itself out in the core
                    Text {
                        id: title
                        anchors.centerIn: parent
                        property string full: "NEON//VOID"
                        property int n: 0
                        text: full.substring(0, n) + (n < full.length ? "_" : "")
                        font { family: root.mono; pixelSize: 34 * win.s; bold: true; letterSpacing: 6 * win.s }
                        color: root.cyan
                        style: Text.Outline; styleColor: "#4000e5ff"
                        Timer {
                            interval: 55; repeat: true
                            running: title.n < title.full.length
                            onTriggered: title.n++
                        }
                        // brief glitch jitter every so often
                        Timer {
                            interval: 900; repeat: true; running: title.n >= title.full.length
                            onTriggered: { glitch.restart(); }
                        }
                        SequentialAnimation {
                            id: glitch
                            PropertyAction { target: title; property: "color"; value: root.magenta }
                            PropertyAction { target: title; property: "anchors.horizontalCenterOffset"; value: 5 * win.s }
                            PauseAnimation { duration: 45 }
                            PropertyAction { target: title; property: "color"; value: "#0078ff" }
                            PropertyAction { target: title; property: "anchors.horizontalCenterOffset"; value: -4 * win.s }
                            PauseAnimation { duration: 40 }
                            PropertyAction { target: title; property: "color"; value: root.cyan }
                            PropertyAction { target: title; property: "anchors.horizontalCenterOffset"; value: 0 }
                        }
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.top: title.bottom; anchors.topMargin: 10 * win.s
                        text: "SESSION // INITIALIZING"
                        font { family: root.mono; pixelSize: 10 * win.s; letterSpacing: 2 * win.s }
                        color: root.cyan; opacity: 0.55
                    }
                }

                // subsystem readout, right of centre
                Column {
                    id: readout
                    x: parent.width * 0.56
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 9 * win.s

                    Row {
                        spacing: 12 * win.s
                        Rectangle { width: 3 * win.s; height: 18 * win.s; color: root.magenta; anchors.verticalCenter: parent.verticalCenter }
                        Text {
                            text: "SUBSYSTEMS"
                            font { family: root.mono; pixelSize: 15 * win.s; bold: true; letterSpacing: 5 * win.s }
                            color: root.magenta
                        }
                    }
                    Rectangle { width: 560 * win.s; height: 1; color: root.cyan; opacity: 0.35 }

                    Repeater {
                        model: root.lines
                        delegate: Item {
                            required property var modelData
                            required property int index
                            width: 560 * win.s; height: 22 * win.s
                            visible: index < root.shown
                            opacity: visible ? 1 : 0
                            x: visible ? 0 : 30 * win.s
                            Behavior on opacity { NumberAnimation { duration: 180 } }
                            Behavior on x { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                            readonly property color tone: modelData.state === 1 ? root.green
                                                        : modelData.state === 2 ? root.amber : root.red
                            Text {
                                id: lbl
                                width: 130 * win.s
                                text: modelData.label
                                font { family: root.mono; pixelSize: 13 * win.s; bold: true; letterSpacing: 2 * win.s }
                                color: root.cyan
                            }
                            Text {
                                x: lbl.width
                                width: 320 * win.s
                                elide: Text.ElideRight
                                text: modelData.detail
                                font { family: root.mono; pixelSize: 13 * win.s }
                                color: "#c9d1d9"; opacity: 0.85
                            }
                            Text {
                                anchors.right: parent.right
                                text: "[ " + (modelData.state === 1 ? "ONLINE" : modelData.state === 2 ? "STANDBY" : "OFFLINE") + " ]"
                                font { family: root.mono; pixelSize: 13 * win.s; bold: true }
                                color: parent.tone
                            }
                        }
                    }

                    Rectangle { width: 560 * win.s; height: 1; color: root.cyan; opacity: 0.35 }
                    Text {
                        opacity: verdictTimer.running || root.revealing ? 1 : 0
                        Behavior on opacity { NumberAnimation { duration: 200 } }
                        text: root.nominal ? "ALL SYSTEMS NOMINAL  //  WELCOME BACK, OPERATOR"
                                           : "SYSTEMS ONLINE WITH WARNINGS  //  WELCOME BACK, OPERATOR"
                        font { family: root.mono; pixelSize: 14 * win.s; bold: true; letterSpacing: 2 * win.s }
                        color: root.nominal ? root.green : root.amber
                    }
                }

                Text {
                    anchors { bottom: parent.bottom; right: parent.right; margins: 28 * win.s }
                    text: "PRESS ANY KEY TO SKIP"
                    font { family: root.mono; pixelSize: 10 * win.s; letterSpacing: 3 * win.s }
                    color: root.cyan; opacity: 0.35
                }
            }
        }
    }
}
