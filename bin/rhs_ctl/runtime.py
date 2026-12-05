"""Runtime bootstrap for HRIR assets, spatial filter-chain config, systemd units, and CLI links."""

import math
import os
import re
import shutil
import struct
import subprocess
import wave

from .constants import (
    CONFIG_DIR,
    CTL_BIN,
    HRIR_DIR,
    PLUGIN_ASSETS_DIR,
)
from .easyeffects import has_user_systemd
from .storage import atomic_write_text, read_text_safe


def _write_if_changed(path, content):
    """Write text atomically only when destination is missing or differs."""
    existing = read_text_safe(path, None)
    if existing == content:
        return False
    atomic_write_text(path, content)
    return True


def ensure_cli_symlink():
    """Ensure ~/.local/bin/rhs-ctl and blackshark-ctl point to CTL_BIN when writable."""
    if not os.path.exists(CTL_BIN):
        return
    local_bin = os.path.expanduser("~/.local/bin")
    try:
        os.makedirs(local_bin, exist_ok=True)
        for name in ("rhs-ctl", "blackshark-ctl"):
            link_path = os.path.join(local_bin, name)
            if os.path.islink(link_path):
                cur_target = os.readlink(link_path)
                if cur_target == CTL_BIN:
                    continue
                if os.path.exists(cur_target) and "blackshark-ctl" not in cur_target:
                    continue
                os.unlink(link_path)
                os.symlink(CTL_BIN, link_path)
            elif not os.path.exists(link_path):
                os.symlink(CTL_BIN, link_path)
    except OSError:
        pass


def ensure_runtime_environment():
    """Bootstrap user config, HRIR assets, spatial-7.1.conf, udev rules, and systemd user units."""
    os.makedirs(CONFIG_DIR, exist_ok=True)
    os.makedirs(HRIR_DIR, exist_ok=True)
    home_dir = os.path.expanduser("~")

    src_hrir = os.path.join(PLUGIN_ASSETS_DIR, "hrir")
    if os.path.isdir(src_hrir):
        for fname in os.listdir(src_hrir):
            if fname.endswith(".wav"):
                dst = os.path.join(HRIR_DIR, fname)
                if not os.path.exists(dst):
                    try:
                        shutil.copy2(os.path.join(src_hrir, fname), dst)
                    except Exception:
                        pass

    sp_dst = os.path.join(CONFIG_DIR, "spatial-7.1.conf")
    sp_src = os.path.join(PLUGIN_ASSETS_DIR, "spatial-7.1.conf")
    if os.path.exists(sp_src):
        try:
            rendered = read_text_safe(sp_src, "").replace("@USER_HOME@", home_dir)
            if rendered:
                _write_if_changed(sp_dst, rendered)
        except Exception:
            pass

    udev_dst = os.path.join(CONFIG_DIR, "99-razer-blackshark.rules")
    udev_src = os.path.join(PLUGIN_ASSETS_DIR, "99-razer-blackshark.rules")
    if os.path.exists(udev_src):
        try:
            with open(udev_src, "rb") as f:
                src_bytes = f.read()
            dst_bytes = b""
            if os.path.exists(udev_dst):
                with open(udev_dst, "rb") as f:
                    dst_bytes = f.read()
            if src_bytes != dst_bytes:
                shutil.copy2(udev_src, udev_dst)
        except Exception:
            pass

    systemd_dir = os.path.expanduser("~/.config/systemd/user")
    os.makedirs(systemd_dir, exist_ok=True)
    pipewire_bin = shutil.which("pipewire") or "/usr/bin/pipewire"
    units = {
        "blackshark-spatial.service": (
            "[Unit]\n"
            "Description=Razer Headset 7.1 Virtual Surround (PipeWire Filter-Chain)\n"
            "After=pipewire.service easyeffects.service\n"
            "BindsTo=pipewire.service\n\n"
            "[Service]\n"
            "Type=simple\n"
            f"ExecStart={pipewire_bin} -c %h/.config/blackshark/spatial-7.1.conf\n"
            "Restart=on-failure\n"
            "RestartSec=1\n\n"
            "[Install]\n"
            "WantedBy=default.target\n"
        ),
        "blackshark-volume-sync.service": (
            "[Unit]\n"
            "Description=Razer Headset Volume Synchronization Daemon\n"
            "After=pipewire.service wireplumber.service graphical-session.target\n"
            "Wants=graphical-session.target\n"
            "BindsTo=pipewire.service\n\n"
            "[Service]\n"
            "Type=simple\n"
            f"ExecStart={CTL_BIN} volume-sync\n"
            "Restart=always\n"
            "RestartSec=2\n\n"
            "[Install]\n"
            "WantedBy=default.target\n"
        ),
    }

    reload_needed = False
    for unit_name, unit_body in units.items():
        unit_path = os.path.join(systemd_dir, unit_name)
        try:
            if _write_if_changed(unit_path, unit_body):
                reload_needed = True
        except Exception:
            pass

    if reload_needed and has_user_systemd():
        subprocess.run(["systemctl", "--user", "daemon-reload"], capture_output=True)

    ensure_cli_symlink()


def ensure_volume_sync_service_running():
    try:
        ensure_runtime_environment()
        if has_user_systemd():
            p = subprocess.run(["systemctl", "--user", "is-active", "--quiet", "blackshark-volume-sync"], capture_output=True)
            if p.returncode != 0:
                subprocess.run(["systemctl", "--user", "start", "blackshark-volume-sync"], check=False)
        else:
            p = subprocess.run(["pgrep", "-f", "blackshark-ctl.*volume-sync"], capture_output=True)
            if p.returncode != 0:
                subprocess.Popen([CTL_BIN, "volume-sync"], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception:
        pass


def generate_default_channel_test_wav(path):
    """Synthesize an 8-channel (7.1) directional test tone WAV if none exists."""
    sr = 48000
    dur = 0.45
    gap = 0.12
    # Channel order: FL(0), FR(1), FC(2), LFE(3), RL(4), RR(5), SL(6), SR(7)
    order = ((0, 523.25), (2, 659.25), (1, 587.33), (7, 493.88), (5, 440.0), (4, 392.0), (6, 466.16), (3, 75.0))
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(8)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        frames = bytearray()
        n_tone = int(sr * dur)
        n_gap = int(sr * gap)
        for ch_idx, freq in order:
            for i in range(n_tone):
                env = min(1.0, i / 400.0) * min(1.0, (n_tone - i) / 600.0)
                val = int(12000 * env * math.sin(2.0 * math.pi * freq * i / sr))
                for ch in range(8):
                    frames += struct.pack("<h", val if ch == ch_idx else 0)
            frames += b"\x00\x00" * (8 * n_gap)
        wf.writeframes(bytes(frames))


def patch_spatial_conf_home(sp_conf_path):
    if not os.path.exists(sp_conf_path):
        return
    try:
        content = read_text_safe(sp_conf_path, "")
        home_dir = os.path.expanduser("~")
        new_c = re.sub(r"(@USER_HOME@|/home/[^/]+)/\.config/blackshark", f"{home_dir}/.config/blackshark", content)
        if new_c and new_c != content:
            atomic_write_text(sp_conf_path, new_c)
    except Exception:
        pass
