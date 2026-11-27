#!/usr/bin/env bash
# Generates the NEON//VOID wallpaper (grid + glitch title + scanlines) with ImageMagick.
set -euo pipefail
OUT="${1:-$HOME/.config/hypr/wallpaper.png}"
W=1920 H=1080
FONT=$(fc-match -f '%{file}' 'JetBrainsMono Nerd Font:style=ExtraBold' 2>/dev/null || true)
[[ -f $FONT ]] || FONT=DejaVu-Sans-Mono-Bold
TMP=$(mktemp -d); trap 'rm -rf "$TMP"' EXIT

# 1) background: radial void + perspective-ish grid
magick -size ${W}x${H} radial-gradient:'#0d1a1a'-'#030405' "$TMP/bg.png"
draw=()
for x in $(seq 0 60 $W); do draw+=(-draw "line $x,0 $x,$H"); done
for y in $(seq 0 60 $H); do draw+=(-draw "line 0,$y $W,$y"); done
magick -size ${W}x${H} xc:none -stroke '#00ff9f1a' -strokewidth 1 "${draw[@]}" "$TMP/grid.png"

# 2) scanlines
magick -size 1x4 xc:none -fill '#00000055' -draw 'point 0,0' -write mpr:s +delete \
  -size ${W}x${H} tile:mpr:s "$TMP/scan.png"

# 3) glitch title: magenta + cyan offset ghosts under green text
title() { magick -size ${W}x${H} xc:none -font "$FONT" -pointsize 150 -gravity center \
           -fill "$1" -annotate +"$2"+"$3" 'BLACKARCH' "$TMP/$4.png"; }
title '#ff2a6dcc' -6 -84 mag
title '#00e5ffcc'  6 -76 cyn
title '#00ff9f'    0 -80 main
magick "$TMP/main.png" \( +clone -blur 0x18 \) -compose screen -composite "$TMP/main_glow.png"

magick -size ${W}x${H} xc:none -font "$FONT" -gravity center -pointsize 26 -fill '#4d5566' \
  -annotate +0+40 '// root access granted :: hack the planet //' \
  -pointsize 18 -fill '#ff2a6d99' -annotate +0+90 "$(whoami)@$(cat /etc/hostname 2>/dev/null || echo blackarch)" \
  "$TMP/sub.png"

# 4) random glitch bars
bars=()
for _ in $(seq 1 14); do
  y=$((RANDOM % H)); h=$((2 + RANDOM % 6)); x=$((RANDOM % W)); w=$((80 + RANDOM % 500))
  c=$([[ $((RANDOM % 2)) -eq 0 ]] && echo '#00e5ff40' || echo '#ff2a6d40')
  bars+=(-fill "$c" -draw "rectangle $x,$y $((x+w)),$((y+h))")
done
magick -size ${W}x${H} xc:none "${bars[@]}" "$TMP/bars.png"

magick "$TMP/bg.png" "$TMP/grid.png" -composite "$TMP/bars.png" -composite \
  "$TMP/mag.png" -composite "$TMP/cyn.png" -composite "$TMP/main_glow.png" -composite \
  "$TMP/sub.png" -composite "$TMP/scan.png" -composite \
  -background '#030405' -vignette 0x220 "$OUT"
echo "[+] wallpaper → $OUT"
