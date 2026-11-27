#!/usr/bin/env python3
"""Mic / camera in-use indicator for waybar (custom/privacy). Hidden while neither is in use.

mic    → a live (uncorked) PipeWire/Pulse capture stream from a real input device.
         Ignored: streams that capture a speaker monitor (cava, the bar's audio wave) and
         pavucontrol's level meters.
camera → a process holding /dev/video* open directly, or a PipeWire camera node that is
         running (apps that go through the portal, e.g. browsers / OBS via PipeWire).
Tooltip names the apps. Polls once a second; prints only when something changes.
"""
import glob
import json
import os
import subprocess
import time

MIC = "\U000F036C"   # 󰍬 nf-md-microphone
CAM = "\U000F05A0"   # 󰖠 nf-md-webcam
IGNORE_APPS = {"pavucontrol", "org.PulseAudio.pavucontrol", "cava"}
SELF = {"pipewire", "wireplumber"}


def run_json(*cmd):
    try:
        return json.loads(subprocess.run(cmd, capture_output=True, text=True, timeout=3).stdout or "[]")
    except (subprocess.SubprocessError, json.JSONDecodeError):
        return []


def mic_users():
    monitors = {s["index"] for s in run_json("pactl", "-f", "json", "list", "sources")
                if s["name"].endswith(".monitor")}
    apps = set()
    for o in run_json("pactl", "-f", "json", "list", "source-outputs"):
        p = o.get("properties", {})
        name = p.get("application.name") or p.get("application.process.binary") or p.get("media.name") or "?"
        if (o.get("corked") or o.get("source") in monitors or p.get("stream.capture.sink") == "true"
                or name in IGNORE_APPS or p.get("application.id") in IGNORE_APPS):
            continue
        apps.add(name)
    return apps


def cam_users():
    apps = set()
    # direct v4l2 users: check /proc/*/fd for links to /dev/video*
    devs = set(glob.glob("/dev/video*"))
    if devs:
        for pid in filter(str.isdigit, os.listdir("/proc")):
            try:
                fds = os.listdir(f"/proc/{pid}/fd")
                if any(os.readlink(f"/proc/{pid}/fd/{fd}") in devs for fd in fds):
                    with open(f"/proc/{pid}/comm") as f:
                        comm = f.read().strip()
                    if comm not in SELF:
                        apps.add(comm)
            except OSError:
                continue
    # PipeWire-mediated camera use
    running = False
    for o in run_json("pw-dump"):
        info = o.get("info") or {}
        props = info.get("props") or {}
        cls = props.get("media.class")
        if cls == "Video/Source" and info.get("state") == "running":
            running = True
        elif cls == "Stream/Input/Video" and info.get("state") == "running":
            apps.add(props.get("application.name") or props.get("node.name") or "?")
    if running and not apps:
        apps.add("pipewire client")
    return apps


last = None
while True:
    mic, cam = mic_users(), cam_users()
    icons, tip, cls = [], [], []
    if mic:
        icons.append(MIC); tip.append("MIC LIVE  // " + ", ".join(sorted(mic))); cls.append("mic")
    if cam:
        icons.append(CAM); tip.append("CAM LIVE  // " + ", ".join(sorted(cam))); cls.append("cam")
    out = json.dumps({"text": " ".join(icons), "tooltip": "\n".join(tip), "class": "-".join(cls) or "idle"}, ensure_ascii=False)
    if out != last:
        print(out, flush=True)
        last = out
    time.sleep(1)
