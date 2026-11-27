#!/usr/bin/env python3
"""Live audio wave for waybar (custom/wave).

cava reads the real output of the default sink through PipeWire and reports the loudness of
each frequency band 30x a second. That spectrum becomes the envelope of a travelling wave:
bass swells the middle, treble the ends, and the wave scrolls faster the louder it gets.
Drawn with braille dots (2x4 per character) on two text lines = 8 levels of height.
After ~1.5 s of silence the module hides itself.
"""
import json
import math
import os
import shutil
import subprocess
import sys
import time

COLS = int(sys.argv[1]) if len(sys.argv) > 1 else 22    # characters wide
ROWS = 8                                                  # dot rows (2 text lines x 4)
W = COLS * 2                                              # dot columns
HALF = W // 2
MAX = 1000
# colour along the wave: cyan at the tips, purple, magenta at the centre
GRAD = ["#00e5ff", "#2fc8ff", "#6a9dff", "#9b5cff", "#bd00ff", "#e0148f", "#ff2a6d"]
BIT = [[0x01, 0x08], [0x02, 0x10], [0x04, 0x20], [0x40, 0x80]]   # braille dot bits [row][col]


def emit(text, cls):
    sys.stdout.write(json.dumps({"text": text, "class": cls}) + "\n")
    sys.stdout.flush()


if not shutil.which("cava"):
    emit("", "off")
    while True:
        time.sleep(3600)

conf = os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"), "waybar-wave.conf")
with open(conf, "w") as f:
    f.write(f"""[general]
framerate = 30
bars = {HALF}
autosens = 1
sleep_timer = 2
[input]
method = pipewire
source = auto
[output]
method = raw
channels = mono
raw_target = /dev/stdout
data_format = ascii
ascii_max_range = {MAX}
bar_delimiter = 59
frame_delimiter = 10
[smoothing]
noise_reduction = 0.7
monstercat = 1
""")

proc = subprocess.Popen(["cava", "-p", conf], stdout=subprocess.PIPE, text=True, bufsize=1)

# taper the ends so the wave closes like a pulse instead of ending in a cliff
taper = [min(1.0, (min(x, W - 1 - x) + 1) / 5) for x in range(W)]
colour = [GRAD[min(len(GRAD) - 1, int((HALF - abs(x - HALF + 0.5)) / HALF * len(GRAD)))] for x in range(W)]
centre = (ROWS - 1) / 2                                   # 3.5 → between the two text lines

quiet, hidden, phase = 999, False, 0.0
for line in proc.stdout:
    vals = [int(v) for v in line.strip().rstrip(";").split(";") if v.isdigit()]
    if len(vals) < HALF:
        continue
    if max(vals) < 15:
        quiet += 1
        if quiet > 45:
            if not hidden:
                emit("", "silent")
                hidden = True
            continue
    else:
        quiet = 0
    hidden = False

    # envelope from the spectrum, mirrored: treble … bass | bass … treble.
    # sqrt lifts quiet passages so the wave is visible at normal listening volume.
    env = [min(1.0, (v / MAX) ** 0.5 * 1.15) for v in vals[::-1] + vals]
    energy = sum(env) / W
    phase += 0.18 + 0.9 * energy          # louder → the wave travels faster

    grid = [[False] * W for _ in range(ROWS)]
    # main wave + a thinner counter-wave, both shaped by the live envelope
    for k, speed, scale in ((2 * math.pi / 14, 1.0, 1.0), (2 * math.pi / 9, -0.7, 0.55)):
        prev = None
        for x in range(W):
            a = env[x] * taper[x] * centre * scale
            y = int(round(centre + a * math.sin(k * x + phase * speed)))
            y = max(0, min(ROWS - 1, y))
            # join to the previous column so the curve is one continuous line
            y0 = y if prev is None else prev
            for yy in range(min(y, y0), max(y, y0) + 1):
                grid[yy][x] = True
            prev = y

    lines = []
    for band in range(ROWS // 4):
        out = []
        for c in range(COLS):
            code = 0x2800
            for r in range(4):
                for dx in range(2):
                    if grid[band * 4 + r][c * 2 + dx]:
                        code |= BIT[r][dx]
            out.append(f'<span color="{colour[c * 2]}">{chr(code)}</span>')
        lines.append("".join(out))
    emit("\n".join(lines), "playing")
