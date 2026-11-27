#!/usr/bin/env bash
# NEON//VOID — system-level theming (needs root). Run:  sudo bash boot/system-theme.sh <step>
#
#   ly              recolor the ly login screen (matrix rain, neon colors, big clock)
#   plymouth        install the neon-void boot splash (themed disk-unlock prompt)
#   plymouth-update re-copy the theme + rebuild the initramfs (after editing boot/plymouth/)
#   plymouth-undo   remove the splash and restore the original boot setup
#   bootmenu        tidy the systemd-boot menu: NEON//VOID entry names, 3 s timeout, no editor
#   gpu-pm          let the RTX 2060 power off when idle (NVIDIA runtime D3 power management)
#
# Every file touched is backed up to /root/neon-void-backup/<timestamp>/ first.
# The plymouth step also keeps your current initramfs and adds a boot entry
# "BlackArch Linux (pre-splash fallback)" that boots exactly the old setup.
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "run with sudo"; exit 1; }
HERE=$(cd "$(dirname "$0")" && pwd)
BK=/root/neon-void-backup/$(date +%Y%m%d-%H%M%S)
backup() { mkdir -p "$BK$(dirname "$1")"; cp -a "$1" "$BK$1"; echo "  backed up $1"; }
say() { printf '\e[1;36m[*]\e[0m %s\n' "$*"; }

need_boot() {   # every step that writes to /boot needs the EFI partition really mounted
  mountpoint -q /boot || { echo "/boot is NOT mounted — run: sudo mount /boot   (then retry)"; exit 1; }
  [[ -d /boot/loader/entries ]] || { echo "/boot/loader/entries missing — is /boot the systemd-boot ESP?"; exit 1; }
}

set_ini() {   # set_ini file key value  — replace an existing "key = ..." line (commented or not)
  local f=$1 k=$2 v=$3
  if grep -qE "^#? ?$k *=" "$f"; then
    sed -i -E "s|^#? ?$k *=.*|$k = $v|" "$f"
  else
    echo "$k = $v" >>"$f"
  fi
}

ly_theme() {
  local f=/etc/ly/config.ini
  [[ -f $f ]] || { echo "ly is not installed"; exit 1; }
  backup "$f"
  # colors are 0xSSRRGGBB (SS = style: 01 bold)
  set_ini "$f" animation matrix
  set_ini "$f" animation_frame_delay 6
  set_ini "$f" cmatrix_fg 0x0000E5FF
  set_ini "$f" cmatrix_head_col 0x01E6FBFF
  set_ini "$f" bg 0x00000000
  set_ini "$f" fg 0x0000E5FF
  set_ini "$f" border_fg 0x00FF2A6D
  set_ini "$f" error_fg 0x01FF003C
  set_ini "$f" bigclock en
  set_ini "$f" clock "%a %d %b %Y"
  set_ini "$f" box_title "NEON//VOID"
  set_ini "$f" initial_info_text "SECURE TERMINAL  //  AUTHENTICATE"
  set_ini "$f" hide_version_string true
  set_ini "$f" blank_box true
  set_ini "$f" text_in_center true
  say "ly themed — you'll see it at the next login (or: sudo systemctl restart ly — ends your session!)"
}

plymouth_install() {
  command -v plymouth-set-default-theme >/dev/null || { echo "install plymouth first: pacman -S plymouth"; exit 1; }
  need_boot
  local entry=/boot/loader/entries/arch.conf
  [[ -f $entry ]] || { echo "boot entry $entry not found — aborting"; exit 1; }
  grep -q 'splash' "$entry" && grep -qw plymouth /etc/mkinitcpio.conf && { say "already installed"; return; }

  backup /etc/mkinitcpio.conf
  backup "$entry"
  [[ -f /etc/plymouth/plymouthd.conf ]] && backup /etc/plymouth/plymouthd.conf

  say "keeping a copy of the current initramfs + a fallback boot entry"
  cp -a /boot/initramfs-linux.img /boot/initramfs-linux-presplash.img
  sed -e 's/^title .*/title   BlackArch Linux (pre-splash fallback)/' \
      -e 's|/initramfs-linux.img|/initramfs-linux-presplash.img|' "$entry" >/boot/loader/entries/arch-presplash.conf

  say "installing theme"
  rm -rf /usr/share/plymouth/themes/neon-void
  cp -r "$HERE/plymouth/neon-void" /usr/share/plymouth/themes/neon-void
  mkdir -p /etc/plymouth
  printf '[Daemon]\nTheme=neon-void\nShowDelay=0\nDeviceTimeout=8\n' >/etc/plymouth/plymouthd.conf
  plymouth-set-default-theme neon-void

  say "adding the plymouth hook before encrypt"
  if ! grep -qE '^HOOKS=.*\bplymouth\b' /etc/mkinitcpio.conf; then
    sed -i -E '/^HOOKS=/ s/\budev\b/udev plymouth/' /etc/mkinitcpio.conf
  fi
  grep -E '^HOOKS=' /etc/mkinitcpio.conf

  say "adding quiet splash to the kernel options"
  sed -i -E '/^options/ { /\bquiet\b/! s/$/ quiet/; /\bsplash\b/! s/$/ splash/ }' "$entry"
  grep -E '^options' "$entry"

  say "rebuilding initramfs"
  mkinitcpio -P
  say "done. Reboot to see it. If anything goes wrong, pick 'pre-splash fallback' in the boot menu"
  say "(hold SPACE while booting if the menu is hidden), then run: sudo bash boot/system-theme.sh plymouth-undo"
}

plymouth_update() {
  need_boot
  say "copying the theme"
  rm -rf /usr/share/plymouth/themes/neon-void
  cp -r "$HERE/plymouth/neon-void" /usr/share/plymouth/themes/neon-void
  say "rebuilding initramfs"
  mkinitcpio -P
  say "done — reboot to see it (preview without rebooting: sudo bash boot/plymouth/preview.sh)"
}

bootmenu() {
  need_boot
  local conf=/boot/loader/loader.conf
  [[ -f $conf ]] && backup "$conf" || touch "$conf"
  for f in /boot/loader/entries/*.conf; do backup "$f"; done
  set_loader() {   # set_loader key value — "key value" lines, no "="
    if grep -qE "^#? *$1( |$)" "$conf"; then sed -i -E "s|^#? *$1( .*)?$|$1 $2|" "$conf"; else echo "$1 $2" >>"$conf"; fi
  }
  set_loader timeout 3
  set_loader editor no
  set_loader console-mode max
  [[ -f /boot/loader/entries/arch.conf ]] && set_loader default arch.conf
  retitle() { [[ -f $1 ]] && sed -i -E "s|^title .*|title   $2|" "$1"; }
  retitle /boot/loader/entries/arch.conf          "NEON//VOID  ::  BlackArch"
  retitle /boot/loader/entries/arch-fallback.conf "NEON//VOID  ::  BlackArch (fallback initramfs)"
  retitle /boot/loader/entries/arch-presplash.conf "NEON//VOID  ::  safe mode (no splash)"
  say "loader.conf:"; cat "$conf"
  say "entries:"; grep -H '^title' /boot/loader/entries/*.conf
  if [[ -d /boot/EFI/Microsoft ]]; then
    say "Windows is on this ESP — systemd-boot lists it automatically as 'Windows Boot Manager'"
  else
    say "Windows lives on its own EFI partition (the NVMe), so systemd-boot can't list it;"
    say "keep using the firmware boot menu (F12 / F9 / Esc at power-on) to start Windows"
  fi
}

plymouth_undo() {
  need_boot
  local entry=/boot/loader/entries/arch.conf
  sed -i -E '/^HOOKS=/ s/ plymouth\b//' /etc/mkinitcpio.conf
  sed -i -E '/^options/ { s/ splash\b//; }' "$entry"
  mkinitcpio -P
  rm -f /boot/loader/entries/arch-presplash.conf /boot/initramfs-linux-presplash.img
  say "splash removed; boot setup restored (backups stay in /root/neon-void-backup)"
}

gpu_pm() {
  need_boot
  # Arch wiki: PRIME → PCI-Express Runtime D3 (RTD3) Power Management (Turing and newer)
  [[ -f /etc/modprobe.d/nvidia-pm.conf ]] && backup /etc/modprobe.d/nvidia-pm.conf
  echo 'options nvidia "NVreg_DynamicPowerManagement=0x02"' >/etc/modprobe.d/nvidia-pm.conf
  cat >/etc/udev/rules.d/80-nvidia-pm.rules <<'EOF'
# let the NVIDIA dGPU runtime-suspend when nothing uses it (NEON//VOID system-theme.sh gpu-pm)
ACTION=="bind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030000", TEST=="power/control", ATTR{power/control}="auto"
ACTION=="bind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030200", TEST=="power/control", ATTR{power/control}="auto"
ACTION=="unbind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030000", TEST=="power/control", ATTR{power/control}="on"
ACTION=="unbind", SUBSYSTEM=="pci", ATTR{vendor}=="0x10de", ATTR{class}=="0x030200", TEST=="power/control", ATTR{power/control}="on"
EOF
  systemctl is-enabled -q nvidia-persistenced 2>/dev/null && { systemctl disable --now nvidia-persistenced; say "disabled nvidia-persistenced (it keeps the GPU awake)"; }
  mkinitcpio -P
  say "done — reboot, then the waybar GPU module should show '󰢮 zz' while the RTX sleeps"
}

case ${1:-} in
  ly)            ly_theme ;;
  plymouth)      plymouth_install ;;
  plymouth-update) plymouth_update ;;
  plymouth-undo) plymouth_undo ;;
  bootmenu)      bootmenu ;;
  gpu-pm)        gpu_pm ;;
  *) sed -n '2,14p' "$0"; exit 1 ;;
esac
