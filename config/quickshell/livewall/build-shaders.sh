#!/usr/bin/env bash
# Compile the wallpaper shaders (GLSL 440) to Qt's .qsb format. Re-run after editing a .frag.
set -euo pipefail
cd "$(dirname "$0")/shaders"
QSB=$(command -v qsb || echo /usr/lib/qt6/bin/qsb)
for f in *.frag; do "$QSB" --glsl "100 es,120,150" --hlsl 50 --msl 12 -o "$f.qsb" "$f"; echo "built $f.qsb"; done
