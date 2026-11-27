#!/usr/bin/env bash
# Waybar "tunnel" module: VPN interface IP (HTB / THM / WireGuard) and/or the Tor exit IP.
#   vpn.sh          JSON for waybar
#   vpn.sh copy     copy the VPN IP (or the Tor exit IP when no VPN is up)   — left click
#   vpn.sh copytor  copy the Tor exit IP                                     — right click
#   vpn.sh refresh  forget the cached Tor exit IP and look it up again       — middle click
# Tor counts as up when a SOCKS port listens: 9050 (tor.service) or 9150 (Tor Browser).
# The exit IP is asked from check.torproject.org *through Tor itself*, cached for 2 minutes and
# fetched in the background so the bar never waits on the network.
CACHE=${XDG_RUNTIME_DIR:-/tmp}/waybar-tor-exit      # "<port> <epoch> <ip|pending|error>"
TTL=120
VPN_ICON=$'\U000F0582'    # nf-md-vpn
TOR_ICON=$''        # nf-fa-user_secret

vpn_iface="" vpn_ip=""
for iface in tun0 tun1 wg0; do
  ip=$(ip -4 -o addr show "$iface" 2>/dev/null | awk '{print $4}' | cut -d/ -f1)
  [[ -n $ip ]] && { vpn_iface=$iface vpn_ip=$ip; break; }
done

tor_port=""
listening=$(ss -ltnH 2>/dev/null | awk '{print $4}')
for p in 9050 9150; do grep -qE "(127\.0\.0\.1|\[::1\]|\*|0\.0\.0\.0):$p$" <<<"$listening" && { tor_port=$p; break; }; done

fetch_tor() {   # background lookup; writes the cache when done
  printf '%s %s pending\n' "$tor_port" "$(date +%s)" >"$CACHE"
  (
    out=$(curl -s --max-time 25 --socks5-hostname "127.0.0.1:$tor_port" https://check.torproject.org/api/ip)
    ip=$(jq -r 'select(.IsTor == true) | .IP' <<<"$out" 2>/dev/null)
    printf '%s %s %s\n' "$tor_port" "$(date +%s)" "${ip:-error}" >"$CACHE"
    pkill -RTMIN+11 -x waybar
  ) >/dev/null 2>&1 &
}

tor_ip=""
if [[ -n $tor_port ]]; then
  read -r c_port c_time c_ip <"$CACHE" 2>/dev/null
  now=$(date +%s)
  if [[ ${1:-} == refresh ]]; then rm -f "$CACHE"; c_port=""; fi
  if [[ $c_port != "$tor_port" ]] || { [[ $c_ip != pending ]] && (( now - ${c_time:-0} > TTL )); } ||
     { [[ $c_ip == pending ]] && (( now - ${c_time:-0} > 40 )); }; then
    fetch_tor; c_ip=pending
  fi
  tor_ip=$c_ip
else
  rm -f "$CACHE"
fi

copy() { printf %s "$2" | wl-copy; notify-send -u low -a tunnel "$1 IP COPIED" "$2"; exit 0; }
case ${1:-} in
  copy)    [[ -n $vpn_ip ]] && copy VPN "$vpn_ip"
           [[ $tor_ip =~ ^[0-9a-f.:]+$ ]] && copy "TOR EXIT" "$tor_ip"
           notify-send -u low -a tunnel "TUNNEL" "no VPN or Tor connection"; exit 0 ;;
  copytor) [[ $tor_ip =~ ^[0-9a-f.:]+$ ]] && copy "TOR EXIT" "$tor_ip"
           notify-send -u low -a tunnel "TOR" "${tor_port:+exit IP not known yet}${tor_port:-Tor is not running}"; exit 0 ;;
  refresh) exit 0 ;;
esac

case $tor_ip in
  "")      tor_txt="" ;;
  pending) tor_txt="$TOR_ICON circuit…" ;;
  error)   tor_txt="$TOR_ICON no exit" ;;
  *)       tor_txt="$TOR_ICON $tor_ip" ;;
esac
vpn_txt=${vpn_ip:+$VPN_ICON $vpn_ip}

tip=""
[[ -n $vpn_ip ]] && tip+="VPN  $vpn_iface  $vpn_ip"
[[ -n $tor_port ]] && { [[ -n $tip ]] && tip+="\n"; tip+="TOR  socks :$tor_port  exit ${tor_ip}"; }

if [[ -n $vpn_txt && -n $tor_txt ]]; then text="$vpn_txt  $tor_txt" class=both
elif [[ -n $vpn_txt ]]; then text=$vpn_txt class=up
elif [[ -n $tor_txt ]]; then text=$tor_txt class=tor
else text="$VPN_ICON offline" class=down tip="no VPN tunnel, Tor not running"
fi
tip+="\n\nclick: copy IP · right-click: copy Tor exit · middle: new lookup"
printf '{"text":"%s","tooltip":"%s","class":"%s"}\n' "$text" "$tip" "$class"
