//@ pragma UseQApplication
// NEON//VOID holographic power menu — run with `qs -c powermenu` (scripts/powermenu.sh toggles it).
// Keys: ←/→ (or Tab) select, Enter/Space activate, 1-5 jump, Esc/click outside abort.
// Logout / reboot / shutdown ask for a second press within 3 s.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    readonly property color cyan: "#00e5ff"
    readonly property color amber: "#ff9f1c"
    readonly property color red: "#ff2a6d"
    readonly property string mono: "JetBrainsMono Nerd Font"

    // Nerd Font glyphs built from code points so nothing can strip them
    function g(cp) { return String.fromCodePoint(cp); }

    readonly property var actions: [
        { label: "lock",     icon: g(0xF033E), desc: "SECURE TERMINAL // ENGAGE LOCKSCREEN",  confirm: false, color: cyan,
          cmd: ["loginctl", "lock-session"] },
        { label: "suspend",  icon: g(0xF04B2), desc: "STANDBY MODE // PRESERVE STATE IN RAM", confirm: false, color: cyan,
          cmd: ["systemctl", "suspend"] },
        { label: "logout",   icon: g(0xF0343), desc: "TERMINATE SESSION // EXIT HYPRLAND",    confirm: true,  color: cyan,
          cmd: ["hyprctl", "dispatch", "hl.dsp.exit()"] },
        { label: "reboot",   icon: g(0xF0709), desc: "FULL SYSTEM RESTART SEQUENCE",          confirm: true,  color: amber,
          cmd: ["systemctl", "reboot"] },
        { label: "shutdown", icon: g(0xF0425), desc: "POWER DOWN ALL SYSTEMS",                confirm: true,  color: red,
          cmd: ["systemctl", "poweroff"] }
    ]

    property int sel: 0
    property int armed: -1
    property bool executing: false
    property string sysinfo: ""

    function activate(i) {
        if (executing) return;
        sel = i;
        const a = actions[i];
        if (a.confirm && armed !== i) { armed = i; armTimer.restart(); return; }
        executing = true;
        armed = -1;
        execTimer.restart();
    }

    Timer { id: armTimer; interval: 3000; onTriggered: root.armed = -1 }
    Timer {
        id: execTimer
        interval: 450
        onTriggered: { Quickshell.execDetached(root.actions[root.sel].cmd); Qt.quit(); }
    }

    Process {
        running: true
        command: ["sh", "-c", "printf '%s|%s|%s|%s' \"$(uptime -p | sed 's/^up //')\" \"$(uname -r)\" \"$(cat /proc/sys/kernel/hostname)\" \"$USER\""]
        stdout: StdioCollector { onStreamFinished: root.sysinfo = this.text }
    }

    PanelWindow {
        id: win
        // open on the monitor that has focus
        screen: {
            const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
            const list = Quickshell.screens;
            for (let i = 0; i < list.length; i++) if (list[i].name === name) return list[i];
            return list[0];
        }
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive
        WlrLayershell.namespace: "power-hud"
        color: "transparent"

        FocusScope {
            id: hud
            anchors.fill: parent
            focus: true
            readonly property real s: Math.min(width, height) / 1080
            readonly property real orbit: 372 * s

            Keys.onPressed: event => {
                const n = root.actions.length;
                if (event.key === Qt.Key_Escape) Qt.quit();
                else if (event.key === Qt.Key_Right || event.key === Qt.Key_Down || event.key === Qt.Key_Tab || event.key === Qt.Key_L)
                    { root.sel = (root.sel + 1) % n; root.armed = -1; }
                else if (event.key === Qt.Key_Left || event.key === Qt.Key_Up || event.key === Qt.Key_Backtab || event.key === Qt.Key_H)
                    { root.sel = (root.sel + n - 1) % n; root.armed = -1; }
                else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)
                    root.activate(root.sel);
                else if (event.key >= Qt.Key_1 && event.key < Qt.Key_1 + n)
                    root.activate(event.key - Qt.Key_1);
                else return;
                event.accepted = true;
            }

            // backdrop: dark holo-blue wash + scanlines; click anywhere empty to abort
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: "#d0020a14" }
                    GradientStop { position: 1; color: "#e6000408" }
                }
                MouseArea { anchors.fill: parent; onClicked: Qt.quit() }
            }
            Canvas {
                anchors.fill: parent
                opacity: 0.07
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.fillStyle = root.cyan;
                    for (let y = 0; y < height; y += 4) ctx.fillRect(0, y, width, 1);
                }
            }
            // faint hex grid around the reactor
            Canvas {
                anchors.centerIn: parent
                width: 1100 * hud.s; height: width
                opacity: 0.05
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.strokeStyle = root.cyan;
                    ctx.lineWidth = 1;
                    const r = 28 * hud.s, w = Math.sqrt(3) * r;
                    for (let row = 0; row * r * 1.5 < height + r; row++)
                        for (let col = 0; col * w < width + w; col++) {
                            const cx = col * w + (row % 2 ? w / 2 : 0), cy = row * r * 1.5;
                            ctx.beginPath();
                            for (let i = 0; i < 6; i++) {
                                const a = (60 * i - 30) * Math.PI / 180;
                                const px = cx + r * Math.cos(a), py = cy + r * Math.sin(a);
                                i ? ctx.lineTo(px, py) : ctx.moveTo(px, py);
                            }
                            ctx.closePath();
                            ctx.stroke();
                        }
                }
            }

            // ------------------------------------------------ everything that boots in
            Item {
                id: stage
                anchors.fill: parent
                opacity: 0
                scale: 0.88
                Component.onCompleted: { opacity = 1; scale = 1; }
                Behavior on opacity { NumberAnimation { duration: 380; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 480; easing.type: Easing.OutBack } }

                // connector beam from core to the selected node
                Rectangle {
                    id: beam
                    readonly property real ang: -90 + root.sel * 360 / root.actions.length
                    x: parent.width / 2
                    y: parent.height / 2 - height / 2
                    width: hud.orbit - 52 * hud.s
                    height: 2 * hud.s
                    transformOrigin: Item.Left
                    rotation: ang
                    Behavior on rotation { RotationAnimation { duration: 220; direction: RotationAnimation.Shortest; easing.type: Easing.OutCubic } }
                    gradient: Gradient {
                        orientation: Gradient.Horizontal
                        GradientStop { position: 0.44; color: "transparent" }
                        GradientStop { position: 0.46; color: Qt.rgba(0, 0.9, 1, 0.25) }
                        GradientStop { position: 1; color: root.armed >= 0 ? root.amber : root.actions[root.sel].color }
                    }
                    SequentialAnimation on opacity {
                        loops: Animation.Infinite
                        NumberAnimation { to: 0.45; duration: 700 }
                        NumberAnimation { to: 1; duration: 700 }
                    }
                }

                // ---------------- arc reactor
                Item {
                    id: reactor
                    anchors.centerIn: parent
                    readonly property real s: hud.s
                    property color tone: root.armed >= 0 ? root.amber : root.cyan
                    Behavior on tone { ColorAnimation { duration: 200 } }

                    Ring { anchors.centerIn: parent; radius: 250 * reactor.s; ticks: 120; tickLen: 5 * reactor.s; thickness: 1; color: reactor.tone; opacity: 0.45; period: 120000 }
                    Ring { anchors.centerIn: parent; radius: 222 * reactor.s; thickness: 5 * reactor.s; segments: 3; gap: 28; color: reactor.tone; opacity: 0.85; period: 22000 }
                    Ring { anchors.centerIn: parent; radius: 205 * reactor.s; thickness: 1.5 * reactor.s; segments: 48; gap: 4; color: reactor.tone; opacity: 0.5; period: 34000; reverse: true }
                    Ring { anchors.centerIn: parent; radius: 182 * reactor.s; thickness: 14 * reactor.s; segments: 12; gap: 6; color: reactor.tone; opacity: 0.22; period: 50000; reverse: true }
                    Ring { anchors.centerIn: parent; radius: 158 * reactor.s; thickness: 3 * reactor.s; segments: 2; gap: 80; color: reactor.tone; opacity: 0.9; period: 7000 }
                    Ring { anchors.centerIn: parent; radius: 146 * reactor.s; thickness: 1 * reactor.s; segments: 1; color: reactor.tone; opacity: 0.4; period: 0 }

                    // glowing core
                    Rectangle {
                        anchors.centerIn: parent
                        width: 270 * reactor.s; height: width; radius: width / 2
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.rgba(reactor.tone.r, reactor.tone.g, reactor.tone.b, 0.18) }
                            GradientStop { position: 1; color: Qt.rgba(reactor.tone.r, reactor.tone.g, reactor.tone.b, 0.02) }
                        }
                        border.color: Qt.rgba(reactor.tone.r, reactor.tone.g, reactor.tone.b, 0.6)
                        border.width: 1
                        SequentialAnimation on opacity {
                            loops: Animation.Infinite
                            NumberAnimation { to: 0.6; duration: 1600; easing.type: Easing.InOutSine }
                            NumberAnimation { to: 1; duration: 1600; easing.type: Easing.InOutSine }
                        }
                    }

                    Column {
                        anchors.centerIn: parent
                        spacing: 6 * reactor.s
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "NEON//VOID"
                            color: reactor.tone
                            font.family: root.mono
                            font.pixelSize: 30 * reactor.s
                            font.bold: true
                            font.letterSpacing: 5 * reactor.s
                        }
                        Text {
                            anchors.horizontalCenter: parent.horizontalCenter
                            text: "POWER PROTOCOL"
                            color: Qt.rgba(reactor.tone.r, reactor.tone.g, reactor.tone.b, 0.6)
                            font.family: root.mono
                            font.pixelSize: 11 * reactor.s
                            font.letterSpacing: 4 * reactor.s
                        }
                        Item { width: 1; height: 8 * reactor.s }
                        Text {
                            id: clock
                            anchors.horizontalCenter: parent.horizontalCenter
                            color: "#e6fbff"
                            font.family: root.mono
                            font.pixelSize: 22 * reactor.s
                            text: Qt.formatTime(new Date(), "HH:mm:ss")
                            Timer { interval: 1000; running: true; repeat: true; onTriggered: clock.text = Qt.formatTime(new Date(), "HH:mm:ss") }
                        }
                    }
                }

                // ---------------- action nodes on the orbit
                Repeater {
                    model: root.actions.length
                    Node {
                        required property int index
                        readonly property real ang: (-90 + index * 360 / root.actions.length) * Math.PI / 180
                        s: hud.s
                        x: stage.width / 2 + Math.cos(ang) * hud.orbit - width / 2
                        y: stage.height / 2 + Math.sin(ang) * hud.orbit - 52 * hud.s
                        icon: root.actions[index].icon
                        label: root.actions[index].label
                        key: String(index + 1)
                        accent: root.actions[index].color
                        selected: root.sel === index
                        armed: root.armed === index
                        onHovered: { if (root.sel !== index) { root.sel = index; root.armed = -1; } }
                        onClicked: root.activate(index)
                    }
                }

                // ---------------- status line under the reactor
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: parent.height / 2 + hud.orbit + 72 * hud.s
                    spacing: 8 * hud.s
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        readonly property var a: root.actions[root.sel]
                        text: root.executing ? "EXECUTING " + a.label.toUpperCase() + " …"
                            : root.armed >= 0 ? "⚠ CONFIRM " + a.label.toUpperCase() + " — PRESS AGAIN"
                            : "> " + a.desc
                        color: root.armed >= 0 || root.executing ? root.amber : root.cyan
                        font.family: root.mono
                        font.pixelSize: 15 * hud.s
                        font.letterSpacing: 2 * hud.s
                    }
                    // confirmation countdown
                    Rectangle {
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: 320 * hud.s; height: 2 * hud.s
                        color: Qt.rgba(1, 0.62, 0.11, 0.2)
                        visible: root.armed >= 0
                        Rectangle {
                            id: bar
                            height: parent.height; color: root.amber
                            width: parent.width
                            NumberAnimation on width {
                                id: countdown
                                running: root.armed >= 0
                                from: 320 * hud.s; to: 0; duration: 3000
                            }
                        }
                    }
                }

                // ---------------- HUD corner readouts
                component Readout: Text {
                    color: Qt.rgba(0, 0.9, 1, 0.55)
                    font.family: root.mono
                    font.pixelSize: 12 * hud.s
                    lineHeight: 1.4
                }
                readonly property var info: root.sysinfo.split("|")
                Readout {
                    x: 48 * hud.s; y: 40 * hud.s
                    text: "BLACKARCH // HYPRLAND CORE\nUSER  " + (stage.info[3] || "—").toUpperCase()
                        + "\nHOST  " + (stage.info[2] || "—").toUpperCase()
                }
                Readout {
                    anchors.right: parent.right; anchors.rightMargin: 48 * hud.s; y: 40 * hud.s
                    horizontalAlignment: Text.AlignRight
                    text: Qt.formatDate(new Date(), "dddd, dd MMM yyyy").toUpperCase()
                        + "\nUPTIME  " + (stage.info[0] || "—").toUpperCase()
                        + "\nKERNEL  " + (stage.info[1] || "—")
                }
                Readout {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom; anchors.bottomMargin: 36 * hud.s
                    text: "←/→ SELECT     ENTER EXECUTE     1-5 DIRECT     ESC ABORT"
                    font.letterSpacing: 2 * hud.s
                }

                // corner brackets
                Repeater {
                    model: 4
                    Canvas {
                        required property int index
                        readonly property bool r: index % 2 === 1
                        readonly property bool b: index >= 2
                        width: 60 * hud.s; height: width
                        x: r ? stage.width - width - 24 * hud.s : 24 * hud.s
                        y: b ? stage.height - height - 24 * hud.s : 24 * hud.s
                        opacity: 0.6
                        onPaint: {
                            const ctx = getContext("2d");
                            ctx.strokeStyle = root.cyan;
                            ctx.lineWidth = 2;
                            const x0 = r ? width : 0, y0 = b ? height : 0;
                            ctx.beginPath();
                            ctx.moveTo(x0, b ? 0 : height);
                            ctx.lineTo(x0, y0);
                            ctx.lineTo(r ? 0 : width, y0);
                            ctx.stroke();
                        }
                    }
                }
            }

            // white flash on execute
            Rectangle {
                anchors.fill: parent
                color: root.actions[root.sel].color
                opacity: root.executing ? 0.25 : 0
                Behavior on opacity { NumberAnimation { duration: 400 } }
            }
        }
    }
}
