#!/usr/bin/env bash
# RTX status for waybar (custom/gpu). Reads the PCI power state first and only calls nvidia-smi when
# the dGPU is already awake — querying a sleeping card would wake it up and drain the battery.
dev=$(grep -l 0x10de /sys/bus/pci/devices/*/vendor 2>/dev/null | head -1 | xargs -r dirname)
[[ -n $dev ]] || { echo '{"text":"","class":"none"}'; exit 0; }
state=$(cat "$dev/power/runtime_status" 2>/dev/null || echo active)
if [[ $state == suspended ]]; then
  jq -nc '{text:"󰢮 zz", tooltip:"RTX 2060 asleep (runtime-suspended) — running on Intel iGPU", class:"asleep"}'
  exit 0
fi
IFS=', ' read -r util temp power mem < <(nvidia-smi --query-gpu=utilization.gpu,temperature.gpu,power.draw,memory.used \
    --format=csv,noheader,nounits 2>/dev/null) || true
procs=$(nvidia-smi --query-compute-apps=process_name --format=csv,noheader 2>/dev/null | xargs -r -n1 basename | sort -u | paste -sd, -)
gprocs=$(nvidia-smi | awk '/ G /{print $NF}' | xargs -r -n1 basename 2>/dev/null | sort -u | paste -sd, -)
temp=${temp%.*}; util=${util%.*}
class=awake; ((${util:-0} > 50)) && class=busy; ((${temp:-0} > 80)) && class=hot
jq -nc --arg t "󰢮 ${util:-?}% ${temp:-?}°" \
  --arg tt "RTX 2060 awake  ·  load ${util}%  ·  ${temp}°C  ·  ${power} W  ·  VRAM ${mem} MiB
apps: ${gprocs:-${procs:-none}}" --arg c "$class" '{text:$t, tooltip:$tt, class:$c}'
