import QtQuick

// One spinning HUD ring: `segments` arcs of equal length separated by `gap` degrees.
// ticks > 0 draws radial tick marks instead of arcs (every 10th one longer).
Item {
    id: ring
    property real radius: 100
    property real thickness: 2
    property int segments: 1
    property real gap: 0          // degrees between segments
    property int ticks: 0
    property real tickLen: 6
    property color color: "#00e5ff"
    property int period: 20000    // ms per full turn, 0 = static
    property bool reverse: false

    width: radius * 2 + thickness * 2 + tickLen * 2
    height: width

    Canvas {
        anchors.fill: parent
        antialiasing: true
        onPaint: {
            const ctx = getContext("2d");
            ctx.reset();
            const c = width / 2;
            ctx.strokeStyle = ring.color;
            ctx.lineWidth = ring.thickness;
            if (ring.ticks > 0) {
                for (let i = 0; i < ring.ticks; i++) {
                    const a = i / ring.ticks * Math.PI * 2;
                    const len = i % 10 === 0 ? ring.tickLen * 2 : ring.tickLen;
                    ctx.beginPath();
                    ctx.moveTo(c + Math.cos(a) * ring.radius, c + Math.sin(a) * ring.radius);
                    ctx.lineTo(c + Math.cos(a) * (ring.radius + len), c + Math.sin(a) * (ring.radius + len));
                    ctx.stroke();
                }
                return;
            }
            const seg = (360 - ring.gap * ring.segments) / ring.segments;
            for (let i = 0; i < ring.segments; i++) {
                const a0 = (i * (seg + ring.gap)) * Math.PI / 180;
                ctx.beginPath();
                ctx.arc(c, c, ring.radius, a0, a0 + seg * Math.PI / 180);
                ctx.stroke();
            }
        }
    }

    RotationAnimation on rotation {
        running: ring.period > 0
        loops: Animation.Infinite
        from: ring.reverse ? 360 : 0
        to: ring.reverse ? 0 : 360
        duration: Math.max(ring.period, 1)
    }
}
