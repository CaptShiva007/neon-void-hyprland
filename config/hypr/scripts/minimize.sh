#!/usr/bin/env bash
# Minimize for Hyprland (Lua dispatch syntax, 0.57+)
# Hyprland has no real minimize, so windows are parked on a hidden special workspace
# (special:minimized). Each one's original workspace is saved so it can go back there.
#   minimize.sh all      → show desktop: hide every window on this workspace;
#                          run again to bring back everything hidden from this workspace
#   minimize.sh window   → hide only the focused window
#   minimize.sh restore  → rofi list of hidden windows; the one you pick comes back here
set -euo pipefail
MIN=special:minimized
STATE=${XDG_RUNTIME_DIR:-/tmp}/hypr-minimized   # lines: "<address> <origin workspace id>"
touch "$STATE"

d() { hyprctl dispatch "$1" >/dev/null; }
hide() { d "hl.dsp.window.move({ workspace = '$MIN', follow = false, window = 'address:$1' })"; echo "$1 $2" >>"$STATE"; }
show() { d "hl.dsp.window.move({ workspace = $2, follow = false, window = 'address:$1' })"; }

clients=$(hyprctl clients -j)
cur=$(hyprctl activeworkspace -j | jq -r .id)

# forget windows that were closed or moved out of special:minimized some other way
hidden=$(jq -r --arg m "$MIN" '.[] | select(.workspace.name == $m) | .address' <<<"$clients")
grep -Fwf <(printf '%s\n' "$hidden") "$STATE" >"$STATE.tmp" 2>/dev/null || true
mv "$STATE.tmp" "$STATE"

case ${1:-all} in
  all)
    mine=$(awk -v ws="$cur" '$2 == ws { print $1 }' "$STATE")
    if [[ -n $mine ]]; then
      # this workspace has hidden windows → bring them all back
      for a in $mine; do show "$a" "$cur"; done
      awk -v ws="$cur" '$2 != ws' "$STATE" >"$STATE.tmp" && mv "$STATE.tmp" "$STATE"
    else
      jq -r --argjson ws "$cur" '.[] | select(.workspace.id == $ws and (.pinned | not)) | .address' <<<"$clients" |
        while read -r a; do hide "$a" "$cur"; done
    fi
    ;;
  window)
    a=$(hyprctl activewindow -j | jq -r '.address // empty')
    ws=$(hyprctl activewindow -j | jq -r '.workspace.id // empty')
    [[ -n $a && $ws -gt 0 ]] && hide "$a" "$ws"
    ;;
  restore)
    [[ -s $STATE ]] || { notify-send -u low "MINIMIZED" "nothing hidden"; exit 0; }
    pick=$(jq -r --arg m "$MIN" '.[] | select(.workspace.name == $m) | "\(.address)  \(.class) — \(.title)"' <<<"$clients" |
      rofi -dmenu -i -p "restore" | awk '{ print $1 }')
    [[ -n $pick ]] || exit 0
    show "$pick" "$cur"
    d "hl.dsp.focus({ window = 'address:$pick' })"
    grep -vFw "$pick" "$STATE" >"$STATE.tmp" || true
    mv "$STATE.tmp" "$STATE"
    ;;
  *) echo "usage: minimize.sh all|window|restore" >&2; exit 1 ;;
esac

pkill -RTMIN+10 waybar 2>/dev/null || true
