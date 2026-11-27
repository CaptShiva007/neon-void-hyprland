#!/usr/bin/env bash
# NEON//VOID — step 2: link configs into ~/.config (no sudo). Existing files are backed up.
# Configs are SYMLINKED, so editing files in this repo changes your live setup.
set -euo pipefail
REPO="$(cd "$(dirname "$0")" && pwd)"
BACKUP="$HOME/.config-backup-$(date +%Y%m%d-%H%M%S)"
G=$'\e[1;32m'; C=$'\e[1;36m'; N=$'\e[0m'

link() {  # link <repo-path> <target>
  local src="$REPO/$1" dst="$2"
  if [[ -L $dst && $(readlink "$dst") == "$src" ]]; then return; fi
  if [[ -e $dst || -L $dst ]]; then
    mkdir -p "$BACKUP"; mv "$dst" "$BACKUP/"; echo "${C}[~]${N} backed up $dst"
  fi
  mkdir -p "$(dirname "$dst")"; ln -s "$src" "$dst"; echo "${G}[+]${N} $dst"
}

for d in hypr waybar rofi kitty mako fastfetch nvim gtk-3.0 gtk-4.0 oh-my-posh fish swayosd quickshell; do
  link "config/$d" "$HOME/.config/$d"
done
link config/starship.toml "$HOME/.config/starship.toml"
link shell/zshrc          "$HOME/.zshrc"

"$REPO/wallpaper.sh"

if command -v gsettings >/dev/null; then
  gsettings set org.gnome.desktop.interface gtk-theme    'adw-gtk3-dark'
  gsettings set org.gnome.desktop.interface icon-theme   'Papirus-Dark'
  gsettings set org.gnome.desktop.interface cursor-theme 'Bibata-Modern-Classic'
  gsettings set org.gnome.desktop.interface font-name    'JetBrainsMono Nerd Font 10'
  gsettings set org.gnome.desktop.interface color-scheme 'prefer-dark'
fi

echo
echo "${G}[✓] Deployed.${N} Log out, choose ${C}Hyprland${N} in LXDM, log in."
[[ -d $BACKUP ]] && echo "    Old configs saved in $BACKUP"
echo "    Inside Hyprland run:  hyprctl configerrors   (should print nothing)"
