-- ███╗   ██╗███████╗ ██████╗ ███╗   ██╗    ██╗   ██╗ ██████╗ ██╗██████╗
-- ████╗  ██║██╔════╝██╔═══██╗████╗  ██║    ██║   ██║██╔═══██╗██║██╔══██╗
-- ██╔██╗ ██║█████╗  ██║   ██║██╔██╗ ██║    ██║   ██║██║   ██║██║██║  ██║
-- ██║╚██╗██║██╔══╝  ██║   ██║██║╚██╗██║    ╚██╗ ██╔╝██║   ██║██║██║  ██║
-- ██║ ╚████║███████╗╚██████╔╝██║ ╚████║     ╚████╔╝ ╚██████╔╝██║██████╔╝
-- ╚═╝  ╚═══╝╚══════╝ ╚═════╝ ╚═╝  ╚═══╝      ╚═══╝   ╚═════╝ ╚═╝╚═════╝
-- Hyprland 0.57 (Lua config) — BlackArch cyberpunk rice
-- Check for problems with:  hyprctl configerrors

local C = {
    bg      = "05070a",
    surface = "0d1117",
    green   = "00ff9f",
    cyan    = "00e5ff",
    magenta = "ff2a6d",
    red     = "ff003c",
    purple  = "bd00ff",
    dim     = "1f2733",
}
local function rgba(hex, a) return "rgba(" .. hex .. (a or "ff") .. ")" end

local home     = os.getenv("HOME")
local scripts  = home .. "/.config/hypr/scripts"
local terminal = "kitty"
local files    = "thunar"
local menu     = "rofi -show drun"
local browser  = "google-chrome-stable"
local mainMod  = "SUPER"

-- Bind helper: if a dispatcher signature is wrong, skip that bind instead of breaking the config
local function bind(keys, mk, opts)
    local ok, err = pcall(function() hl.bind(keys, mk(), opts) end)
    if not ok then print("[rice] skipped bind " .. keys .. ": " .. tostring(err)) end
end

-- true if a program is installed (lets the config fall back cleanly before packages are installed)
local function has(bin)
    local f = io.open("/usr/bin/" .. bin, "r")
    if f then f:close() return true end
    return false
end
local OSD  = has("swayosd-client")
local AWWW = has("awww")

---------------------------------------------------------------- MONITORS
hl.monitor({ output = "eDP-1", mode = "1920x1080@60", position = "0x0", scale = 1 })
hl.monitor({ output = "",      mode = "preferred",    position = "auto", scale = "auto" })

---------------------------------------------------------------- GPU
-- Hybrid laptop: render on the Intel iGPU (stable), keep the RTX 2060 for offload / hashcat.
-- install.sh creates the /dev/dri/intel-igpu udev symlink (by-path names contain ':' which
-- AQ_DRM_DEVICES uses as a separator). Only set it if the symlink exists.
do
    local ok, f = pcall(io.open, "/dev/dri/intel-igpu", "r")
    if ok and f then f:close(); hl.env("AQ_DRM_DEVICES", "/dev/dri/intel-igpu") end
end

---------------------------------------------------------------- ENV
hl.env("XCURSOR_THEME",    "Bibata-Modern-Classic")
hl.env("XCURSOR_SIZE",     "24")
hl.env("HYPRCURSOR_THEME", "Bibata-Modern-Classic")
hl.env("HYPRCURSOR_SIZE",  "24")
hl.env("QT_QPA_PLATFORM",  "wayland;xcb")
hl.env("QT_QPA_PLATFORMTHEME", "qt6ct")
hl.env("GDK_BACKEND",      "wayland,x11,*")
hl.env("MOZ_ENABLE_WAYLAND", "1")
hl.env("ELECTRON_OZONE_PLATFORM_HINT", "auto")

---------------------------------------------------------------- AUTOSTART
hl.on("hyprland.start", function()
    hl.exec_cmd("dbus-update-activation-environment --systemd --all")
    -- startup sequence (quickshell/intro): plays ~3.5 s, then opens the screen and starts waybar;
    -- the fallback after ";" still starts waybar if the intro fails for any reason
    hl.exec_cmd("qs -c intro; pgrep -x waybar >/dev/null || waybar")
    hl.exec_cmd(AWWW and "awww-daemon" or "hyprpaper")   -- awww restores the last wallpaper itself
    -- force Mesa EGL so the OSD never wakes the RTX just to draw a volume popup
    if OSD then hl.exec_cmd("__EGL_VENDOR_LIBRARY_FILENAMES=/usr/share/glvnd/egl_vendor.d/50_mesa.json swayosd-server") end
    hl.exec_cmd("qs -c deck")                    -- notifications + command deck (replaces mako)
    hl.exec_cmd("hypridle")
    hl.exec_cmd("/usr/lib/polkit-gnome/polkit-gnome-authentication-agent-1")
    hl.exec_cmd("nm-applet --indicator")
    hl.exec_cmd("qs -c overview")                -- workspace overview (quickshell-overview)
    -- live shader wallpaper: restore the last scene if live mode was on
    hl.exec_cmd("test -s ~/.cache/livewall-scene && LIVEWALL_SCENE=$(cat ~/.cache/livewall-scene) qs -c livewall")
    hl.exec_cmd("wl-paste --type text  --watch cliphist store")
    hl.exec_cmd("wl-paste --type image --watch cliphist store")
    -- wait for the deck to own the notification bus, or D-Bus would auto-start mako instead
    hl.exec_cmd("sleep 4.5; notify-send -u low -a 'NEON//VOID' 'SYSTEM ONLINE' 'welcome back, operator'")
end)

---------------------------------------------------------------- LOOK & FEEL
hl.config({
    general = {
        gaps_in     = 4,
        gaps_out    = 10,
        border_size = 2,
        col = {
            active_border   = { colors = { rgba(C.green), rgba(C.cyan), rgba(C.magenta) }, angle = 45 },
            inactive_border = rgba(C.dim, "aa"),
        },
        resize_on_border = true,
        allow_tearing    = false,
        layout           = "dwindle",
    },

    decoration = {
        rounding         = 6,
        rounding_power   = 2,
        active_opacity   = 0.97,
        inactive_opacity = 0.88,
        dim_inactive     = true,
        dim_strength     = 0.08,

        -- neon halo around the focused window
        glow = {
            enabled        = true,
            range          = 12,
            render_power   = 3,
            color          = rgba(C.green, "55"),
            color_inactive = rgba(C.bg, "00"),
        },

        shadow = {
            enabled      = true,
            range        = 18,
            render_power = 3,
            color        = rgba(C.bg, "ee"),
        },

        blur = {
            enabled           = true,
            size              = 6,
            passes            = 3,
            new_optimizations = true,
            xray              = false,
        },
    },

    animations = { enabled = true },
})

-- snappy, slightly overshooting motion
hl.curve("snap",     { type = "bezier", points = { {0.05, 0.9},  {0.1, 1.05} } })
hl.curve("glitch",   { type = "bezier", points = { {0.68, -0.6}, {0.32, 1.6} } })
hl.curve("smoothOut",{ type = "bezier", points = { {0.36, 0},    {0.66, -0.56} } })
hl.curve("linear",   { type = "bezier", points = { {0, 0},       {1, 1} } })
hl.curve("neon",     { type = "spring", mass = 1, stiffness = 260, damping = 22 })

hl.animation({ leaf = "windows",     enabled = true, speed = 4,  spring = "neon" })
hl.animation({ leaf = "windowsIn",   enabled = true, speed = 4,  bezier = "glitch",    style = "popin 80%" })
hl.animation({ leaf = "windowsOut",  enabled = true, speed = 3,  bezier = "smoothOut", style = "popin 80%" })
hl.animation({ leaf = "windowsMove", enabled = true, speed = 4,  spring = "neon" })
hl.animation({ leaf = "border",      enabled = true, speed = 6,  bezier = "snap" })
hl.animation({ leaf = "borderangle", enabled = true, speed = 60, bezier = "linear",    style = "loop" })
hl.animation({ leaf = "fade",        enabled = true, speed = 4,  bezier = "snap" })
hl.animation({ leaf = "layers",      enabled = true, speed = 4,  bezier = "snap",      style = "slide" })
hl.animation({ leaf = "workspaces",  enabled = true, speed = 4,  bezier = "snap",      style = "slidefade 20%" })
hl.animation({ leaf = "specialWorkspace", enabled = true, speed = 4, bezier = "glitch", style = "slidevert" })

hl.config({
    dwindle = { preserve_split = true },
    master  = { new_status = "master" },
    misc = {
        force_default_wallpaper = 0,
        disable_hyprland_logo   = true,
        disable_splash_rendering = true,
    },
    layers = { allow_new_top_layers_over_existing_fullscreen = true },
    cursor = { no_warps = true },   -- keyboard focus changes (ALT+TAB etc.) don't teleport the mouse
    input = {
        kb_layout    = "us",
        follow_mouse = 2,            -- click to focus & raise (Windows-style); hover only scrolls
        sensitivity  = 0,
        touchpad = {
            natural_scroll       = true,
            disable_while_typing = true,
            tap_to_click         = true,
        },
    },
})

hl.gesture({ fingers = 3, direction = "horizontal", action = "workspace" })
-- 4-finger swipe: drag the focused window around (tiled windows swap places, floating ones move freely)
hl.gesture({ fingers = 4, direction = "swipe", action = "move" })
-- 3-finger swipe up/down: toggle the all-workspaces overview
hl.gesture({ fingers = 3, direction = "vertical", action = function()
    hl.dispatch(hl.dsp.exec_cmd("qs ipc -c overview call overview toggle || pkill -x rofi || rofi -show window"))
end })

---------------------------------------------------------------- KEYBINDS
bind(mainMod .. " + RETURN",      function() return hl.dsp.exec_cmd(terminal) end)
bind(mainMod .. " + Q",           function() return hl.dsp.window.close() end)
bind(mainMod .. " + SHIFT + Q",   function() return hl.dsp.window.kill() end)
bind(mainMod .. " + D",           function() return hl.dsp.exec_cmd(menu) end)
bind(mainMod .. " + SPACE",       function() return hl.dsp.exec_cmd("rofi -show run") end)
bind(mainMod .. " + E",           function() return hl.dsp.exec_cmd(files) end)
bind(mainMod .. " + V",           function() return hl.dsp.window.float({ action = "toggle" }) end)
bind(mainMod .. " + F",           function() return hl.dsp.window.fullscreen() end)
bind(mainMod .. " + M",           function() return hl.dsp.window.fullscreen({ mode = "maximized" }) end)

-- generic desktop shortcuts
-- tap SUPER alone → app launcher (release bind: cancelled if another key is pressed while SUPER is held)
bind(mainMod .. " + SUPER_L",     function() return hl.dsp.exec_cmd("pkill -x rofi || " .. menu) end, { release = true })
-- ALT+TAB → cycle windows on this workspace and raise the focused one
bind("ALT + TAB", function() return function()
    hl.dispatch(hl.dsp.window.cycle_next())
    hl.dispatch(hl.dsp.window.bring_to_top())
end end)
-- SUPER+TAB → overview (press again to cycle, SHIFT to go back); SUPER+` → previous workspace
bind(mainMod .. " + TAB",         function() return hl.dsp.exec_cmd("qs ipc -c overview call overview cycle") end)
bind(mainMod .. " + SHIFT + TAB", function() return hl.dsp.exec_cmd("qs ipc -c overview call overview cycleBack") end)
bind(mainMod .. " + GRAVE",       function() return hl.dsp.focus({ workspace = "previous" }) end)
bind(mainMod .. " + B",           function() return hl.dsp.exec_cmd(browser) end)
bind("CTRL + SHIFT + ESCAPE",     function() return hl.dsp.exec_cmd(terminal .. " -e htop") end)
bind(mainMod .. " + P",           function() return hl.dsp.window.pseudo() end)
bind(mainMod .. " + J",           function() return hl.dsp.layout("togglesplit") end)
bind(mainMod .. " + L",           function() return hl.dsp.exec_cmd("loginctl lock-session") end)
bind(mainMod .. " + ESCAPE",      function() return hl.dsp.exec_cmd(scripts .. "/powermenu.sh") end)
bind(mainMod .. " + C",           function() return hl.dsp.exec_cmd(scripts .. "/clipboard.sh") end)
-- command deck: SUPER+N open/close, SUPER+SHIFT+N clear all notifications, SUPER+ALT+N do-not-disturb
bind(mainMod .. " + N",           function() return hl.dsp.exec_cmd("qs ipc -c deck call deck toggle") end)
bind(mainMod .. " + SHIFT + N",   function() return hl.dsp.exec_cmd("qs ipc -c deck call deck clear") end)
bind(mainMod .. " + ALT + N",     function() return hl.dsp.exec_cmd("qs ipc -c deck call deck dnd") end)
-- screen recorder: SUPER+R full screen, SUPER+ALT+R pick a region (press either again to stop)
bind(mainMod .. " + R",           function() return hl.dsp.exec_cmd(scripts .. "/toggles.sh record toggle") end)
bind(mainMod .. " + ALT + R",     function() return hl.dsp.exec_cmd(scripts .. "/toggles.sh record region") end)
-- night light / caffeine
bind(mainMod .. " + ALT + L",     function() return hl.dsp.exec_cmd(scripts .. "/toggles.sh nightlight toggle") end)
bind(mainMod .. " + ALT + C",     function() return hl.dsp.exec_cmd(scripts .. "/toggles.sh caffeine toggle") end)
bind(mainMod .. " + SHIFT + R",   function() return hl.dsp.exec_cmd("pkill waybar; waybar") end)
bind(mainMod .. " + SHIFT + M",   function() return hl.dsp.exit() end)

-- wallpaper picker / random, color picker (hex copied to clipboard)
bind(mainMod .. " + W",           function() return hl.dsp.exec_cmd(scripts .. "/wallpaper.sh") end)
bind(mainMod .. " + SHIFT + W",   function() return hl.dsp.exec_cmd(scripts .. "/wallpaper.sh random") end)
-- live wallpaper: SUPER+ALT+W next scene (starts it if off), SUPER+CTRL+W pause/resume
bind(mainMod .. " + ALT + W",     function() return hl.dsp.exec_cmd(scripts .. "/wallpaper.sh live next") end)
bind(mainMod .. " + CTRL + W",    function() return hl.dsp.exec_cmd("qs ipc -c livewall call wall pause") end)
-- auto colors: recolor waybar / rofi / kitty / deck from the current wallpaper (toggle back to neon)
bind(mainMod .. " + ALT + P",     function() return hl.dsp.exec_cmd(scripts .. "/autocolor.py toggle") end)
bind(mainMod .. " + SHIFT + C",   function() return hl.dsp.exec_cmd("hyprpicker -a -n") end)

-- screenshots
bind("PRINT",                     function() return hl.dsp.exec_cmd(scripts .. "/screenshot.sh area") end)
bind("SHIFT + PRINT",             function() return hl.dsp.exec_cmd(scripts .. "/screenshot.sh full") end)

-- SUPER+arrows: Windows-style snap (left/right half, up = maximize, down = restore / back to tiling)
for _, key in ipairs({ "left", "right", "up", "down" }) do
    bind(mainMod .. " + " .. key, function() return hl.dsp.exec_cmd(scripts .. "/snap.sh " .. key) end)
end
-- focus: SUPER+ALT+arrows (or SUPER+H/K); move/swap tiles: SUPER+SHIFT+arrows
for key, dir in pairs({ left = "left", right = "right", up = "up", down = "down", H = "left", K = "up" }) do
    if #key > 1 then
        bind(mainMod .. " + ALT + " .. key,   function() return hl.dsp.focus({ direction = dir }) end)
    else
        bind(mainMod .. " + " .. key,         function() return hl.dsp.focus({ direction = dir }) end)
    end
    bind(mainMod .. " + SHIFT + " .. key,     function() return hl.dsp.window.move({ direction = dir }) end)
end
-- resize the focused tile with SUPER+CTRL+arrows (hold to keep resizing)
for key, d in pairs({ left = { -40, 0 }, right = { 40, 0 }, up = { 0, -40 }, down = { 0, 40 } }) do
    bind(mainMod .. " + CTRL + " .. key, function() return hl.dsp.window.resize({ x = d[1], y = d[2], relative = true }) end, { repeating = true })
end

-- workspaces
for i = 1, 10 do
    local key = i % 10
    bind(mainMod .. " + " .. key,         function() return hl.dsp.focus({ workspace = i }) end)
    bind(mainMod .. " + SHIFT + " .. key, function() return hl.dsp.window.move({ workspace = i }) end)
end
-- minimize (windows parked on hidden special:minimized): SUPER+Z show desktop toggle,
-- SUPER+X minimize focused window, SUPER+SHIFT+X pick a minimized window to restore
bind(mainMod .. " + Z",         function() return hl.dsp.exec_cmd(scripts .. "/minimize.sh all") end)
bind(mainMod .. " + X",         function() return hl.dsp.exec_cmd(scripts .. "/minimize.sh window") end)
bind(mainMod .. " + SHIFT + X", function() return hl.dsp.exec_cmd(scripts .. "/minimize.sh restore") end)
bind(mainMod .. " + S",         function() return hl.dsp.workspace.toggle_special("scratch") end)
bind(mainMod .. " + SHIFT + S", function() return hl.dsp.window.move({ workspace = "special:scratch" }) end)
bind(mainMod .. " + mouse_down", function() return hl.dsp.focus({ workspace = "e+1" }) end)
bind(mainMod .. " + mouse_up",   function() return hl.dsp.focus({ workspace = "e-1" }) end)
bind(mainMod .. " + mouse:272",  function() return hl.dsp.window.drag() end,   { mouse = true })
bind(mainMod .. " + mouse:273",  function() return hl.dsp.window.resize() end, { mouse = true })

-- media / hardware keys
local hw = { locked = true, repeating = true }
-- with swayosd installed these show a neon popup; otherwise plain wpctl / brightnessctl
local media = OSD and {
    XF86AudioRaiseVolume  = "swayosd-client --output-volume raise --max-volume 100",
    XF86AudioLowerVolume  = "swayosd-client --output-volume lower",
    XF86AudioMute         = "swayosd-client --output-volume mute-toggle",
    XF86AudioMicMute      = "swayosd-client --input-volume mute-toggle",
    XF86MonBrightnessUp   = "swayosd-client --brightness raise",
    XF86MonBrightnessDown = "swayosd-client --brightness lower",
} or {
    XF86AudioRaiseVolume  = "wpctl set-volume -l 1 @DEFAULT_AUDIO_SINK@ 5%+",
    XF86AudioLowerVolume  = "wpctl set-volume @DEFAULT_AUDIO_SINK@ 5%-",
    XF86AudioMute         = "wpctl set-mute @DEFAULT_AUDIO_SINK@ toggle",
    XF86AudioMicMute      = "wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle",
    XF86MonBrightnessUp   = "brightnessctl -e4 -n2 set 5%+",
    XF86MonBrightnessDown = "brightnessctl -e4 -n2 set 5%-",
}
for key, cmd in pairs(media) do
    bind(key, function() return hl.dsp.exec_cmd(cmd) end, hw)
end
bind("XF86AudioNext",  function() return hl.dsp.exec_cmd("playerctl next") end,       { locked = true })
bind("XF86AudioPrev",  function() return hl.dsp.exec_cmd("playerctl previous") end,   { locked = true })
bind("XF86AudioPlay",  function() return hl.dsp.exec_cmd("playerctl play-pause") end, { locked = true })
bind("XF86AudioPause", function() return hl.dsp.exec_cmd("playerctl play-pause") end, { locked = true })

---------------------------------------------------------------- RULES
hl.window_rule({ name = "suppress-maximize", match = { class = ".*" }, suppress_event = "maximize" })
hl.window_rule({
    name  = "fix-xwayland-drags",
    match = { class = "^$", title = "^$", xwayland = true, float = true, fullscreen = false, pin = false },
    no_focus = true,
})
for _, cls in ipairs({ "pavucontrol", "org.pulseaudio.pavucontrol", "nm-connection-editor",
                       "blueman-manager", "nwg-look", "qt6ct", "xdg-desktop-portal-gtk" }) do
    hl.window_rule({ name = "float-" .. cls, match = { class = "^(" .. cls .. ")$" }, float = true })
end

-- file open/save dialogs and other popups: float, centered, sane size
hl.window_rule({
    name   = "float-dialogs",
    match  = { title = "^(Open File|Open Folder|Save As|Save File|Select a File|File Upload|Choose Files|Rename.*|Confirm.*)$" },
    float  = true,
    center = true,
    size   = "900 600",
})

-- picture-in-picture: small, pinned to every workspace, bottom-right corner
hl.window_rule({
    name              = "pip",
    match             = { title = "^(Picture[- ]in[- ][Pp]icture)$" },
    float             = true,
    pin               = true,
    keep_aspect_ratio = true,
    size              = "480 270",
    move              = "monitor_w-500 monitor_h-300",
})

-- keep video / games fully opaque, and don't let the screen sleep while they're fullscreen
hl.window_rule({ name = "opaque-media", match = { class = "^(mpv|vlc|steam_app_.*|gamescope)$" }, opaque = true })
hl.window_rule({ name = "idle-fullscreen", match = { fullscreen = true }, idle_inhibit = "fullscreen" })

-- frosted glass behind bar, launcher, notifications and the volume/brightness popup
for _, ns in ipairs({ "waybar", "rofi", "notifications", "swayosd", "power-hud", "overview-hud", "deck", "deck-popups" }) do
    hl.layer_rule({ name = "blur-" .. ns, match = { namespace = "^" .. ns .. "$" }, blur = true, ignore_alpha = 0.2 })
end
-- the intro / lock glitch animate themselves; don't let Hyprland slide them too
hl.layer_rule({ name = "intro-noanim",  match = { namespace = "^neon-intro$" },  no_anim = true })
hl.layer_rule({ name = "glitch-noanim", match = { namespace = "^neon-glitch$" }, no_anim = true })
-- color picker overlay must not animate in (it would capture the animation frame)
hl.layer_rule({ name = "hyprpicker-noanim", match = { namespace = "^hyprpicker$" }, no_anim = true })
