#!/usr/bin/env bash
# NEON//VOID — step 1: install packages (needs sudo). Safe to re-run.
set -euo pipefail
G=$'\e[1;32m'; M=$'\e[1;35m'; N=$'\e[0m'
say() { echo "${G}[+]${N} $*"; }

PKGS=(
  # compositor + ecosystem
  hyprland hyprlock hypridle hyprpaper xdg-desktop-portal-hyprland xdg-desktop-portal-gtk
  qt5-wayland qt6-wayland qt6ct polkit-gnome
  # bar / launcher / notifications
  waybar rofi mako libnotify quickshell cava qt6-shadertools hyprsunset matugen gpu-screen-recorder
  # wayland utils
  grim slurp wl-clipboard cliphist brightnessctl playerctl swayosd hyprpicker awww
  # audio / network / bluetooth
  pipewire pipewire-pulse wireplumber pavucontrol network-manager-applet blueman
  # terminal + shell
  kitty fish zsh zsh-autosuggestions zsh-syntax-highlighting starship fzf zoxide eza bat fastfetch neovim
  # look
  ttf-jetbrains-mono-nerd noto-fonts noto-fonts-emoji noto-fonts-cjk
  papirus-icon-theme adw-gtk-theme nwg-look
  # misc
  thunar imagemagick git
)

say "Installing ${#PKGS[@]} packages from the repos"
sudo pacman -S --needed --noconfirm "${PKGS[@]}"

say "Installing Bibata cursor + oh-my-posh from the AUR"
yay -S --needed --noconfirm bibata-cursor-theme-bin oh-my-posh-bin

say "Creating /dev/dri/intel-igpu symlink (Hyprland renders on Intel, RTX stays free)"
sudo tee /etc/udev/rules.d/99-intel-igpu.rules >/dev/null <<'EOF'
KERNEL=="card*", KERNELS=="0000:00:02.0", SUBSYSTEM=="drm", SUBSYSTEMS=="pci", SYMLINK+="dri/intel-igpu"
EOF
sudo udevadm control --reload && sudo udevadm trigger --subsystem-match=drm

if [[ $SHELL != */fish ]]; then
  say "Switching your login shell to fish (asks for your password)"
  chsh -s /usr/bin/fish
fi

echo "${M}[✓] Packages done. Next: ./deploy.sh${N}"
