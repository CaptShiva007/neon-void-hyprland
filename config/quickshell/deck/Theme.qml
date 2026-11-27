pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Palette for the deck. Neon by default; when auto colors are on (matugen), colors.json overrides it.
Singleton {
    id: t
    property color cyan: "#00e5ff"
    property color magenta: "#ff2a6d"
    property color purple: "#bd00ff"
    property color yellow: "#fcee0c"
    property color green: "#00ff9f"
    property color bg: "#e6040a12"
    property color card: "#cc06121c"
    property color text: "#e6fbff"
    readonly property string mono: "JetBrainsMono Nerd Font"

    function a(c, alpha) { return Qt.rgba(c.r, c.g, c.b, alpha); }
    function g(cp) { return String.fromCodePoint(cp); }   // nerd-font glyph from code point

    FileView {
        path: Quickshell.env("HOME") + "/.cache/neon-colors/colors.json"
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            try {
                const c = JSON.parse(text());
                for (const k of ["cyan", "magenta", "purple", "yellow", "green", "text"]) if (c[k]) t[k] = c[k];
                if (c.bg) t.bg = c.bg;
                if (c.card) t.card = c.card;
            } catch (e) {}
        }
        onLoadFailed: {
            t.cyan = "#00e5ff"; t.magenta = "#ff2a6d"; t.purple = "#bd00ff"; t.yellow = "#fcee0c";
            t.green = "#00ff9f"; t.text = "#e6fbff"; t.bg = "#e6040a12"; t.card = "#cc06121c";
        }
    }
}
