# NEON//VOID — BlackArch Hyprland rice

A cyberpunk / holographic rice for BlackArch on Hyprland 0.57 (Lua config): shader live wallpapers,
a Quickshell command deck, HUD lock screen, glitch transitions, a login startup sequence and a
matching Plymouth boot splash — all in one neon palette.

![desktop](docs/media/desktop.png)

<p align="center">
  <img src="docs/media/livewall-horizon.gif"  width="32%" alt="live wallpaper: horizon">
  <img src="docs/media/livewall-datarain.gif" width="32%" alt="live wallpaper: data rain">
  <img src="docs/media/livewall-hud.gif"      width="32%" alt="live wallpaper: telemetry HUD">
</p>
<p align="center"><sub>live shader wallpapers — <code>horizon</code> · <code>datarain</code> · <code>hud</code> (SUPER+Alt+W cycles, pauses on battery)</sub></p>

Palette: void `#05070a` · neon green `#00ff9f` · cyan `#00e5ff` · magenta `#ff2a6d` · red `#ff003c` · yellow `#fcee0c` · purple `#bd00ff`
(or derive it from the wallpaper with **SUPER+Alt+P**)

## Tour

### Boot → login → desktop
![intro](docs/media/intro.gif)

**Startup sequence** right after login: the reactor rings assemble, a SUBSYSTEMS readout runs real
checks (kernel, LUKS, display, GPU, network, audio, battery, Bluetooth, boot time), then the screen
splits open and waybar slides in. Any key skips it; `qs -c intro` replays it.

**Boot splash** (Plymouth `neon-void`): spinning reactor rings, a glitching title, orbiting hex data,
a live SYS//LOG of real systemd units, a `LOADING nnn%` readout and a themed LUKS prompt — a wrong
passphrase shakes the box red with ACCESS DENIED. On shutdown / reboot the rings spin down into a
standby state. Preview it in a window: `sudo bash boot/plymouth/preview.sh [boot|password|shutdown|reboot]`.

### Command deck, notifications, power menu
| command deck (SUPER+N) | power menu (SUPER+Esc) |
|---|---|
| ![deck](docs/media/deck.png) | ![power menu](docs/media/powermenu.png) |
| toggles, volume / brightness faders, media card, notification history | holographic ring menu, two-press confirm for logout / reboot / shutdown |

| notifications | launcher (SUPER+D) |
|---|---|
| ![notifications](docs/media/notifications.png) | ![launcher](docs/media/launcher.png) |

### Lock / unlock
![lock glitch](docs/media/lock-glitch.gif)

SUPER+L: the screen tears into RGB-split slices, the HUD lock screen (hyprlock) fades in, and after
unlocking a scan beam sweeps the desktop back in.

### Terminal
![terminal](docs/media/terminal.png)

## Install
    ./install.sh     # packages, Bibata cursor (AUR), Intel-iGPU udev link, fish as login shell  (sudo)
    ./deploy.sh      # symlinks configs into ~/.config, backs up old ones, makes wallpaper
    ./nvidia.sh      # OPTIONAL: NVIDIA driver for CUDA/hashcat + prime-run
    ./dm.sh          # swap LXDM (X11-only) for ly so Wayland sessions show up  (sudo)
Then reboot → pick **Hyprland** in ly → `hyprctl configerrors`.

System theming (root): `sudo bash boot/system-theme.sh <step>`

| step | does |
|---|---|
| `ly` | login screen: matrix rain, neon colours, big clock |
| `plymouth` | boot splash, first install (keeps a "safe mode (no splash)" boot entry) |
| `plymouth-update` | re-copy the theme + rebuild the initramfs after editing `boot/plymouth/` |
| `bootmenu` | systemd-boot entry titles, 3 s timeout, editor off |
| `gpu-pm` | let the RTX power off when idle |
| `plymouth-undo` | remove the splash |

Preview the splash in a window without rebooting: `sudo bash boot/plymouth/preview.sh [boot|password|shutdown|reboot]`.

## Keys (SUPER = mod)
| key | action | key | action |
|---|---|---|---|
| Enter | kitty | D / Space | rofi apps / run |
| Q / Shift+Q | close / kill | F | fullscreen |
| V | float | J | toggle split |
| arrows, H, K | focus | Shift + same | move window |
| 1-0 / Shift+1-0 | workspace / send | S / Shift+S | scratchpad |
| L | lock (glitch → HUD lock → unlock sweep) | Esc | power menu |
| Tab | workspace overview | C | clipboard history |
| N / Shift+N / Alt+N | command deck / clear notifs / do-not-disturb | Z / X / Shift+X | minimize all / one / restore |
| R / Alt+R | record screen / region | Alt+L | night light |
| Alt+C | caffeine | Alt+P | auto colors from wallpaper |
| Alt+W / Ctrl+W | next live wallpaper / pause it | Print / Shift+Print | screenshot area / full |
| Shift+R | restart waybar | Shift+M | exit Hyprland |

## Waybar
Audio-synced wave (cava), mic/camera-in-use indicator, minimized-window counter, recording /
caffeine / night-light badges, RTX load + temperature (shows `zz` while the dGPU sleeps),
notification bell. The **tunnel** module shows your VPN IP (`tun0`/`tun1`/`wg0`, HTB/THM) and the
**Tor exit IP** when tor (9050) or Tor Browser (9150) is running — click copies the VPN IP,
right-click the Tor exit, middle-click re-checks.

## Layout
| path | what |
|---|---|
| `config/hypr/` | `hyprland.lua`, hyprlock HUD (`lock/`), hypridle, `scripts/` (minimize, wallpaper, toggles, autocolor, lock) |
| `config/quickshell/` | `deck` · `overview` · `powermenu` · `livewall` · `intro` · `glitch` — run any with `qs -c <name>` |
| `config/waybar/` | bar config, style, module scripts |
| `boot/` | Plymouth theme (`plymouth/render-assets.py` regenerates the sprites), `system-theme.sh` |
| `docs/` | README media; `docs/capture.sh` re-shoots it, `REC=1 sudo -E bash boot/plymouth/preview.sh <mode>` records the splash |
