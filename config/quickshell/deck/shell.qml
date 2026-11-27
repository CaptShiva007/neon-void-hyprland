//@ pragma UseQApplication
// NEON//VOID command deck — notification daemon + slide-out control center (replaces mako).
//   qs -c deck                                   started by hyprland.lua
//   qs ipc -c deck call deck toggle|open|close   SUPER+N / waybar bell
//   qs ipc -c deck call deck dnd                 toggle do-not-disturb
//   qs ipc -c deck call deck clear               dismiss every notification
//   qs ipc -c deck call deck status              JSON for the waybar bell
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland
import Quickshell.Services.Notifications
import Quickshell.Services.Pipewire
import Quickshell.Services.Mpris

ShellRoot {
    id: root
    property bool open: false
    property bool dnd: false
    property var popups: []
    property var arrivals: ({})
    readonly property string scripts: Quickshell.env("HOME") + "/.config/hypr/scripts"
    readonly property var notifs: server.trackedNotifications.values

    function poke() { Quickshell.execDetached(["pkill", "-RTMIN+8", "waybar"]); }
    function sh(cmd) { Quickshell.execDetached(["sh", "-c", cmd]); }
    function dropPopup(n) { root.popups = root.popups.filter(p => p !== n); }

    // ---------------------------------------------------------------- notification daemon
    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodyMarkupSupported: true
        bodyHyperlinksSupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => {
            n.tracked = true;
            root.arrivals[n.id] = Date.now();
            if (!root.dnd || n.urgency === NotificationUrgency.Critical)
                root.popups = [n].concat(root.popups).slice(0, 4);
            n.closed.connect(() => root.dropPopup(n));
            root.poke();
        }
    }
    Connections {
        target: server.trackedNotifications
        function onValuesChanged() { root.poke(); }
    }

    IpcHandler {
        target: "deck"
        function toggle(): void { root.open = !root.open; }
        function open(): void { root.open = true; }
        function close(): void { root.open = false; }
        function dnd(): void { root.dnd = !root.dnd; root.poke(); }
        function clear(): void { for (const n of root.notifs.slice()) n.dismiss(); root.popups = []; }
        function status(): string {
            const c = root.notifs.length;
            return JSON.stringify({
                text: (root.dnd ? "\u{F009B}" : c ? "\u{F116B}" : "\u{F009A}") + (c ? " " + c : ""),
                tooltip: (root.dnd ? "Do not disturb — popups muted\n" : "") + c + " notification" + (c === 1 ? "" : "s") + "  ·  click: command deck",
                class: root.dnd ? "dnd" : c ? "unread" : "empty"
            });
        }
    }

    function focusedScreen() {
        const name = Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : "";
        const list = Quickshell.screens;
        for (let i = 0; i < list.length; i++) if (list[i].name === name) return list[i];
        return list[0];
    }

    // ---------------------------------------------------------------- popups (top-right)
    PanelWindow {
        id: popWin
        visible: root.popups.length > 0 && !root.open
        screen: root.focusedScreen()
        anchors { top: true; right: true }
        margins { top: 8; right: 12 }
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        implicitWidth: 384
        implicitHeight: Math.max(1, popCol.implicitHeight)
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "deck-popups"
        color: "transparent"

        Column {
            id: popCol
            spacing: 8
            Repeater {
                model: root.popups
                delegate: NotifCard {
                    id: pc
                    required property var modelData
                    notif: modelData
                    popup: true
                    arrived: root.arrivals[modelData.id] || Date.now()
                    onCloseRequested: root.dropPopup(modelData)
                    opacity: 0
                    x: 30
                    Component.onCompleted: { opacity = 1; x = 0; }
                    Behavior on opacity { NumberAnimation { duration: 220 } }
                    Behavior on x { NumberAnimation { duration: 260; easing.type: Easing.OutCubic } }
                    Timer {
                        // expireTimeout may arrive in seconds or ms; critical ones stay until handled
                        readonly property real t: pc.modelData.expireTimeout
                        interval: t > 0 ? (t < 1000 ? t * 1000 : t) : 6000
                        running: !pc.critical && !pc.hovered
                        onTriggered: root.dropPopup(pc.modelData)
                    }
                }
            }
        }
    }

    // ---------------------------------------------------------------- live state for the deck
    PwObjectTracker { objects: [Pipewire.defaultAudioSink, Pipewire.defaultAudioSource] }
    readonly property var sink: Pipewire.defaultAudioSink
    readonly property var source: Pipewire.defaultAudioSource

    property bool wifiOn: false
    property string ssid: ""
    property bool btOn: false
    property bool btService: false
    property bool nightOn: false
    property bool caffOn: false
    property bool recOn: false
    property real brightness: 0
    property string battery: ""
    Process {
        id: poll
        // one value per line, always 9 lines; every command is time-limited so nothing can stall the poll
        command: ["sh", "-c",
            "T=" + root.scripts + "/toggles.sh;" +
            "echo \"$(timeout 2 nmcli radio wifi)\";" +
            "echo \"$(timeout 2 nmcli -t -f active,ssid dev wifi 2>/dev/null | sed -n 's/^yes://p' | head -1)\";" +
            "systemctl is-active -q bluetooth && echo svc || echo nosvc;" +
            "systemctl is-active -q bluetooth && timeout 1 bluetoothctl show 2>/dev/null | grep -q 'Powered: yes' && echo on || echo off;" +
            "echo \"$($T nightlight status)\"; echo \"$($T caffeine status)\"; echo \"$($T record status)\";" +
            "echo \"$(timeout 1 brightnessctl -m 2>/dev/null | cut -d, -f4 | tr -d %)\";" +
            "echo \"$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -1)\""]
        stdout: StdioCollector {
            onStreamFinished: {
                const L = this.text.split("\n");
                root.wifiOn = L[0] === "enabled";
                root.ssid = L[1] || "";
                root.btService = L[2] === "svc";
                root.btOn = L[3] === "on";
                root.nightOn = L[4] === "on";
                root.caffOn = L[5] === "on";
                root.recOn = L[6] === "on";
                root.brightness = Number(L[7] || 0) / 100;
                root.battery = L[8] || "";
            }
        }
    }
    Timer { interval: 2000; running: root.open; repeat: true; triggeredOnStart: true; onTriggered: poll.running = true }
    function refreshSoon() { refresh.restart(); }
    Timer { id: refresh; interval: 450; onTriggered: poll.running = true }

    readonly property var player: {
        const ps = Mpris.players.values;
        return ps.find(p => p.isPlaying) || (ps.length ? ps[0] : null);
    }
    Timer { interval: 1000; running: root.open && root.player !== null; repeat: true; onTriggered: if (root.player) root.player.positionChanged() }

    // ---------------------------------------------------------------- the deck
    PanelWindow {
        id: panel
        visible: root.open || slide.running
        screen: root.focusedScreen()
        anchors { top: true; right: true; bottom: true }
        margins { top: 6; right: 10; bottom: 10 }
        exclusionMode: ExclusionMode.Normal
        exclusiveZone: 0
        implicitWidth: 428
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "deck"
        WlrLayershell.keyboardFocus: root.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
        color: "transparent"

        HyprlandFocusGrab {
            windows: [panel]
            active: root.open
            onCleared: root.open = false
        }

        Rectangle {
            id: sheet
            width: 428; height: parent.height
            x: root.open ? 0 : 444
            Behavior on x { NumberAnimation { id: slide; duration: 280; easing.type: Easing.OutCubic } }
            radius: 6
            color: Theme.bg
            border.color: Theme.a(Theme.cyan, 0.35)
            border.width: 1
            focus: root.open
            Keys.onEscapePressed: root.open = false

            // scanlines
            Canvas {
                anchors.fill: parent; opacity: 0.05
                onPaint: { const c = getContext("2d"); c.fillStyle = Theme.cyan; for (let y = 0; y < height; y += 4) c.fillRect(0, y, width, 1); }
            }

            Column {
                id: top
                x: 22; y: 20
                width: parent.width - 44
                spacing: 18

                // header
                Item {
                    width: parent.width; height: 56
                    Column {
                        Text { text: "NEON//VOID"; color: Theme.cyan; font.family: Theme.mono; font.pixelSize: 18; font.bold: true; font.letterSpacing: 4 }
                        Text { text: "COMMAND DECK"; color: Theme.a(Theme.cyan, 0.5); font.family: Theme.mono; font.pixelSize: 10; font.letterSpacing: 4 }
                    }
                    Column {
                        anchors.right: parent.right
                        Text {
                            id: clk
                            anchors.right: parent.right
                            text: Qt.formatTime(new Date(), "HH:mm")
                            color: Theme.text; font.family: Theme.mono; font.pixelSize: 28; font.bold: true
                            Timer { interval: 5000; running: root.open; repeat: true; triggeredOnStart: true; onTriggered: clk.text = Qt.formatTime(new Date(), "HH:mm") }
                        }
                        Text {
                            anchors.right: parent.right
                            text: Qt.formatDate(new Date(), "ddd dd MMM").toUpperCase() + (root.battery ? "  ·  \u{F0079} " + root.battery + "%" : "")
                            color: Theme.a(Theme.cyan, 0.6); font.family: Theme.mono; font.pixelSize: 10; font.letterSpacing: 1
                        }
                    }
                }

                // quick toggles
                Grid {
                    columns: 4
                    spacing: 8
                    Toggle {
                        icon: Theme.g(root.wifiOn ? 0xF05A9 : 0xF05AA); label: root.wifiOn ? (root.ssid || "WIFI").slice(0, 9).toUpperCase() : "WIFI"; on: root.wifiOn
                        onClicked: { root.sh("nmcli radio wifi " + (root.wifiOn ? "off" : "on")); root.wifiOn = !root.wifiOn; root.refreshSoon(); }
                        onRightClicked: { root.open = false; root.sh("nm-connection-editor"); }
                    }
                    Toggle {
                        icon: Theme.g(root.btOn ? 0xF00AF : 0xF00B2); label: "BLUETOOTH"; on: root.btOn; tone: "#4d9fff"
                        onClicked: {
                            if (!root.btService) {
                                root.sh("notify-send -a bluetooth 'BLUETOOTH // SERVICE OFFLINE' 'Enable it once with: sudo systemctl enable --now bluetooth'");
                                return;
                            }
                            root.sh("timeout 3 bluetoothctl power " + (root.btOn ? "off" : "on")); root.btOn = !root.btOn; root.refreshSoon();
                        }
                        onRightClicked: { root.open = false; root.sh("blueman-manager"); }
                    }
                    Toggle {
                        icon: Theme.g(root.dnd ? 0xF009B : 0xF009A); label: "SILENT"; on: root.dnd; tone: Theme.magenta
                        onClicked: { root.dnd = !root.dnd; root.poke(); }
                    }
                    Toggle {
                        icon: Theme.g(0xF0594); label: "NIGHT"; on: root.nightOn; tone: "#ffb347"
                        onClicked: { root.sh(root.scripts + "/toggles.sh nightlight toggle"); root.nightOn = !root.nightOn; root.refreshSoon(); }
                    }
                    Toggle {
                        icon: Theme.g(0xF0176); label: "CAFFEINE"; on: root.caffOn; tone: Theme.yellow
                        onClicked: { root.sh(root.scripts + "/toggles.sh caffeine toggle"); root.caffOn = !root.caffOn; root.refreshSoon(); }
                    }
                    Toggle {
                        icon: Theme.g(0xF044A); label: root.recOn ? "STOP REC" : "RECORD"; on: root.recOn; tone: "#ff003c"
                        onClicked: { root.open = false; root.sh(root.scripts + "/toggles.sh record toggle"); }
                        onRightClicked: { root.open = false; root.sh(root.scripts + "/toggles.sh record region"); }
                    }
                    Toggle {
                        readonly property bool muted: root.source && root.source.audio ? root.source.audio.muted : false
                        icon: Theme.g(muted ? 0xF036D : 0xF036C); label: muted ? "MIC OFF" : "MIC"; on: !muted; tone: Theme.green
                        onClicked: if (root.source && root.source.audio) root.source.audio.muted = !muted
                    }
                    Toggle {
                        icon: Theme.g(0xF0425); label: "POWER"; tone: Theme.magenta
                        onClicked: { root.open = false; root.sh(root.scripts + "/powermenu.sh"); }
                    }
                }

                // sliders
                Fader {
                    width: parent.width
                    icon: Theme.g(!root.sink || !root.sink.audio || root.sink.audio.muted ? 0xF075F : 0xF057E)
                    label: "OUTPUT  //  " + (root.sink ? (root.sink.description || root.sink.name || "").toUpperCase().slice(0, 26) : "—")
                    value: root.sink && root.sink.audio ? root.sink.audio.volume : 0
                    dim: !root.sink || !root.sink.audio || root.sink.audio.muted
                    onMoved: v => { if (root.sink && root.sink.audio) { root.sink.audio.muted = false; root.sink.audio.volume = v; } }
                    onIconClicked: if (root.sink && root.sink.audio) root.sink.audio.muted = !root.sink.audio.muted
                }
                Fader {
                    width: parent.width
                    icon: Theme.g(0xF00DF); label: "DISPLAY"; tone: Theme.yellow
                    value: root.brightness
                    onMoved: v => { root.brightness = Math.max(0.01, v); root.sh("brightnessctl -q set " + Math.max(1, Math.round(v * 100)) + "%"); }
                }

                // media
                Rectangle {
                    visible: root.player !== null
                    width: parent.width; height: 96; radius: 4
                    color: Theme.card; border.color: Theme.a(Theme.purple, 0.45)
                    Image {
                        id: art
                        x: 10; y: 10; width: 76; height: 76
                        source: root.player ? (root.player.trackArtUrl || "") : ""
                        fillMode: Image.PreserveAspectCrop; asynchronous: true
                        visible: status === Image.Ready
                    }
                    Rectangle {
                        x: 10; y: 10; width: 76; height: 76; visible: !art.visible
                        color: Theme.a(Theme.purple, 0.15); border.color: Theme.a(Theme.purple, 0.4)
                        Text { anchors.centerIn: parent; text: Theme.g(0xF075A); color: Theme.purple; font.family: Theme.mono; font.pixelSize: 30 }
                    }
                    Column {
                        x: 100; y: 10; width: parent.width - 112; spacing: 3
                        Text { width: parent.width; text: root.player ? (root.player.trackTitle || root.player.identity || "") : ""; color: Theme.text; font.family: Theme.mono; font.pixelSize: 12; font.bold: true; elide: Text.ElideRight }
                        Text { width: parent.width; text: root.player ? (root.player.trackArtist || "").toUpperCase() : ""; color: Theme.a(Theme.purple, 0.9); font.family: Theme.mono; font.pixelSize: 10; elide: Text.ElideRight }
                        Row {
                            spacing: 18; topPadding: 4
                            Repeater {
                                model: [
                                    { g: 0xF04AE, f: () => root.player.previous() },
                                    { g: -1, f: () => root.player.togglePlaying() },
                                    { g: 0xF04AD, f: () => root.player.next() }
                                ]
                                Text {
                                    required property var modelData
                                    text: Theme.g(modelData.g >= 0 ? modelData.g : (root.player && root.player.isPlaying ? 0xF03E4 : 0xF040A))
                                    color: mb.containsMouse ? Theme.cyan : Theme.text
                                    font.family: Theme.mono; font.pixelSize: 20
                                    MouseArea { id: mb; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: if (root.player) modelData.f() }
                                }
                            }
                        }
                        Rectangle {
                            width: parent.width; height: 3; radius: 1; color: Theme.a(Theme.purple, 0.2)
                            visible: root.player && root.player.lengthSupported && root.player.length > 0
                            Rectangle {
                                height: parent.height; radius: 1; color: Theme.purple
                                width: root.player && root.player.length > 0 ? parent.width * Math.min(1, root.player.position / root.player.length) : 0
                            }
                        }
                    }
                }

                // notifications header
                Item {
                    width: parent.width; height: 20
                    Text {
                        text: "SIGNALS  [" + root.notifs.length + "]" + (root.dnd ? "  ·  SILENT" : "")
                        color: Theme.cyan; font.family: Theme.mono; font.pixelSize: 11; font.letterSpacing: 3
                    }
                    Text {
                        anchors.right: parent.right
                        visible: root.notifs.length > 0
                        text: "CLEAR ALL"
                        color: clr.containsMouse ? Theme.magenta : Theme.a(Theme.magenta, 0.6)
                        font.family: Theme.mono; font.pixelSize: 10; font.letterSpacing: 2
                        MouseArea { id: clr; anchors.fill: parent; anchors.margins: -6; hoverEnabled: true; onClicked: { for (const n of root.notifs.slice()) n.dismiss(); root.popups = []; } }
                    }
                }
            }

            // notification history fills the rest
            ListView {
                id: list
                x: 22
                anchors.top: top.bottom; anchors.topMargin: 10
                anchors.bottom: parent.bottom; anchors.bottomMargin: 16
                width: parent.width - 44
                clip: true
                spacing: 8
                model: root.notifs.slice().reverse()
                delegate: NotifCard {
                    required property var modelData
                    notif: modelData
                    width: list.width
                    arrived: root.arrivals[modelData.id] || Date.now()
                    onCloseRequested: modelData.dismiss()
                }
                Text {
                    anchors.centerIn: parent
                    visible: list.count === 0
                    text: Theme.g(0xF009A) + "\nNO INCOMING SIGNALS"
                    horizontalAlignment: Text.AlignHCenter
                    color: Theme.a(Theme.cyan, 0.3); font.family: Theme.mono; font.pixelSize: 11; font.letterSpacing: 3
                    lineHeight: 1.6
                }
            }
        }
    }
}
