#!/usr/bin/env bash
# Count of windows hidden by SUPER+X / SUPER+Z (special:minimized) for waybar (custom/minimized).
list=$(hyprctl clients -j | jq -r '.[] | select(.workspace.name == "special:minimized") | "\(.class) — \(.title)"')
n=$(grep -c . <<<"$list")
if ((n == 0)); then echo '{"text":"","class":"none"}'; exit 0; fi
jq -nc --arg t "󰘸 $n" --arg tt "$n minimized  ·  click: restore one  ·  right-click: restore all here
$list" '{text:$t, tooltip:$tt, class:"some"}'
