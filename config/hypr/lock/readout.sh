#!/usr/bin/env bash
# Side readouts for hyprlock:  readout.sh left | right
case $1 in
  left)
    printf 'OPERATOR  %s\nHOST      %s\nKERNEL    %s' "${USER^^}" "$(tr a-z A-Z </etc/hostname)" "$(uname -r)" ;;
  right)
    cap=$(cat /sys/class/power_supply/BAT*/capacity 2>/dev/null | head -1)
    if grep -qs 1 /sys/class/power_supply/A*/online; then src=AC; else src=BAT; fi
    ssid=$(nmcli -t -f active,ssid dev wifi 2>/dev/null | sed -n 's/^yes://p' | head -1)
    printf 'POWER   %s%% [%s]\nLINK    %s\nUPTIME  %s' "${cap:-?}" "$src" "${ssid:-OFFLINE}" "$(uptime -p | sed 's/^up //' | tr a-z A-Z)" ;;
esac
