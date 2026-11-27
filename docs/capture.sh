#!/usr/bin/env bash
# Re-shoot the README media into docs/media/ (~45 s, run from a Hyprland session).
# Uses an empty workspace so none of your windows end up in the pictures, then returns you
# to the workspace you were on. Needs: grim, gpu-screen-recorder, ffmpeg, fastfetch.
#   docs/capture.sh           everything
#   docs/capture.sh stills    screenshots only
set -uo pipefail
M=$(cd "$(dirname "$0")" && pwd)/media
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
mkdir -p "$M"
WS=9
back=$(hyprctl activeworkspace -j | jq -r .id)
[[ $(hyprctl workspaces -j | jq --argjson w $WS '[.[] | select(.id == $w) | .windows] | add // 0') == 0 ]] ||
  { echo "workspace $WS has windows — empty it first"; exit 1; }

d()    { hyprctl dispatch "$1" >/dev/null; }
shot() { sleep "${2:-0.6}"; grim "$M/$1"; echo "  $1"; }
rec()  { gpu-screen-recorder -w screen -f "${3:-30}" -o "$T/$1.mp4" >/dev/null 2>&1 & RP=$!; sleep 0.8; }
stop() { sleep "${1:-0.3}"; kill -INT $RP; wait $RP 2>/dev/null; }
gif()  {  # gif <name> <start> <length> [fps]
  ffmpeg -v error -y -ss "$2" -t "$3" -i "$T/$1.mp4" -vf \
    "fps=${4:-15},scale=800:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" \
    "$M/$1.gif"; echo "  $1.gif"
}
qspid() { ps -C qs -o pid=,args= | awk -v c="-c $1" 'index($0, c) { print $1 }'; }

d "hl.dsp.focus({ workspace = $WS })"
hyprctl keyword cursor:invisible true >/dev/null 2>&1 || true
live=$(qspid livewall)
scene=$(cat ~/.cache/livewall-scene 2>/dev/null)
[[ -z $live ]] && { LIVEWALL_SCENE=horizon setsid -f qs -c livewall >/dev/null 2>&1; sleep 1.5; }
qs ipc -c livewall call wall scene horizon >/dev/null

echo "stills"
shot desktop.png 1
qs ipc -c deck call deck open >/dev/null;  shot deck.png 0.9
qs ipc -c deck call deck close >/dev/null; sleep 0.5
setsid -f qs -c powermenu >/dev/null 2>&1; shot powermenu.png 1.2; kill $(qspid powermenu) 2>/dev/null; sleep 0.4
rofi -show drun >/dev/null 2>&1 & shot launcher.png 0.8; pkill -x rofi; sleep 0.4
kitty --class neon-demo sh -c 'clear; fastfetch; sleep 8' >/dev/null 2>&1 & shot terminal.png 4; sleep 4.5
notify-send -t 4000 -a "NEON//VOID" "SYSTEM ONLINE" "welcome back, operator"
notify-send -t 4000 -a "recorder" "REC // SAVED" "~/Videos/Recordings/rec-demo.mp4"
shot notifications.png 0.9

if [[ ${1:-} != stills ]]; then
  echo "gifs"
  for sc in horizon datarain hud; do
    qs ipc -c livewall call wall scene "$sc" >/dev/null; sleep 1.2
    rec "livewall-$sc"; stop 3.8; gif "livewall-$sc" 0.3 3.5
  done
  qs ipc -c livewall call wall scene horizon >/dev/null; sleep 1
  rec intro; qs -c intro >/dev/null 2>&1; stop 0.6; gif intro 0.6 5 15
  rec lock-glitch 60; GLITCH=lock qs -c glitch >/dev/null 2>&1; sleep 0.7
  GLITCH=unlock qs -c glitch >/dev/null 2>&1; stop 0.4; gif lock-glitch 0.7 3 25
fi

# put things back
if [[ -n $live ]]; then [[ -n $scene ]] && qs ipc -c livewall call wall scene "$scene" >/dev/null
else kill $(qspid livewall) 2>/dev/null; fi
hyprctl keyword cursor:invisible false >/dev/null 2>&1 || true
d "hl.dsp.focus({ workspace = $back })"
echo "done → $M"
