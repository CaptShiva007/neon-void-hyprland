#!/usr/bin/env bash
# Replace LXDM (X11-only, can't see Wayland sessions) with ly (TUI, Wayland + X11).
set -euo pipefail

sudo pacman -S --needed --noconfirm ly

sudo systemctl disable lxdm.service 2>/dev/null || true

if [[ -f /usr/lib/systemd/system/ly@.service ]]; then
    # ly >= 1.1 runs as a template unit on a tty, taking it over from getty
    sudo systemctl disable getty@tty2.service 2>/dev/null || true
    sudo systemctl enable ly@tty2.service
else
    sudo systemctl enable ly.service
fi

echo
echo "[+] ly enabled. Reboot, then use F1/F2 (or left/right) on the session line to pick 'Hyprland'."
echo "    Avoid 'Hyprland (uwsm-managed)' — uwsm isn't installed."
