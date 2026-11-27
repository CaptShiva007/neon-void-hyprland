#!/usr/bin/env python3
"""Render the PNG sprites for the neon-void Plymouth theme into ./neon-void/ (run from anywhere)."""
import math
import os

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "neon-void")
FONT = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Bold.ttf"
FONT_R = "/usr/share/fonts/TTF/JetBrainsMonoNerdFont-Regular.ttf"
CYAN, MAG, PURPLE, WHITE, RED = (0, 229, 255), (255, 42, 109), (189, 0, 255), (230, 251, 255), (255, 0, 60)
SS = 3   # supersampling
os.makedirs(OUT, exist_ok=True)


def canvas(size):
    return Image.new("RGBA", (size * SS, size * SS), (0, 0, 0, 0))


def save(img, name, size=None):
    if size:
        img = img.resize((size, size), Image.LANCZOS)
    img.save(os.path.join(OUT, name))


def rgba(c, a):
    return (*c, int(a * 255))


def ring(size, r, n, gap, col, alpha, width, offset=0.0, ticks=0, tick_len=0):
    img = canvas(size)
    d = ImageDraw.Draw(img)
    c = size * SS / 2
    R = r * SS
    if ticks:
        for i in range(ticks):
            a = math.radians(i * 360 / ticks)
            l = tick_len * (2 if i % 10 == 0 else 1) * SS
            d.line([(c + R * math.cos(a), c + R * math.sin(a)), (c + (R + l) * math.cos(a), c + (R + l) * math.sin(a))],
                   fill=rgba(col, alpha if i % 10 else min(1, alpha * 1.8)), width=max(1, int(width * SS)))
        return img
    seg = (360 - gap * n) / n
    for i in range(n):
        a0 = offset + i * (seg + gap)
        d.arc([c - R, c - R, c + R, c + R], a0, a0 + seg, fill=rgba(col, alpha), width=int(width * SS))
    return img


def glow(img, radius, strength=1.0):
    g = img.filter(ImageFilter.GaussianBlur(radius * SS))
    out = Image.new("RGBA", img.size, (0, 0, 0, 0))
    for _ in range(int(strength)):
        out.alpha_composite(g)
    out.alpha_composite(img)
    return out


S = 560   # sprite size (px) — rings are centred in it
# three independently spinning layers
outer = ring(S, 250, 0, 0, CYAN, 0.45, 1.2, ticks=120, tick_len=6)
outer.alpha_composite(ring(S, 234, 3, 26, CYAN, 0.9, 4.5, offset=-80))
save(glow(outer, 4), "ring_outer.png", S)

mid = ring(S, 214, 48, 3.5, PURPLE, 0.6, 1.6)
mid.alpha_composite(ring(S, 194, 14, 5, CYAN, 0.18, 15, offset=4))
save(mid, "ring_mid.png", S)

inner = ring(S, 168, 2, 80, MAG, 0.9, 3)
save(glow(inner, 5, 2), "ring_inner.png", S)

# static core: glow disc + fine circle
core = canvas(S)
d = ImageDraw.Draw(core)
c = S * SS / 2
d.ellipse([c - 150 * SS, c - 150 * SS, c + 150 * SS, c + 150 * SS], fill=rgba(CYAN, 0.10))
core = core.filter(ImageFilter.GaussianBlur(28 * SS))
d = ImageDraw.Draw(core)
d.ellipse([c - 152 * SS, c - 152 * SS, c + 152 * SS, c + 152 * SS], outline=rgba(CYAN, 0.45), width=int(1.2 * SS))
save(core, "core.png", S)


def text(name, s, size, col, font=FONT, spacing=0, alpha=1.0, glow_r=0):
    f = ImageFont.truetype(font, size * SS)
    # manual letter spacing
    widths = [f.getlength(ch) for ch in s]
    w = int(sum(widths) + spacing * SS * (len(s) - 1)) + 20 * SS
    h = int(size * SS * 1.5) + 20 * SS
    img = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    x = 10 * SS
    for ch, cw in zip(s, widths):
        d.text((x, 10 * SS), ch, font=f, fill=rgba(col, alpha))
        x += cw + spacing * SS
    if glow_r:
        img = glow(img, glow_r)
    img = img.resize((w // SS, h // SS), Image.LANCZOS)
    img.save(os.path.join(OUT, name))


text("title.png", "NEON//VOID", 40, CYAN, spacing=8, glow_r=6)
text("subtitle.png", "BOOT SEQUENCE  //  INITIALIZING", 12, CYAN, font=FONT_R, spacing=4, alpha=0.6)
text("prompt.png", "ENCRYPTED VOLUME  //  ENTER PASSPHRASE", 13, MAG, spacing=3)
text("shutdown.png", "POWERING DOWN  //  GOODBYE, OPERATOR", 13, CYAN, font=FONT_R, spacing=3, alpha=0.7)
text("reboot.png", "REBOOT SEQUENCE  //  STAND BY", 13, CYAN, font=FONT_R, spacing=3, alpha=0.7)
text("denied.png", "ACCESS DENIED  //  RETRY", 15, RED, spacing=4, glow_r=4)
text("log_head.png", "SYS//LOG", 11, MAG, spacing=3, alpha=0.8)


def glitch_title(name, seed):
    """NEON//VOID with chromatic split + horizontal slice tears."""
    import random
    rnd = random.Random(seed)
    f = ImageFont.truetype(FONT, 40 * SS)
    s = "NEON//VOID"
    widths = [f.getlength(ch) for ch in s]
    w = int(sum(widths) + 8 * SS * (len(s) - 1)) + 20 * SS
    h = int(40 * SS * 1.5) + 20 * SS

    def layer(col, a):
        im = Image.new("RGBA", (w, h), (0, 0, 0, 0))
        dd = ImageDraw.Draw(im)
        x = 10 * SS
        for ch, cw in zip(s, widths):
            dd.text((x, 10 * SS), ch, font=f, fill=rgba(col, a))
            x += cw + 8 * SS
        return im
    split = rnd.choice((3, 5, 7)) * SS
    out = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    out.alpha_composite(layer(MAG, 0.85), (-split, 0))
    out.alpha_composite(layer((0, 120, 255), 0.7), (split, 0))
    out.alpha_composite(layer(CYAN, 1.0))
    # tear a few horizontal slices sideways
    for _ in range(rnd.randint(2, 4)):
        y0 = rnd.randint(0, h - 8 * SS)
        hh = rnd.randint(3, 9) * SS
        sl = out.crop((0, y0, w, y0 + hh))
        out.paste((0, 0, 0, 0), (0, y0, w, y0 + hh))
        out.alpha_composite(sl, (rnd.randint(-18, 18) * SS, y0))
    # scanlines
    dd = ImageDraw.Draw(out)
    for y in range(0, h, 4 * SS):
        dd.line([(0, y), (w, y)], fill=(0, 0, 0, 90), width=SS)
    out = glow(out, 4)
    out.resize((w // SS, h // SS), Image.LANCZOS).save(os.path.join(OUT, name))


for i in range(3):
    glitch_title(f"title_g{i}.png", 7 + i * 13)

# orbiting hex data fragments
import random as _r
_rr = _r.Random(42)
for i in range(10):
    word = "0x" + "".join(_rr.choice("0123456789ABCDEF") for _ in range(4))
    text(f"hex{i}.png", word, 10, CYAN if i % 3 else MAG, font=FONT_R, spacing=1, alpha=0.55)

# password box, bullet, progress bar
W, H = 360, 46
box = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
d = ImageDraw.Draw(box)
d.rectangle([0, 0, W * SS - 1, H * SS - 1], fill=(2, 16, 26, 220), outline=rgba(CYAN, 0.9), width=2 * SS)
for (x, y, dx, dy) in ((0, 0, 1, 1), (W * SS - 1, 0, -1, 1), (0, H * SS - 1, 1, -1), (W * SS - 1, H * SS - 1, -1, -1)):
    d.line([(x, y), (x + dx * 14 * SS, y)], fill=rgba(MAG, 1), width=3 * SS)
    d.line([(x, y), (x, y + dy * 14 * SS)], fill=rgba(MAG, 1), width=3 * SS)
box.resize((W, H), Image.LANCZOS).save(os.path.join(OUT, "box.png"))

b = Image.new("RGBA", (12 * SS, 12 * SS), (0, 0, 0, 0))
ImageDraw.Draw(b).rectangle([2 * SS, 2 * SS, 10 * SS, 10 * SS], fill=rgba(CYAN, 1))
glow(b, 1).resize((12, 12), Image.LANCZOS).save(os.path.join(OUT, "bullet.png"))

# red "denied" box for a wrong passphrase
box = Image.new("RGBA", (W * SS, H * SS), (0, 0, 0, 0))
d = ImageDraw.Draw(box)
d.rectangle([0, 0, W * SS - 1, H * SS - 1], fill=(40, 0, 8, 230), outline=rgba(RED, 1), width=3 * SS)
glow(box, 3).resize((W, H), Image.LANCZOS).save(os.path.join(OUT, "box_err.png"))

Image.new("RGBA", (1, 2), rgba(CYAN, 0.18)).save(os.path.join(OUT, "bar_bg.png"))
Image.new("RGBA", (1, 2), rgba(CYAN, 1.0)).save(os.path.join(OUT, "bar_fg.png"))
print("rendered into", OUT)
