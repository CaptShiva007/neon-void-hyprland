#!/usr/bin/env python3
"""Render the NEON//VOID lock-screen HUD overlay (transparent PNG) for hyprlock.

  render-hud.py [WIDTH HEIGHT]     default: size of the focused monitor (logical px)

Draws reactor rings, tick marks, hex grid, corner brackets and divider lines. Text and the password
field are live hyprlock widgets placed on top (see hyprlock.conf). Re-run after a resolution change.
"""
import json
import math
import os
import subprocess
import sys

from PIL import Image, ImageDraw, ImageFilter

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "hud.png")
CYAN, MAG, PURPLE = (0, 229, 255), (255, 42, 109), (189, 0, 255)

if len(sys.argv) == 3:
    W, H = int(sys.argv[1]), int(sys.argv[2])
else:
    try:
        mons = json.loads(subprocess.run(["hyprctl", "-j", "monitors"], capture_output=True, text=True).stdout)
        m = next((m for m in mons if m.get("focused")), mons[0])
        W, H = int(m["width"] / m["scale"]), int(m["height"] / m["scale"])
    except Exception:
        W, H = 1920, 1080

SS = 2                                    # supersample for smooth lines
w, h = W * SS, H * SS
s = min(W, H) / 1080 * SS                 # layout scale
cx, cy = w / 2, h / 2

img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
d = ImageDraw.Draw(img)


def rgba(c, a):
    return (c[0], c[1], c[2], int(a * 255))


def arc(r, a0, a1, col, alpha, width):
    d.arc([cx - r, cy - r, cx + r, cy + r], a0, a1, fill=rgba(col, alpha), width=max(1, int(width)))


def segments(r, n, gap, col, alpha, width, offset=0.0):
    seg = (360 - gap * n) / n
    for i in range(n):
        a0 = offset + i * (seg + gap)
        arc(r, a0, a0 + seg, col, alpha, width)


# faint hex grid in a soft circle around the reactor
grid = Image.new("RGBA", (w, h), (0, 0, 0, 0))
g = ImageDraw.Draw(grid)
R = 30 * s
hw = math.sqrt(3) * R
row = 0
y = 0.0
while y < h + R:
    x = (hw / 2 if row % 2 else 0.0)
    while x < w + hw:
        dist = math.hypot(x - cx, y - cy) / (520 * s)
        a = max(0.0, 0.07 * (1 - dist))
        if a > 0.004:
            pts = [(x + R * math.cos(math.radians(60 * k - 30)), y + R * math.sin(math.radians(60 * k - 30))) for k in range(6)]
            g.polygon(pts, outline=rgba(CYAN, a))
        x += hw
    y += R * 1.5
    row += 1
img.alpha_composite(grid)

# soft glow disc behind the core
glow = Image.new("RGBA", (w, h), (0, 0, 0, 0))
ImageDraw.Draw(glow).ellipse([cx - 250 * s, cy - 250 * s, cx + 250 * s, cy + 250 * s], fill=rgba(CYAN, 0.07))
img.alpha_composite(glow.filter(ImageFilter.GaussianBlur(60 * s)))

# reactor rings
for i in range(180):                                    # outer tick ring
    a = math.radians(i * 2)
    r0, r1 = 342 * s, (358 if i % 10 == 0 else 349) * s
    d.line([(cx + r0 * math.cos(a), cy + r0 * math.sin(a)), (cx + r1 * math.cos(a), cy + r1 * math.sin(a))],
           fill=rgba(CYAN, 0.45 if i % 10 else 0.8), width=max(1, int(1.2 * s)))
segments(325 * s, 3, 26, CYAN, 0.85, 5 * s, offset=-80)
segments(306 * s, 60, 3, PURPLE, 0.5, 1.6 * s)
segments(282 * s, 14, 5, CYAN, 0.16, 18 * s, offset=4)
segments(254 * s, 2, 70, MAG, 0.8, 3 * s, offset=20)
arc(240 * s, 0, 360, CYAN, 0.35, 1.2 * s)

# divider lines inside the core (between clock block and the password field)
for yy, a in ((cy + 4 * s, 0.35), (cy + 112 * s, 0.25)):
    d.line([(cx - 170 * s, yy), (cx + 170 * s, yy)], fill=rgba(CYAN, a), width=max(1, int(s)))

# connector stubs to the side readouts
for side in (-1, 1):
    x0 = cx + side * 360 * s
    x1 = cx + side * 520 * s
    d.line([(x0, cy), (x1, cy)], fill=rgba(CYAN, 0.35), width=max(1, int(1.2 * s)))
    d.ellipse([x1 - 4 * s, cy - 4 * s, x1 + 4 * s, cy + 4 * s], outline=rgba(CYAN, 0.8), width=max(1, int(1.5 * s)))

# corner brackets
L, M = 70 * s, 28 * s
for (x, y, dx, dy) in ((M, M, 1, 1), (w - M, M, -1, 1), (M, h - M, 1, -1), (w - M, h - M, -1, -1)):
    d.line([(x, y), (x + dx * L, y)], fill=rgba(CYAN, 0.7), width=int(2 * s))
    d.line([(x, y), (x, y + dy * L)], fill=rgba(CYAN, 0.7), width=int(2 * s))

# scanlines over the whole overlay area
scan = Image.new("RGBA", (w, h), (0, 0, 0, 0))
sd = ImageDraw.Draw(scan)
for yy in range(0, h, int(4 * SS)):
    sd.line([(0, yy), (w, yy)], fill=(0, 229, 255, 6))
img.alpha_composite(scan)

img.resize((W, H), Image.LANCZOS).save(OUT)
print(f"wrote {OUT} ({W}x{H})")
