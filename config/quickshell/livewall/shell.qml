//@ pragma UseQApplication
// NEON//VOID live wallpaper — GPU shader scenes drawn behind your windows.
//   start:   LIVEWALL_SCENE=horizon qs -c livewall      (hypr/scripts/wallpaper.sh does this)
//   control: qs ipc -c livewall call wall scene <horizon|datarain|hud>
//            qs ipc -c livewall call wall next | pause | status
// Scenes freeze automatically while running on battery (set LIVEWALL_BATTERY=1 to keep animating),
// and the compositor stops drawing them while a fullscreen window covers the screen.
// LIVEWALL_SCALE=0.5 renders shaders at half resolution (≈4x cheaper, slightly softer).
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

ShellRoot {
    id: root
    readonly property var scenes: ["horizon", "datarain", "hud"]
    property string scene: scenes.indexOf(Quickshell.env("LIVEWALL_SCENE")) >= 0 ? Quickshell.env("LIVEWALL_SCENE") : "horizon"
    readonly property real quality: Number(Quickshell.env("LIVEWALL_SCALE")) > 0 ? Math.min(1, Number(Quickshell.env("LIVEWALL_SCALE"))) : 1
    property bool userPaused: false
    property bool onBattery: false
    readonly property bool animating: !userPaused && (!onBattery || Quickshell.env("LIVEWALL_BATTERY") === "1")
    property real t: 0

    readonly property color cyan: "#00e5ff"
    readonly property color magenta: "#ff2a6d"
    readonly property color purple: "#bd00ff"
    readonly property string mono: "JetBrainsMono Nerd Font"

    // shared clock for every shader (seconds); frozen while paused
    NumberAnimation on t {
        running: root.animating
        from: 0; to: 86400; duration: 86400 * 1000
        loops: Animation.Infinite
    }

    IpcHandler {
        target: "wall"
        function scene(name: string): void { if (root.scenes.indexOf(name) >= 0) root.scene = name; }
        function next(): void { root.scene = root.scenes[(root.scenes.indexOf(root.scene) + 1) % root.scenes.length]; }
        function pause(): void { root.userPaused = !root.userPaused; }
        function status(): string { return root.scene + (root.animating ? " (animating)" : " (paused)"); }
    }

    // battery check: any AC adapter online → on mains
    Process {
        id: power
        command: ["sh", "-c", "cat /sys/class/power_supply/A*/online 2>/dev/null | grep -q 1 && echo ac || echo bat"]
        stdout: StdioCollector { onStreamFinished: root.onBattery = this.text.trim() === "bat" }
    }
    Timer { interval: 20000; running: true; repeat: true; triggeredOnStart: true; onTriggered: power.running = true }

    // ---------------------------------------------------------------- telemetry for the HUD scene
    property real cpu: 0
    property var cpuHist: []
    property real mem: 0
    property string memText: ""
    property real temp: 0
    property real rx: 0
    property real tx: 0
    property var _prev: null
    Process {
        id: stats
        command: ["sh", "-c", "head -1 /proc/stat; grep -E '^(MemTotal|MemAvailable):' /proc/meminfo; cat /sys/class/thermal/thermal_zone*/temp 2>/dev/null | sort -n | tail -1; awk 'NR>2 && $1 !~ /lo:/ {r+=$2; t+=$10} END {print r, t}' /proc/net/dev"]
        stdout: StdioCollector {
            onStreamFinished: {
                const L = this.text.trim().split("\n");
                const c = L[0].split(/\s+/).slice(1).map(Number);
                const idle = c[3] + c[4], total = c.reduce((a, b) => a + b, 0);
                const memTotal = Number(L[1].split(/\s+/)[1]), memAvail = Number(L[2].split(/\s+/)[1]);
                const net = L[4].split(/\s+/).map(Number);
                const now = Date.now();
                if (root._prev) {
                    const dt = (now - root._prev.now) / 1000;
                    root.cpu = Math.max(0, Math.min(1, 1 - (idle - root._prev.idle) / Math.max(1, total - root._prev.total)));
                    root.rx = (net[0] - root._prev.rx) / dt;
                    root.tx = (net[1] - root._prev.tx) / dt;
                    const h = root.cpuHist.slice(-59); h.push(root.cpu); root.cpuHist = h;
                }
                root._prev = { idle: idle, total: total, rx: net[0], tx: net[1], now: now };
                root.mem = 1 - memAvail / memTotal;
                root.memText = ((memTotal - memAvail) / 1048576).toFixed(1) + " / " + (memTotal / 1048576).toFixed(1) + " GB";
                root.temp = Number(L[3]) / 1000;
            }
        }
    }
    Timer { interval: 1500; running: root.scene === "hud" && root.animating; repeat: true; triggeredOnStart: true; onTriggered: stats.running = true }

    function rate(b) {
        return b > 1048576 ? (b / 1048576).toFixed(1) + " MB/s" : b > 1024 ? (b / 1024).toFixed(0) + " KB/s" : b.toFixed(0) + " B/s";
    }

    // ---------------------------------------------------------------- one wallpaper per monitor
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Bottom          // above the static wallpaper, below windows
            WlrLayershell.namespace: "livewall"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region {}                               // clicks fall through to the desktop
            color: "black"

            Item {
                id: canvas
                anchors.fill: parent

                // shader background (all scenes)
                ShaderEffect {
                    anchors.fill: parent
                    property real time: root.t
                    property vector2d res: Qt.vector2d(width, height)
                    fragmentShader: Quickshell.shellPath("shaders/" + (root.scene === "hud" ? "holofield" : root.scene) + ".frag.qsb")
                    layer.enabled: root.quality < 1
                    layer.textureSize: Qt.size(width * root.quality, height * root.quality)
                    layer.smooth: true
                }

                // cross-fade when the scene changes
                Rectangle {
                    id: fader
                    anchors.fill: parent
                    color: "black"
                    opacity: 0
                    Connections {
                        target: root
                        function onSceneChanged() { fadeAnim.restart(); }
                    }
                    SequentialAnimation {
                        id: fadeAnim
                        PropertyAction { target: fader; property: "opacity"; value: 1 }
                        NumberAnimation { target: fader; property: "opacity"; to: 0; duration: 700; easing.type: Easing.OutCubic }
                    }
                }

                Loader {
                    anchors.fill: parent
                    active: root.scene === "hud"
                    sourceComponent: hudScene
                }
            }
        }
    }

    // ---------------------------------------------------------------- HUD overlay (QML, on top of holofield)
    Component {
        id: hudScene
        Item {
            id: hud
            readonly property real s: Math.min(width, height) / 1080

            // big reactor, right of centre
            Item {
                id: reactor
                x: hud.width * 0.68 - width / 2
                y: hud.height * 0.52 - height / 2
                width: 1; height: 1
                readonly property real s: hud.s * 1.15
                Ring { anchors.centerIn: parent; radius: 300 * reactor.s; ticks: 180; tickLen: 6 * reactor.s; thickness: 1; color: root.cyan; opacity: 0.35; period: root.animating ? 180000 : 0 }
                Ring { anchors.centerIn: parent; radius: 268 * reactor.s; thickness: 4 * reactor.s; segments: 4; gap: 22; color: root.cyan; opacity: 0.6; period: root.animating ? 30000 : 0 }
                Ring { anchors.centerIn: parent; radius: 246 * reactor.s; thickness: 1.5 * reactor.s; segments: 64; gap: 3; color: root.purple; opacity: 0.55; period: root.animating ? 45000 : 0; reverse: true }
                Ring { anchors.centerIn: parent; radius: 214 * reactor.s; thickness: 18 * reactor.s; segments: 16; gap: 5; color: root.cyan; opacity: 0.14; period: root.animating ? 60000 : 0; reverse: true }
                Ring { anchors.centerIn: parent; radius: 182 * reactor.s; thickness: 3 * reactor.s; segments: 3; gap: 50; color: root.magenta; opacity: 0.75; period: root.animating ? 9000 : 0 }
                // CPU load arc
                Canvas {
                    id: loadArc
                    anchors.centerIn: parent
                    width: 340 * reactor.s; height: width
                    property real v: root.cpu
                    Behavior on v { NumberAnimation { duration: 900; easing.type: Easing.OutCubic } }
                    onVChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d"); ctx.reset();
                        const c = width / 2, r = c - 8 * reactor.s;
                        ctx.lineWidth = 6 * reactor.s;
                        ctx.strokeStyle = Qt.rgba(0, 0.9, 1, 0.12);
                        ctx.beginPath(); ctx.arc(c, c, r, 0, Math.PI * 2); ctx.stroke();
                        ctx.strokeStyle = v > 0.8 ? root.magenta : root.cyan;
                        ctx.beginPath(); ctx.arc(c, c, r, -Math.PI / 2, -Math.PI / 2 + v * Math.PI * 2); ctx.stroke();
                    }
                }
                // radar sweep
                Item {
                    anchors.centerIn: parent
                    width: 300 * reactor.s; height: width
                    Rectangle {
                        x: parent.width / 2; y: parent.height / 2 - height / 2
                        width: parent.width / 2; height: 2 * reactor.s
                        transformOrigin: Item.Left
                        gradient: Gradient {
                            orientation: Gradient.Horizontal
                            GradientStop { position: 0; color: "transparent" }
                            GradientStop { position: 1; color: root.cyan }
                        }
                        RotationAnimation on rotation { running: root.animating; from: 0; to: 360; duration: 4000; loops: Animation.Infinite }
                    }
                }
                Column {
                    anchors.centerIn: parent
                    spacing: 2 * reactor.s
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: Math.round(root.cpu * 100) + "%"
                        color: root.cpu > 0.8 ? root.magenta : "#e6fbff"
                        font.family: root.mono; font.pixelSize: 54 * reactor.s; font.bold: true
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "CORE LOAD"
                        color: Qt.rgba(0, 0.9, 1, 0.6)
                        font.family: root.mono; font.pixelSize: 13 * reactor.s; font.letterSpacing: 5 * reactor.s
                    }
                }
            }

            // telemetry column on the left
            Column {
                x: hud.width * 0.08
                anchors.verticalCenter: parent.verticalCenter
                spacing: 26 * hud.s

                Column {
                    spacing: 0
                    Text {
                        id: bigClock
                        text: Qt.formatTime(new Date(), "HH:mm")
                        color: "#e6fbff"
                        font.family: root.mono; font.pixelSize: 120 * hud.s; font.bold: true
                        style: Text.Outline; styleColor: Qt.rgba(0, 0.9, 1, 0.25)
                        Timer { interval: 1000; running: true; repeat: true; onTriggered: { bigClock.text = Qt.formatTime(new Date(), "HH:mm"); dateLine.text = Qt.formatDate(new Date(), "dddd · dd MMMM yyyy").toUpperCase(); } }
                    }
                    Text {
                        id: dateLine
                        text: Qt.formatDate(new Date(), "dddd · dd MMMM yyyy").toUpperCase()
                        color: root.cyan
                        font.family: root.mono; font.pixelSize: 16 * hud.s; font.letterSpacing: 4 * hud.s
                    }
                }

                Rectangle { width: 420 * hud.s; height: 1; color: Qt.rgba(0, 0.9, 1, 0.3) }

                component Meter: Column {
                    property string label
                    property string value
                    property real fill
                    property color tone: root.cyan
                    spacing: 6 * hud.s
                    Row {
                        width: 420 * hud.s
                        Text { text: label; width: parent.width / 2; color: Qt.rgba(0, 0.9, 1, 0.6); font.family: root.mono; font.pixelSize: 13 * hud.s; font.letterSpacing: 3 * hud.s }
                        Text { text: value; width: parent.width / 2; horizontalAlignment: Text.AlignRight; color: tone; font.family: root.mono; font.pixelSize: 13 * hud.s }
                    }
                    Rectangle {
                        width: 420 * hud.s; height: 4 * hud.s; color: Qt.rgba(0, 0.9, 1, 0.1)
                        Rectangle {
                            height: parent.height; color: tone
                            width: parent.width * Math.max(0, Math.min(1, fill))
                            Behavior on width { NumberAnimation { duration: 800; easing.type: Easing.OutCubic } }
                        }
                    }
                }

                Meter { label: "CPU"; value: Math.round(root.cpu * 100) + " %"; fill: root.cpu; tone: root.cpu > 0.8 ? root.magenta : root.cyan }
                Meter { label: "MEMORY"; value: root.memText; fill: root.mem; tone: root.purple }
                Meter { label: "THERMAL"; value: root.temp.toFixed(0) + " °C"; fill: root.temp / 100; tone: root.temp > 80 ? root.magenta : "#fcee0c" }

                // CPU history sparkline
                Canvas {
                    id: spark
                    width: 420 * hud.s; height: 70 * hud.s
                    property var hist: root.cpuHist
                    onHistChanged: requestPaint()
                    onPaint: {
                        const ctx = getContext("2d"); ctx.reset();
                        ctx.strokeStyle = Qt.rgba(0, 0.9, 1, 0.15); ctx.lineWidth = 1;
                        for (let i = 0; i <= 4; i++) { ctx.beginPath(); ctx.moveTo(0, i * height / 4); ctx.lineTo(width, i * height / 4); ctx.stroke(); }
                        if (hist.length < 2) return;
                        const dx = width / 59;
                        ctx.beginPath();
                        for (let i = 0; i < hist.length; i++) {
                            const x = width - (hist.length - 1 - i) * dx, y = height - hist[i] * height;
                            i ? ctx.lineTo(x, y) : ctx.moveTo(x, y);
                        }
                        ctx.strokeStyle = root.cyan; ctx.lineWidth = 2 * hud.s; ctx.stroke();
                        ctx.lineTo(width, height); ctx.lineTo(width - (hist.length - 1) * dx, height); ctx.closePath();
                        ctx.fillStyle = Qt.rgba(0, 0.9, 1, 0.08); ctx.fill();
                    }
                }

                Row {
                    spacing: 40 * hud.s
                    Text { text: "▼ " + root.rate(root.rx); color: root.cyan; font.family: root.mono; font.pixelSize: 13 * hud.s }
                    Text { text: "▲ " + root.rate(root.tx); color: root.magenta; font.family: root.mono; font.pixelSize: 13 * hud.s }
                }
            }

            // footer tag
            Text {
                anchors.bottom: parent.bottom; anchors.bottomMargin: 40 * hud.s
                x: hud.width * 0.08
                text: "NEON//VOID  ·  HOLOGRAPHIC TELEMETRY FIELD  ·  " + (root.animating ? "LIVE" : "STANDBY")
                color: Qt.rgba(0, 0.9, 1, 0.4)
                font.family: root.mono; font.pixelSize: 11 * hud.s; font.letterSpacing: 4 * hud.s
            }
        }
    }
}
