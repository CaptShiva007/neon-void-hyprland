#!/usr/bin/env bash
cliphist list | rofi -dmenu -i -p "CLIP//" | cliphist decode | wl-copy
