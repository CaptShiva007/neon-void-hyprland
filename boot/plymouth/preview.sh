#!/usr/bin/env bash
# Preview the neon-void splash in a window on your desktop, no reboot needed.
#   sudo bash boot/plymouth/preview.sh [boot|password|shutdown|reboot]
#     boot      boot animation + a simulated SYS//LOG of systemd units      (default)
#     password  disk-unlock prompt: type something wrong first to see ACCESS DENIED,
#               then type  neon  to "unlock"
#     shutdown / reboot   spin-down + collapse animation
# REC=1 sudo -E bash boot/plymouth/preview.sh <what>   also records the window into
#     docs/media/plymouth-<what>.gif (for the README)
# It copies the theme into /usr/share/plymouth/themes (that's all; the initramfs is NOT
# rebuilt; for the real boot screen run:  sudo bash boot/system-theme.sh plymouth-update).
set -uo pipefail      # no -e: a failing client call must not skip cleanup / diagnostics
[[ $EUID -eq 0 ]] || { echo "run with sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
what=${1:-boot}
mode=boot
[[ $what == shutdown || $what == reboot ]] && mode=$what

rm -rf /usr/share/plymouth/themes/neon-void
cp -r "$HERE/neon-void" /usr/share/plymouth/themes/neon-void

plymouth --ping 2>/dev/null && { echo "a plymouth daemon is already running — not touching it"; exit 1; }
log=$(mktemp /tmp/neon-plymouth.XXXX.log)
U=${SUDO_USER:-root}; RT=/run/user/$(id -u "$U")
asuser() { sudo -u "$U" env XDG_RUNTIME_DIR="$RT" WAYLAND_DISPLAY="${WAYLAND_DISPLAY:-wayland-1}" \
             HYPRLAND_INSTANCE_SIGNATURE="$(ls -t "$RT/hypr" 2>/dev/null | head -1)" "$@"; }
P() { timeout 5 plymouth "$@"; }      # client calls must never hang the preview

# DISPLAY + plymouth.ignore-udev make plymouthd skip the real GPUs (Hyprland owns them) and draw
# into an X11 window on Xwayland instead of trying to take over the screen
export DISPLAY=${DISPLAY:-:0}
before=$(asuser hyprctl clients -j 2>/dev/null | jq -c '[.[].address]')
plymouthd --no-daemon --debug --debug-file="$log" --mode="$mode" --tty=/dev/null --no-boot-log \
          --kernel-command-line="splash quiet plymouth.ignore-udev" &
pid=$!
cleanup() {
  P quit 2>/dev/null; sleep 0.5; kill "$pid" 2>/dev/null
  chown "$U" "$log" 2>/dev/null; chmod 644 "$log"
}
trap cleanup EXIT
for _ in {1..30}; do P --ping 2>/dev/null && break; sleep 0.1; done
P show-splash

# wait for the window; if it never shows up, say why instead of sitting there
geo=""
for _ in {1..40}; do
  # plymouthd's own window, or else any window that appeared after it started
  geo=$(asuser hyprctl clients -j 2>/dev/null | jq -r --argjson p "$pid" --argjson b "${before:-[]}" \
        '(map(select(.pid == $p)) + map(select(.address as $a | $b | index($a) | not)))[0]
         | select(. != null) | "\(.size[0])x\(.size[1])+\(.at[0])+\(.at[1])"')
  [[ -n $geo ]] && break; sleep 0.1
done
if [[ -z $geo ]]; then
  echo "!! the splash window did not appear. plymouthd said:"
  grep -iE 'renderer|x11|display|could not|fail|error|theme|splash' "$log" | tail -15
  echo "(full log: $log)"
  exit 1
fi
echo "splash window up ($geo)"

RP=""
if [[ -n ${REC:-} && $U != root ]]; then
  vid=$(asuser mktemp /tmp/neon-plymouth-XXXX.mp4)
  asuser gpu-screen-recorder -w region -region "$geo" -f 30 -o "$vid" >/dev/null 2>&1 & RP=$!
  echo "recording"
fi
sleep 1.5

case $what in
  boot)
    for u in systemd-journald.service systemd-udevd.service systemd-tmpfiles-setup.service \
             systemd-fsck-root.service boot.mount swap.target local-fs.target \
             systemd-timesyncd.service NetworkManager.service bluetooth.service \
             polkit.service upower.service systemd-logind.service ly.service; do
      P update --status="$u"; sleep 0.45
    done
    sleep 3 ;;
  password)
    echo ">>> type a WRONG passphrase first (Enter), then type: neon"
    timeout 120 plymouth ask-for-password --prompt="A password is required to access the r00t volume" \
      --number-of-tries=3 --command="sh -c 'read -r p; [ \"\$p\" = neon ]'" || true
    sleep 3 ;;
  shutdown|reboot)
    for u in ly.service NetworkManager.service systemd-journald.service; do
      P update --status="$u"; sleep 0.4
    done
    sleep 8 ;;
  *) echo "usage: preview.sh [boot|password|shutdown|reboot]"; exit 1 ;;
esac
if [[ -n $RP ]]; then
  kill -INT "$RP" 2>/dev/null || true; wait "$RP" 2>/dev/null || true
  out="$HERE/../../docs/media/plymouth-$what.gif"
  asuser ffmpeg -v error -y -i "$vid" -vf "fps=15,scale=720:-1:flags=lanczos,split[a][b];[a]palettegen=max_colors=128:stats_mode=diff[p];[b][p]paletteuse=dither=bayer:bayer_scale=4:diff_mode=rectangle" "$out" &&
    echo "saved $out"
  rm -f "$vid"
fi
echo "debug log: $log"
