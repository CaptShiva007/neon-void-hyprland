#!/usr/bin/env bash
# Power menu: holographic HUD (quickshell, ~/.config/quickshell/powermenu) — run again to close it.
# Falls back to a rofi list if quickshell isn't installed or the HUD fails to start.
if command -v qs >/dev/null && [[ -f ~/.config/quickshell/powermenu/shell.qml ]]; then
  pkill -f -- 'qs -c powermenu' && exit 0
  qs -c powermenu && exit 0
fi

# Icons are Nerd Font codepoints written as escapes so editors/copy-paste can't strip them.
lock=$'\U000F033E'      # 󰌾 nf-md-lock
logout=$'\U000F0343'    # 󰍃 nf-md-logout
suspend=$'\U000F04B2'   # 󰒲 nf-md-sleep
reboot=$'\U000F0709'    # 󰜉 nf-md-restart
shutdown=$'\U000F0425'  # 󰐥 nf-md-power

opts="$lock  lock\n$logout  logout\n$suspend  suspend\n$reboot  reboot\n$shutdown  shutdown"
choice=$(echo -e "$opts" | rofi -dmenu -i -p "SYS//" -theme-str 'window {width: 280px;} listview {lines: 5;}')
case "$choice" in
  *lock)     loginctl lock-session ;;
  *logout)   hyprctl dispatch 'hl.dsp.exit()' ;;
  *suspend)  systemctl suspend ;;
  *reboot)   systemctl reboot ;;
  *shutdown) systemctl poweroff ;;
esac
