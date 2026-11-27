#!/usr/bin/env bash
# NEON//VOID wallpaper switcher.
#   wallpaper.sh            → rofi picker over ~/Pictures/wallpapers
#   wallpaper.sh random     → random wallpaper from that folder
#   wallpaper.sh <file>     → set that file
#   wallpaper.sh live [scene|next|off]  → live shader wallpaper (horizon, datarain, hud)
# The picker lists the live scenes first. Choosing a still image turns live mode off.
# Uses awww (animated transitions) when available, otherwise hyprpaper.
set -euo pipefail
DIR="$HOME/Pictures/wallpapers"
LIVE_STATE="$HOME/.cache/livewall-scene"
LIVE_SCENES=(horizon datarain hud)
live_running() { ps -C qs -o args= | grep -q -- '-c livewall'; }
live() {   # live <scene|next|off>
  local want=$1
  if [[ $want == off ]]; then
    qs kill -c livewall >/dev/null 2>&1 || true; rm -f "$LIVE_STATE"; return
  fi
  if [[ $want == next ]]; then
    local cur; cur=$(cat "$LIVE_STATE" 2>/dev/null || echo "")
    if live_running && [[ -n $cur ]]; then
      for i in "${!LIVE_SCENES[@]}"; do [[ ${LIVE_SCENES[i]} == "$cur" ]] && want=${LIVE_SCENES[(i + 1) % ${#LIVE_SCENES[@]}]}; done
    fi
    [[ $want == next ]] && want=${LIVE_SCENES[0]}
  fi
  mkdir -p "$(dirname "$LIVE_STATE")"; echo "$want" >"$LIVE_STATE"
  if live_running; then qs ipc -c livewall call wall scene "$want" >/dev/null
  else LIVEWALL_SCENE=$want setsid -f qs -c livewall >/dev/null 2>&1; fi
  notify-send -u low "LIVE WALLPAPER" "${want^^} // online"
}
if [[ ${1:-} == live ]]; then live "${2:-next}"; exit 0; fi
mkdir -p "$DIR"
# seed the folder with the generated wallpaper so it's never empty
[[ -f $DIR/neon-void.png ]] || cp "$HOME/.config/hypr/wallpaper.png" "$DIR/neon-void.png" 2>/dev/null || true

mapfile -t walls < <(find "$DIR" -maxdepth 1 -type f \
    \( -iname '*.png' -o -iname '*.jpg' -o -iname '*.jpeg' -o -iname '*.webp' -o -iname '*.gif' \) | sort)
(( ${#walls[@]} )) || { notify-send 'wallpaper' "no images in $DIR"; exit 1; }

case "${1:-pick}" in
  pick)
    choice=$( { for sc in "${LIVE_SCENES[@]}"; do printf '⟡ live: %s\0icon\x1fvideo-display\n' "$sc"; done
                live_running && printf '⟡ live: off\0icon\x1fprocess-stop\n'
                for w in "${walls[@]}"; do printf '%s\0icon\x1f%s\n' "$(basename "$w")" "$w"; done; } \
             | rofi -dmenu -i -p '󰸉 wallpaper' -show-icons) || exit 0
    if [[ $choice == "⟡ live: "* ]]; then live "${choice#⟡ live: }"; exit 0; fi
    img="$DIR/$choice" ;;
  random) img="${walls[RANDOM % ${#walls[@]}]}" ;;
  *)      img="$1" ;;
esac
[[ -f $img ]] || { notify-send 'wallpaper' "not found: $img"; exit 1; }
live off   # a still image was chosen → stop the live wallpaper

if command -v awww >/dev/null; then
  pgrep -x awww-daemon >/dev/null || { awww-daemon & sleep 0.5; }
  types=(grow outer wipe wave center)
  awww img "$img" \
      --transition-type "${types[RANDOM % ${#types[@]}]}" \
      --transition-angle 30 --transition-pos center \
      --transition-fps 60 --transition-duration 1.2
else
  hyprctl hyprpaper wallpaper ",$img,cover" >/dev/null
fi

# keep hyprlock / hyprpaper pointing at the current wallpaper
ln -sf "$img" "$HOME/.cache/current-wallpaper"

# auto colors (SUPER+ALT+P): recolor the rice from the new wallpaper when that mode is on
if [[ $("$HOME/.config/hypr/scripts/autocolor.py" status) == on ]]; then
  "$HOME/.config/hypr/scripts/autocolor.py" on "$img" || notify-send -a autocolor "AUTO COLORS" "failed for $(basename "$img")"
fi
