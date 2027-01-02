"""Runtime bootstrap for HRIR assets, spatial filter-chain config, systemd units, and CLI links."""

from array import array
import math
import os
import re
import shutil
import subprocess
import sys
import wave

from .constants import (
    CONFIG_DIR,
    CTL_BIN,
    HRIR_DIR,
    PLUGIN_ASSETS_DIR,
    SPATIAL_PROFILES,
)
from .easyeffects import has_user_systemd
from .storage import atomic_write_text, load_spatial_state, read_text_safe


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


def _copy_if_bytes_differ(src, dst):
    with open(src, "rb") as sf:
        src_bytes = sf.read()
    if os.path.exists(dst):
        with open(dst, "rb") as df:
            if df.read() == src_bytes:
                return
    shutil.copy2(src, dst)


def _sync_hrir_and_udev(home_dir):
    src_hrir = os.path.join(PLUGIN_ASSETS_DIR, "hrir")
    if os.path.isdir(src_hrir):
        bundled = {meta["file"] for meta in SPATIAL_PROFILES.values()}
        for fname in sorted(bundled):
            src_wav = os.path.join(src_hrir, fname)
            if os.path.exists(src_wav):
                try:
                    _copy_if_bytes_differ(src_wav, os.path.join(HRIR_DIR, fname))
                except Exception:
                    pass
    sp_src = os.path.join(PLUGIN_ASSETS_DIR, "spatial-7.1.conf")
    if os.path.exists(sp_src):
        try:
            rendered = read_text_safe(sp_src, "").replace("@USER_HOME@", home_dir)
            prof_gain = float(SPATIAL_PROFILES.get(load_spatial_state().get("profile", "razer_thx"), {}).get("gain", 1.0))
            rendered = re.sub(r"(label = convolver[^\n]*\bgain = )\d+(?:\.\d+)?", lambda m: f"{m.group(1)}{prof_gain:.3f}", rendered)
            if rendered:
                _write_if_changed(os.path.join(CONFIG_DIR, "spatial-7.1.conf"), rendered)
        except Exception:
            pass
    udev_src, udev_dst = os.path.join(PLUGIN_ASSETS_DIR, "99-razer-blackshark.rules"), os.path.join(CONFIG_DIR, "99-razer-blackshark.rules")
    if os.path.exists(udev_src):
        try:
            _copy_if_bytes_differ(udev_src, udev_dst)
        except Exception:
            pass


def _sync_systemd_units():
    systemd_dir = os.path.expanduser("~/.config/systemd/user")
    os.makedirs(systemd_dir, exist_ok=True)
    pipewire_bin = shutil.which("pipewire") or "/usr/bin/pipewire"
    units = {
        "blackshark-spatial.service": (
            "[Unit]\nDescription=Razer Headset 7.1 Virtual Surround (PipeWire Filter-Chain)\n"
            "After=pipewire.service easyeffects.service\nBindsTo=pipewire.service\n\n[Service]\nType=simple\n"
            f'ExecStart="{pipewire_bin}" -c %h/.config/blackshark/spatial-7.1.conf\nRestart=on-failure\nRestartSec=1\n\n'
            "[Install]\nWantedBy=default.target\n"
        ),
        "blackshark-volume-sync.service": (
            "[Unit]\nDescription=Razer Headset Volume Synchronization Daemon\n"
            "After=pipewire.service wireplumber.service graphical-session.target\nWants=graphical-session.target\nBindsTo=pipewire.service\n\n"
            f'[Service]\nType=simple\nExecStart="{CTL_BIN}" volume-sync\nRestart=always\nRestartSec=2\n\n'
            "[Install]\nWantedBy=default.target\n"
        ),
    }
    reload_needed = False
    for unit_name, unit_body in units.items():
        try:
            if _write_if_changed(os.path.join(systemd_dir, unit_name), unit_body):
                reload_needed = True
        except Exception:
            pass
    if reload_needed and has_user_systemd():
        subprocess.run(["systemctl", "--user", "daemon-reload"], capture_output=True, timeout=5)


def ensure_runtime_environment():
    """Bootstrap user config, HRIR assets, spatial-7.1.conf, udev rules, and systemd user units."""
    os.makedirs(CONFIG_DIR, exist_ok=True)
    os.makedirs(HRIR_DIR, exist_ok=True)
    _sync_hrir_and_udev(os.path.expanduser("~"))
    _sync_systemd_units()
    ensure_cli_symlink()


def ensure_volume_sync_service_running():
    try:
        ensure_runtime_environment()
        if has_user_systemd():
            p = subprocess.run(["systemctl", "--user", "is-active", "--quiet", "blackshark-volume-sync"], capture_output=True, timeout=3)
            if p.returncode != 0:
                subprocess.run(["systemctl", "--user", "start", "blackshark-volume-sync"], check=False, timeout=5)
        else:
            if shutil.which("pgrep"):
                p = subprocess.run(["pgrep", "-u", str(os.getuid()), "-f", "blackshark-ctl.*volume-sync"], capture_output=True, timeout=2)
                if p.returncode == 0:
                    return
            subprocess.Popen([CTL_BIN, "volume-sync"], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception:
        pass


def generate_default_channel_test_wav(path):
    """Synthesize an 8-channel (7.1) directional test tone WAV if none exists."""
    sr, dur, gap = 48000, 0.45, 0.12
    # Channel order: FL(0), FR(1), FC(2), LFE(3), RL(4), RR(5), SL(6), SR(7)
    order = ((0, 523.25), (2, 659.25), (1, 587.33), (7, 493.88), (5, 440.0), (4, 392.0), (6, 466.16), (3, 75.0))
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    n_tone, n_gap = int(sr * dur), int(sr * gap)
    gap_bytes = b"\x00\x00" * (8 * n_gap)
    with wave.open(path, "wb") as wf:
        wf.setnchannels(8)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        for ch_idx, freq in order:
            buf = array("h", [0]) * (8 * n_tone)
            omega = 2.0 * math.pi * freq / sr
            for i in range(n_tone):
                env = min(1.0, i / 400.0) * min(1.0, (n_tone - i) / 600.0)
                buf[i * 8 + ch_idx] = int(12000 * env * math.sin(omega * i))
            if sys.byteorder == "big":
                buf.byteswap()
            wf.writeframes(buf.tobytes())
            wf.writeframes(gap_bytes)


def patch_spatial_conf_home(sp_conf_path):
    if not os.path.exists(sp_conf_path):
        return
    try:
        content = read_text_safe(sp_conf_path, "")
        home_dir = os.path.expanduser("~")
        new_c = re.sub(
            r"(@USER_HOME@|/var/home/[^/]+|/home/[^/]+|/root)/\.config/blackshark",
            lambda _m: f"{home_dir}/.config/blackshark",
            content,
        )
        if new_c and new_c != content:
            atomic_write_text(sp_conf_path, new_c)
    except Exception:
        pass
