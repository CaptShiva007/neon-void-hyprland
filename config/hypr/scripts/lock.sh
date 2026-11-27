#!/usr/bin/env bash
# NEON//VOID lock: glitch transition → hyprlock → "access granted" scan beam after unlocking.
#   lock.sh        normal lock (SUPER+L, idle timeout; hypridle's lock_cmd)
#   lock.sh now    lock instantly with no lead-in (before suspend, so the screen is locked
#                  before the machine sleeps); the unlock effect still plays after resume
# The effects are cosmetic: if quickshell fails or hangs, hyprlock still starts (timeout 2).
pidof hyprlock >/dev/null && exit 0
exec 9>"${XDG_RUNTIME_DIR:-/tmp}/neon-lock.lock"
flock -n 9 || exit 0          # a second lock request during the lead-in is ignored

if [[ ${1:-} != now ]]; then
  GLITCH=lock timeout 2 qs -c glitch >/dev/null 2>&1
fi
hyprlock
GLITCH=unlock timeout 2 qs -c glitch >/dev/null 2>&1 &
