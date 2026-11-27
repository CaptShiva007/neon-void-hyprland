#!/usr/bin/env bash
# OPTIONAL: proprietary-open NVIDIA driver for the RTX 2060 (CUDA for hashcat, PRIME offload for games).
# Hyprland keeps rendering on Intel; run GPU apps with:  prime-run <app>
# Replaces nouveau. Reboot afterwards. Your GRUB/LUKS setup is NOT touched.
set -euo pipefail
sudo pacman -S --needed linux-headers nvidia-open-dkms nvidia-utils nvidia-prime opencl-nvidia cuda
echo "blacklist nouveau" | sudo tee /etc/modprobe.d/blacklist-nouveau.conf >/dev/null
echo "options nvidia_drm modeset=1 fbdev=1" | sudo tee /etc/modprobe.d/nvidia.conf >/dev/null
sudo mkinitcpio -P
echo "[✓] Reboot, then check:  nvidia-smi   and   prime-run hashcat -I"
