#!/usr/bin/env bash
# screenshot.sh [area|full] — saves to ~/Pictures/Screenshots and copies to clipboard
dir="$HOME/Pictures/Screenshots"; mkdir -p "$dir"
file="$dir/$(date +%Y%m%d-%H%M%S).png"
case "$1" in
  full) grim "$file" ;;
  *)    geo=$(slurp -b 05070a99 -c 00ff9fff -w 2) || exit 1; grim -g "$geo" "$file" ;;
esac
wl-copy < "$file"
notify-send -i "$file" "CAPTURED" "$(basename "$file") → clipboard"
