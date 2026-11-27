//@ pragma UseQApplication
// NEON//VOID workspace overview — a daemon started by hyprland.lua (`qs -c overview`), driven over IPC:
//   qs ipc -c overview call overview toggle     → open/close (3-finger swipe)
//   qs ipc -c overview call overview cycle      → SUPER+TAB: open on the next window / step forward
//   qs ipc -c overview call overview cycleBack  → SUPER+SHIFT+TAB: step back
// Opened with SUPER+TAB it acts like alt-tab: release SUPER to jump to the highlighted window.
// Otherwise: click a window (or arrows + Enter) to focus it, click a workspace to go there,
// middle-click a window to close it, Esc / click outside to dismiss.
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

ShellRoot {
    id: root

    readonly property color cyan: "#00e5ff"
    readonly property color amber: "#ff9f1c"
    readonly property color magenta: "#ff2a6d"
    readonly property string mono: "JetBrainsMono Nerd Font"
    readonly property var kanji: ["", "一", "二", "三", "四", "五", "六", "七", "八", "九", "十"]

    property bool open: false
    property bool holdMode: false      // opened by SUPER+TAB → releasing SUPER activates
    property int pendingStep: 0        // cycle requested before data arrived
    property var monitors: []
    property var workspaces: []        // [{ id, monitor, windows: [...] }]
    property var order: []             // every window, in cycling order
    property string activeAddr: ""
    property int activeWs: 1
    property int sel: -1

    // ---------------------------------------------------------------- IPC
    IpcHandler {
        target: "overview"
        function toggle(): void { root.open ? root.close() : root.show(false, 0); }
        function cycle(): void { root.open ? root.step(1) : root.show(true, 1); }
        function cycleBack(): void { root.open ? root.step(-1) : root.show(true, -1); }
        function close(): void { root.close(); }
    }

    function show(hold, stepDir) {
        holdMode = hold;
        pendingStep = stepDir;
        sel = -1;
        refresh();
        open = true;
    }
    function close() { open = false; holdMode = false; }
    function step(d) {
        if (order.length === 0) return;
        sel = ((sel < 0 ? 0 : sel) + d + order.length) % order.length;
    }
    function hypr(cmd) { Quickshell.execDetached(["hyprctl", "dispatch", cmd]); }
    function focusWindow(w) { hypr("hl.dsp.focus({ window = 'address:" + w.address + "' })"); close(); }
    function gotoWs(id) { hypr("hl.dsp.focus({ workspace = " + id + " })"); close(); }
    function closeWindow(w) { hypr("hl.dsp.window.close({ window = 'address:" + w.address + "' })"); refreshSoon.restart(); }
    function activate() { if (sel >= 0 && sel < order.length) focusWindow(order[sel]); else close(); }

    // ---------------------------------------------------------------- data
    function refresh() { if (!snap.running) snap.running = true; }
    Timer { id: refreshSoon; interval: 120; onTriggered: root.refresh() }
    Connections {
        target: Hyprland
        function onRawEvent(ev) {
            if (root.open && /^(openwindow|closewindow|movewindow|windowtitle|changefloatingmode|fullscreen)/.test(ev.name))
                refreshSoon.restart();
        }
    }

    Process {
        id: snap
        command: ["sh", "-c", "printf '{\"clients\":%s,\"monitors\":%s,\"active\":%s,\"ws\":%s}' \"$(hyprctl -j clients)\" \"$(hyprctl -j monitors)\" \"$(hyprctl -j activewindow)\" \"$(hyprctl -j activeworkspace)\""]
        stdout: StdioCollector { onStreamFinished: root.ingest(this.text) }
    }

    function ingest(text) {
        let d;
        try { d = JSON.parse(text); } catch (e) { console.warn("overview: bad hyprctl json", e); return; }
        monitors = d.monitors;
        activeAddr = (d.active && d.active.address) || "";
        activeWs = (d.ws && d.ws.id) || 1;

        const byId = {};
        const ensure = (id, mon) => byId[id] || (byId[id] = { id: id, monitor: mon, windows: [] });
        ensure(activeWs, d.ws ? d.ws.monitorID : 0);
        for (const c of d.clients) {
            if (!c.mapped || c.hidden || c.workspace.id <= 0) continue;   // skip special workspaces (scratch, minimized)
            ensure(c.workspace.id, c.monitor).windows.push(c);
        }
        const list = Object.values(byId).sort((a, b) => a.id - b.id);
        const all = [];
        for (const ws of list) {
            ws.windows.sort((a, b) => (a.floating - b.floating) || (a.at[0] - b.at[0]) || (a.at[1] - b.at[1]));
            for (const w of ws.windows) all.push(w);
        }
        workspaces = list;
        order = all;

        // keep the selection on the same window across refreshes
        const prev = sel >= 0 && sel < order.length ? order[sel].address : null;
        let i = all.findIndex(w => w.address === (prev || activeAddr));
        if (pendingStep !== 0 && all.length > 0) {
            i = ((i < 0 ? 0 : i) + pendingStep + all.length) % all.length;
            if (all.length === 1) i = 0;
            pendingStep = 0;
        }
        sel = i;
    }

    function monitorOf(id) {
        for (const m of monitors) if (m.id === id) return m;
        return monitors.length ? monitors[0] : { x: 0, y: 0, width: 1920, height: 1080, scale: 1 };
    }
    function toplevelFor(addr) {
        const want = addr.replace(/^0x/, "");
        const tl = Hyprland.toplevels.values;
        for (let i = 0; i < tl.length; i++)
            if (String(tl[i].address).replace(/^0x/, "") === want) return tl[i].wayland;
        return null;
    }
    function iconFor(cls) {
        if (!cls) return "";
        const e = DesktopEntries.heuristicLookup(cls);
        return Quickshell.iconPath(e ? e.icon : cls.toLowerCase(), true);
    }

    // ---------------------------------------------------------------- UI
    PanelWindow {
        id: win
        visible: root.open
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
        WlrLayershell.namespace: "overview-hud"
        color: "transparent"

        FocusScope {
            id: hud
            anchors.fill: parent
            focus: true
            readonly property real s: Math.min(width, height) / 1080

            Keys.onPressed: event => {
                const k = event.key;
                if (k === Qt.Key_Escape) root.close();
                else if (k === Qt.Key_Right || k === Qt.Key_Down || k === Qt.Key_Tab || k === Qt.Key_L || k === Qt.Key_J) root.step(1);
                else if (k === Qt.Key_Left || k === Qt.Key_Up || k === Qt.Key_Backtab || k === Qt.Key_H || k === Qt.Key_K) root.step(-1);
                else if (k === Qt.Key_Return || k === Qt.Key_Enter || k === Qt.Key_Space) root.activate();
                else if (k === Qt.Key_Delete || k === Qt.Key_Q) { if (root.sel >= 0) root.closeWindow(root.order[root.sel]); }
                else if (k >= Qt.Key_1 && k <= Qt.Key_9) root.gotoWs(k - Qt.Key_0);
                else if (k === Qt.Key_0) root.gotoWs(10);
                else return;
                event.accepted = true;
            }
            // alt-tab behaviour: letting go of SUPER jumps to the highlighted window
            Keys.onReleased: event => {
                if (root.holdMode && (event.key === Qt.Key_Super_L || event.key === Qt.Key_Super_R || event.key === Qt.Key_Meta)) {
                    event.accepted = true;
                    root.activate();
                }
            }

            // backdrop
            Rectangle {
                anchors.fill: parent
                gradient: Gradient {
                    GradientStop { position: 0; color: "#c8020a14" }
                    GradientStop { position: 1; color: "#e0000408" }
                }
                MouseArea { anchors.fill: parent; onClicked: root.close() }
            }
            Canvas {
                anchors.fill: parent
                opacity: 0.06
                onPaint: {
                    const ctx = getContext("2d");
                    ctx.fillStyle = root.cyan;
                    for (let y = 0; y < height; y += 4) ctx.fillRect(0, y, width, 1);
                }
            }

            Item {
                id: stage
                anchors.fill: parent
                opacity: root.open ? 1 : 0
                scale: root.open ? 1 : 0.94
                Behavior on opacity { NumberAnimation { duration: 220; easing.type: Easing.OutCubic } }
                Behavior on scale { NumberAnimation { duration: 300; easing.type: Easing.OutBack } }

                // header
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    y: 46 * hud.s
                    spacing: 6 * hud.s
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "NEON//VOID"
                        color: root.cyan
                        font.family: root.mono; font.bold: true
                        font.pixelSize: 26 * hud.s; font.letterSpacing: 5 * hud.s
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: "WORKSPACE MATRIX // " + root.workspaces.length + " SECTORS · " + root.order.length + " PROCESSES"
                        color: Qt.rgba(0, 0.9, 1, 0.55)
                        font.family: root.mono
                        font.pixelSize: 11 * hud.s; font.letterSpacing: 3 * hud.s
                    }
                }

                // ------------------------------------------------ workspace grid
                Flow {
                    id: grid
                    readonly property int n: Math.max(root.workspaces.length, 1)
                    readonly property int cols: n <= 3 ? n : n === 4 ? 2 : Math.min(n, n <= 6 ? 3 : 4)
                    readonly property int rows: Math.ceil(n / cols)
                    readonly property real gap: 34 * hud.s
                    readonly property var mon: root.monitorOf(root.workspaces.length ? root.workspaces[0].monitor : 0)
                    readonly property real aspect: (mon.width / mon.scale) / (mon.height / mon.scale)
                    // largest tile that fits the free area (leaving room for header/footer)
                    readonly property real tileW: Math.min((stage.width * 0.9 - (cols - 1) * gap) / cols,
                                                           ((stage.height - 300 * hud.s - (rows - 1) * (gap + 30 * hud.s)) / rows) * aspect)
                    readonly property real tileH: tileW / aspect

                    anchors.centerIn: parent
                    anchors.verticalCenterOffset: 10 * hud.s
                    width: cols * tileW + (cols - 1) * gap
                    spacing: gap

                    Repeater {
                        model: root.workspaces
                        delegate: Column {
                            id: wsCol
                            required property var modelData
                            readonly property var ws: modelData
                            readonly property bool current: ws.id === root.activeWs
                            readonly property var mon: root.monitorOf(ws.monitor)
                            readonly property real k: grid.tileW / (mon.width / mon.scale)
                            spacing: 8 * hud.s

                            // label row
                            Row {
                                spacing: 10 * hud.s
                                Text {
                                    text: (root.kanji[wsCol.ws.id] || "") + "  " + String(wsCol.ws.id).padStart(2, "0")
                                    color: wsCol.current ? root.cyan : Qt.rgba(0, 0.9, 1, 0.6)
                                    font.family: root.mono; font.bold: wsCol.current
                                    font.pixelSize: 14 * hud.s; font.letterSpacing: 2 * hud.s
                                }
                                Text {
                                    anchors.verticalCenter: parent.verticalCenter
                                    text: wsCol.current ? "● ACTIVE" : wsCol.ws.windows.length ? wsCol.ws.windows.length + " WIN" : "EMPTY"
                                    color: wsCol.current ? root.amber : Qt.rgba(0, 0.9, 1, 0.35)
                                    font.family: root.mono
                                    font.pixelSize: 10 * hud.s; font.letterSpacing: 2 * hud.s
                                }
                            }

                            // the workspace tile
                            Rectangle {
                                id: tile
                                width: grid.tileW; height: grid.tileH
                                color: Qt.rgba(0, 0.9, 1, wsHover.containsMouse ? 0.07 : 0.03)
                                border.color: wsCol.current ? root.cyan : Qt.rgba(0, 0.9, 1, wsHover.containsMouse ? 0.6 : 0.25)
                                border.width: (wsCol.current ? 2 : 1) * hud.s
                                clip: true

                                MouseArea {
                                    id: wsHover
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    onClicked: root.gotoWs(wsCol.ws.id)
                                }

                                // windows, scaled to their real layout positions
                                Repeater {
                                    model: wsCol.ws.windows
                                    delegate: Rectangle {
                                        id: wv
                                        required property var modelData
                                        readonly property var w: modelData
                                        readonly property int idx: root.order.findIndex(o => o.address === w.address)
                                        readonly property bool selected: idx === root.sel
                                        x: (w.at[0] - wsCol.mon.x) * wsCol.k
                                        y: (w.at[1] - wsCol.mon.y) * wsCol.k
                                        width: Math.max(w.size[0] * wsCol.k, 24)
                                        height: Math.max(w.size[1] * wsCol.k, 18)
                                        z: selected ? 10 : (w.floating ? 2 : 1)
                                        color: "#0a1620"
                                        border.color: selected ? root.amber : Qt.rgba(0, 0.9, 1, winHover.containsMouse ? 0.8 : 0.4)
                                        border.width: (selected ? 2.5 : 1) * hud.s
                                        radius: 3 * hud.s
                                        clip: true

                                        // fallback: icon + class while (or if) no live frame
                                        Column {
                                            anchors.centerIn: parent
                                            spacing: 4 * hud.s
                                            visible: !shot.hasContent
                                            Image {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                width: Math.min(wv.width, wv.height) * 0.35; height: width
                                                sourceSize: Qt.size(64, 64)
                                                source: root.iconFor(wv.w.class)
                                                visible: source != ""
                                            }
                                            Text {
                                                anchors.horizontalCenter: parent.horizontalCenter
                                                text: (wv.w.class || "?").toUpperCase()
                                                color: Qt.rgba(0, 0.9, 1, 0.7)
                                                font.family: root.mono
                                                font.pixelSize: Math.max(8, 10 * hud.s)
                                            }
                                        }
                                        // live window preview
                                        ScreencopyView {
                                            id: shot
                                            anchors.fill: parent
                                            anchors.margins: wv.border.width
                                            captureSource: root.open ? root.toplevelFor(wv.w.address) : null
                                            live: root.open
                                        }
                                        // selection tint
                                        Rectangle {
                                            anchors.fill: parent
                                            color: root.amber
                                            opacity: wv.selected ? 0.12 : winHover.containsMouse ? 0.06 : 0
                                        }
                                        MouseArea {
                                            id: winHover
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
                                            onEntered: root.sel = wv.idx
                                            onClicked: mouse => mouse.button === Qt.MiddleButton ? root.closeWindow(wv.w) : root.focusWindow(wv.w)
                                        }
                                    }
                                }

                                // corner ticks on the active tile
                                Repeater {
                                    model: wsCol.current ? 4 : 0
                                    Rectangle {
                                        required property int index
                                        width: 14 * hud.s; height: 14 * hud.s
                                        color: "transparent"
                                        x: index % 2 ? tile.width - width - 4 * hud.s : 4 * hud.s
                                        y: index >= 2 ? tile.height - height - 4 * hud.s : 4 * hud.s
                                        Rectangle { width: parent.width; height: 2 * hud.s; color: root.cyan; y: index >= 2 ? parent.height - height : 0 }
                                        Rectangle { width: 2 * hud.s; height: parent.height; color: root.cyan; x: index % 2 ? parent.width - width : 0 }
                                    }
                                }
                            }
                        }
                    }
                }

                // ------------------------------------------------ footer: selected window + hints
                Column {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.bottom: parent.bottom
                    anchors.bottomMargin: 34 * hud.s
                    spacing: 10 * hud.s
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        readonly property var w: root.sel >= 0 && root.sel < root.order.length ? root.order[root.sel] : null
                        text: w ? "> " + (w.class || "").toUpperCase() + "  //  " + w.title : "> NO TARGET"
                        width: Math.min(implicitWidth, stage.width * 0.8)
                        elide: Text.ElideRight
                        color: root.amber
                        font.family: root.mono
                        font.pixelSize: 15 * hud.s; font.letterSpacing: 1.5 * hud.s
                    }
                    Text {
                        anchors.horizontalCenter: parent.horizontalCenter
                        text: root.holdMode
                            ? "TAB NEXT     SHIFT+TAB PREV     RELEASE SUPER TO FOCUS     ESC ABORT"
                            : "←/→ SELECT     ENTER FOCUS     CLICK SECTOR TO JUMP     MIDDLE-CLICK CLOSE     ESC ABORT"
                        color: Qt.rgba(0, 0.9, 1, 0.5)
                        font.family: root.mono
                        font.pixelSize: 11 * hud.s; font.letterSpacing: 2 * hud.s
                    }
                }

                // HUD corner brackets
                Repeater {
                    model: 4
                    Item {
                        required property int index
                        width: 60 * hud.s; height: width
                        opacity: 0.6
                        x: index % 2 ? stage.width - width - 24 * hud.s : 24 * hud.s
                        y: index >= 2 ? stage.height - height - 24 * hud.s : 24 * hud.s
                        Rectangle { width: parent.width; height: 2; color: root.cyan; y: index >= 2 ? parent.height - 2 : 0 }
                        Rectangle { width: 2; height: parent.height; color: root.cyan; x: index % 2 ? parent.width - 2 : 0 }
                    }
                }
            }
        }
    }
}
