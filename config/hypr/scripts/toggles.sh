#!/usr/bin/env bash
# Shared toggles used by keybinds, waybar and the quickshell command deck.
#   toggles.sh caffeine   on|off|toggle|status   keep the screen awake (logind idle inhibitor; hypridle obeys it)
#   toggles.sh nightlight on|off|toggle|status   warm screen via hyprsunset (NIGHT_TEMP, default 4200 K)
#   toggles.sh record     screen|region|toggle|stop|status
#                                                gpu-screen-recorder → ~/Videos/Recordings (system audio + mic)
#   toggles.sh waybar                            JSON for the waybar custom/toggles module
# `status` prints on/off. Every change pokes waybar (signal 9) so the bar updates at once.
set -uo pipefail
NIGHT_TEMP=${NIGHT_TEMP:-4200}
REC_DIR="$HOME/Videos/Recordings"
STATE="${XDG_RUNTIME_DIR:-/tmp}/neon-toggles"
mkdir -p "$STATE"

poke() { pkill -RTMIN+9 waybar 2>/dev/null || true; }
running() { pgrep -u "$USER" -f "$1" >/dev/null; }

caffeine() {
  local on=0; running 'systemd-inhibit --what=idle --who=neon-caffeine' && on=1
  case ${1:-toggle} in
    status) ((on)) && echo on || echo off; return ;;
    on)     ((on)) && return ;;
    off)    ((on)) || return ;;
  esac
  if ((on)); then
    pkill -u "$USER" -f 'systemd-inhibit --what=idle --who=neon-caffeine'
    notify-send -u low -a caffeine "CAFFEINE // OFFLINE" "screen may sleep again"
  else
    setsid -f systemd-inhibit --what=idle --who=neon-caffeine --why="caffeine toggle" sleep infinity
    notify-send -u low -a caffeine "CAFFEINE // ONLINE" "screen will stay awake"
  fi
  poke
}

nightlight() {
  local on=0; running '^hyprsunset' && on=1
  case ${1:-toggle} in
    status) ((on)) && echo on || echo off; return ;;
    on)     ((on)) && return ;;
    off)    ((on)) || return ;;
  esac
  command -v hyprsunset >/dev/null || { notify-send -a nightlight "NIGHT LIGHT" "hyprsunset is not installed"; return 1; }
  if ((on)); then
    pkill -u "$USER" -x hyprsunset
  else
    setsid -f hyprsunset -t "$NIGHT_TEMP" >/dev/null 2>&1
  fi
  poke
}

record() {
  local on=0; running '^gpu-screen-recorder' && on=1
  case ${1:-toggle} in
    status) ((on)) && echo on || echo off; return ;;
    stop)   ((on)) || return ;;
  esac
  if ((on)); then
    pkill -INT -u "$USER" -f '^gpu-screen-recorder'
    sleep 0.6
    notify-send -a recorder "REC // SAVED" "$(cat "$STATE/rec-file" 2>/dev/null)"
    poke; return
  fi
  command -v gpu-screen-recorder >/dev/null || { notify-send -a recorder "REC" "gpu-screen-recorder is not installed"; return 1; }
  mkdir -p "$REC_DIR"
  local out="$REC_DIR/rec-$(date +%Y%m%d-%H%M%S).mp4" target=(-w screen)
  if [[ ${1:-} == region ]]; then
    local g; g=$(slurp -f '%wx%h+%x+%y') || return 0
    target=(-w region -region "$g")
  fi
  echo "$out" >"$STATE/rec-file"
  # hardware encode (VA-API) when the iGPU driver offers it, otherwise x264 on the CPU at 30 fps
  local enc=(-f 60)
  gpu-screen-recorder --info 2>/dev/null |
    awk '/^section=video_codecs/{f=1;next} /^section=/{f=0} f' | grep -qvE '_software$' ||
    enc=(-encoder cpu -k h264 -f 30)
  echo "$out" >"$STATE/rec-file"
  setsid -f gpu-screen-recorder "${target[@]}" "${enc[@]}" -a "default_output|default_input" -o "$out" \
      >"$STATE/rec.log" 2>&1
  sleep 0.4
  if running '^gpu-screen-recorder'; then
    notify-send -u low -a recorder "REC // LIVE" "recording ${1:-screen} — run again to stop"
  else
    notify-send -u critical -a recorder "REC // FAILED" "$(tail -3 "$STATE/rec.log")"
  fi
  poke
}

waybar_json() {
  local icons=() tip=() cls=()
  if [[ $(record status) == on ]]; then
    icons+=($'\U000F044A REC'); tip+=("Recording → $(basename "$(cat "$STATE/rec-file" 2>/dev/null)")  (click to stop)"); cls+=(rec)
  fi
  [[ $(caffeine status) == on ]]   && { icons+=($'\U000F0176'); tip+=("Caffeine: screen stays awake"); cls+=(caffeine); }
  [[ $(nightlight status) == on ]] && { icons+=($'\U000F0594'); tip+=("Night light: ${NIGHT_TEMP} K"); cls+=(night); }
  local text tooltip class
  text=$(IFS=' '; echo "${icons[*]}")
  tooltip=$(printf '%s\n' "${tip[@]}" | sed '/^$/d')
  class=$(IFS=-; echo "${cls[*]}")
  jq -nc --arg t "$text" --arg tt "$tooltip" --arg c "${class:-idle}" '{text: $t, tooltip: $tt, class: $c}'
}

case ${1:-} in
  caffeine)   caffeine "${2:-toggle}" ;;
  nightlight) nightlight "${2:-toggle}" ;;
  record)     record "${2:-toggle}" ;;
  waybar)     waybar_json ;;
  *) echo "usage: toggles.sh caffeine|nightlight|record|waybar [...]" >&2; exit 1 ;;
esac
