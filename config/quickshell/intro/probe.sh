#!/usr/bin/env bash
# Subsystem readout for the NEON//VOID startup sequence. One line per subsystem:
#   LABEL|detail|state      state: 1 online, 2 standby, 0 offline
# Every probe is wrapped in a timeout so a stuck service can't stall the intro.
t() { timeout 1.5 "$@" 2>/dev/null; }

echo "CORE|linux $(uname -r)|1"

if lsblk -rno TYPE 2>/dev/null | grep -qx crypt; then echo "CRYPTO|LUKS volume unsealed|1"; else echo "CRYPTO|no encrypted volume|2"; fi

mon=$(t hyprctl monitors -j | jq -r '.[0] | "\(.name)  \(.width)x\(.height)@\(.refreshRate | floor)Hz"')
[[ -n $mon ]] && echo "DISPLAY|$mon|1" || echo "DISPLAY|no output|0"

rtx=$(cat /sys/bus/pci/devices/0000:01:00.0/power/runtime_status 2>/dev/null)
case $rtx in
  suspended) echo "GPU|intel uhd  //  rtx 2060 asleep|1" ;;
  active)    echo "GPU|intel uhd  //  rtx 2060 awake|1" ;;
  *)         echo "GPU|intel uhd|1" ;;
esac

net=$(t nmcli -t -f NAME,TYPE connection show --active | grep -v ':loopback$' | head -1 | cut -d: -f1)
[[ -n $net ]] && echo "NETWORK|link up  //  $net|1" || echo "NETWORK|negotiating link|2"

snk=$(t wpctl inspect @DEFAULT_AUDIO_SINK@ | sed -n 's/.*node.description = "\(.*\)"/\1/p' | head -1)
[[ -n $snk ]] && echo "AUDIO|${snk:0:34}|1" || echo "AUDIO|pipewire starting|2"

if [[ -r /sys/class/power_supply/BAT1/capacity ]]; then
  cap=$(cat /sys/class/power_supply/BAT1/capacity); st=$(tr '[:upper:]' '[:lower:]' </sys/class/power_supply/BAT1/status)
  state=1; (( cap < 15 )) && state=0
  echo "POWER|battery ${cap}%  //  ${st}|$state"
fi

if [[ $(systemctl is-active bluetooth 2>/dev/null) == active ]]; then echo "BLUETOOTH|radio ready|1"; else echo "BLUETOOTH|service offline|0"; fi

boot=$(t systemd-analyze time | head -1 | sed -n 's/.*= *//p' | sed 's/ *$//')
if [[ -n $boot ]]; then echo "BOOT|sequence complete in $boot|1"; else echo "BOOT|sequence complete|1"; fi

echo "OPERATOR|$USER@$(cat /proc/sys/kernel/hostname)|1"
