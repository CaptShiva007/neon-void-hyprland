#!/usr/bin/env bash
# Windows-style snapping for Hyprland (Lua dispatch syntax, 0.57+)
#   snap.sh left|right  → snap focused window to that half of the screen (floats it)
#   snap.sh up          → fill the screen as a normal floating window (click-to-raise still works)
#   snap.sh down        → un-maximize; if not maximized, put a floating window back into the tiling
set -euo pipefail
dir=${1:?usage: snap.sh left|right|up|down}

read -r addr floating fs < <(hyprctl activewindow -j | python3 -c '
import json,sys; w=json.load(sys.stdin) or {}
print(w.get("address",""), int(w.get("floating",False)), w.get("fullscreen",0))')
[[ -n $addr ]] || exit 0
W="window = 'address:$addr'"
d() { hyprctl dispatch "$1" >/dev/null; }

case $dir in
  down)
    if [[ $fs != 0 ]]; then
      d "hl.dsp.window.fullscreen({ mode = 'maximized' })"     # toggles back off
    elif [[ $floating == 1 ]]; then
      d "hl.dsp.window.float({ action = 'disable', $W })"
    fi
    ;;
  left|right|up)
    gap=$(hyprctl getoption general:gaps_out -j 2>/dev/null | python3 -c '
import json,sys,re
d=json.load(sys.stdin); v=d.get("int", d.get("custom", d.get("str","10")))
print(int(re.findall(r"\d+", str(v))[0]) if re.findall(r"\d+", str(v)) else 10)' 2>/dev/null || echo 10)
    read -r x y w h < <(hyprctl monitors -j | python3 -c '
import json,sys
m=next(m for m in json.load(sys.stdin) if m["focused"]); g='"$gap"'
l,t,r,b=m["reserved"]; s=m["scale"]
W=int(m["width"]/s); H=int(m["height"]/s)
uw=W-l-r-2*g; uh=H-t-b-2*g; half=(uw-g)//2; side="'"$dir"'"
if side=="up": print(m["x"]+l+g, m["y"]+t+g, uw, uh)
else: print(m["x"]+l+g + (0 if side=="left" else half+g), m["y"]+t+g, half, uh)')
    [[ $fs != 0 ]] && d "hl.dsp.window.fullscreen({ mode = 'maximized' })"
    [[ $floating == 0 ]] && d "hl.dsp.window.float({ action = 'enable', $W })"
    d "hl.dsp.window.resize({ x = $w, y = $h, $W })"
    d "hl.dsp.window.move({ x = $x, y = $y, $W })"
    ;;
esac
