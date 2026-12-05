"""Host Linux distribution classification and diagnostic system health checks."""

import json
import os
import shutil
import subprocess

from .constants import PLUGIN_ASSETS_DIR, SPATIAL_SERVICE
from .devices import detect_blackshark_device
from .easyeffects import (
    get_ee_env,
    has_user_systemd,
    is_easyeffects_pipeline_alive,
    is_easyeffects_process_running,
)
from .storage import resolve_dms_settings_path

_DISTRO_PKG_TABLE = {
    "arch": (
        "sudo pacman -S --needed {pkgs}",
        {
            "pipewire": "pipewire",
            "pactl": "pipewire-pulse",
            "wireplumber": "wireplumber",
            "easyeffects": "easyeffects",
        },
    ),
    "fedora": (
        "sudo dnf install -y {pkgs}",
        {
            "pipewire": "pipewire pipewire-utils",
            "pactl": "pulseaudio-utils",
            "wireplumber": "wireplumber",
            "easyeffects": "easyeffects",
        },
    ),
    "debian": (
        "sudo apt update && sudo apt install -y {pkgs}",
        {
            "pipewire": "pipewire pipewire-bin",
            "pactl": "pulseaudio-utils",
            "wireplumber": "wireplumber",
            "easyeffects": "easyeffects",
        },
    ),
    "opensuse": (
        "sudo zypper install -y {pkgs}",
        {
            "pipewire": "pipewire pipewire-tools",
            "pactl": "pipewire-pulseaudio",
            "wireplumber": "wireplumber",
            "easyeffects": "easyeffects",
        },
    ),
    "void": (
        "sudo xbps-install -S {pkgs}",
        {
            "pipewire": "pipewire",
            "pactl": "pipewire-pulse",
            "wireplumber": "wireplumber",
            "easyeffects": "easyeffects",
        },
    ),
    "alpine": (
        "doas apk add {pkgs}",
        {
            "pipewire": "pipewire pipewire-tools",
            "pactl": "pipewire-pulse",
            "wireplumber": "wireplumber",
            "easyeffects": "easyeffects",
        },
    ),
    "gentoo": (
        "sudo emerge -av {pkgs}",
        {
            "pipewire": "media-video/pipewire",
            "pactl": "media-sound/pulseaudio-utils",
            "wireplumber": "media-video/wireplumber",
            "easyeffects": "media-sound/easyeffects",
        },
    ),
}


def parse_os_release(path=None):
    target = path or os.environ.get("BLACKSHARK_OS_RELEASE", "/etc/os-release")
    info = {}
    if os.path.exists(target):
        try:
            with open(target, "r", encoding="utf-8", errors="ignore") as f:
                for line in f:
                    line = line.strip()
                    if not line or line.startswith("#") or "=" not in line:
                        continue
                    k, v = line.split("=", 1)
                    info[k.strip().upper()] = v.strip().strip('"').strip("'")
        except Exception:
            pass
    return info


def detect_distro_info(os_release_path=None):
    """Classify the host Linux distribution into a package-manager family."""
    osr = parse_os_release(os_release_path)
    did = osr.get("ID", "").lower().strip()
    id_like = set(osr.get("ID_LIKE", "").lower().split())
    variant = osr.get("VARIANT_ID", "").lower().strip()
    pretty = osr.get("PRETTY_NAME") or osr.get("NAME") or (did.capitalize() if did else "Linux")
    is_ostree = (
        os.path.exists("/run/ostree-booted")
        or variant in ("silverblue", "kinoite", "sericea", "onyx", "bazzite", "ublue")
        or did in ("bazzite", "aurora", "bluefin")
    )

    if did == "nixos" or "nixos" in id_like:
        family = "nixos"
    elif did in ("arch", "cachyos", "endeavouros", "manjaro", "garuda", "artix", "steamos") or "arch" in id_like:
        family = "arch"
    elif (
        did in ("fedora", "nobara", "bazzite", "aurora", "bluefin", "ultramarine", "centos", "rhel", "rocky", "almalinux")
        or "fedora" in id_like
        or "rhel" in id_like
    ):
        family = "fedora_ostree" if is_ostree else "fedora"
    elif (
        did in ("ubuntu", "debian", "linuxmint", "pop", "zorin", "elementary", "kali", "neon", "mx", "antix")
        or "ubuntu" in id_like
        or "debian" in id_like
    ):
        family = "debian"
    elif did.startswith("opensuse") or did in ("sles", "suse") or "opensuse" in id_like or "suse" in id_like:
        family = "opensuse"
    elif did == "void" or "void" in id_like:
        family = "void"
    elif did == "alpine":
        family = "alpine"
    elif did == "gentoo":
        family = "gentoo"
    else:
        family = "generic"

    return {"id": did or "linux", "name": pretty, "family": family}


def build_distro_install_command(family, missing_keys):
    """Build a single copy-pasteable install command strictly for the user's detected Linux distribution."""
    if not missing_keys:
        return ""
    if family == "nixos":
        lines = []
        if "pipewire" in missing_keys or "wireplumber" in missing_keys:
            lines.append("services.pipewire.enable = true;")
        if "pactl" in missing_keys:
            lines.append("services.pipewire.pulse.enable = true;")
        if "easyeffects" in missing_keys:
            lines.append("environment.systemPackages = [ pkgs.easyeffects ];")
        return " ".join(lines)
    if family == "fedora_ostree":
        cmds = []
        base_map = {"pipewire": "pipewire-utils", "pactl": "pulseaudio-utils", "wireplumber": "wireplumber"}
        base_pkgs = []
        for k in missing_keys:
            p = base_map.get(k)
            if p and p not in base_pkgs:
                base_pkgs.append(p)
        if base_pkgs:
            cmds.append("rpm-ostree install " + " ".join(base_pkgs))
        if "easyeffects" in missing_keys:
            cmds.append("flatpak install -y flathub com.github.wwmm.easyeffects")
        return " && ".join(cmds)
    if family in _DISTRO_PKG_TABLE:
        tpl, pkg_map = _DISTRO_PKG_TABLE[family]
        pkgs = []
        for k in missing_keys:
            for tok in pkg_map.get(k, "").split():
                if tok not in pkgs:
                    pkgs.append(tok)
        return tpl.format(pkgs=" ".join(pkgs)) if pkgs else ""
    fallback = {
        "pipewire": "pipewire",
        "pactl": "pactl (pulseaudio-utils / pipewire-pulse)",
        "wireplumber": "wireplumber",
        "easyeffects": "easyeffects",
    }
    return ", ".join(fallback[k] for k in missing_keys if k in fallback)


def _has_file_dialog_backend():
    if shutil.which("zenity") or shutil.which("kdialog"):
        return True
    try:
        import importlib.util

        return importlib.util.find_spec("PySide6.QtWidgets") is not None
    except Exception:
        return False


def _service_is_active(unit_name):
    if not has_user_systemd():
        return False
    try:
        res = subprocess.run(["systemctl", "--user", "is-active", "--quiet", unit_name])
        return res.returncode == 0
    except Exception:
        return False


def get_system_check(dev_info=None, include_runtime=False):
    """Inspect host distro, audio binaries, EasyEffects backend, and HID udev permissions."""
    distro = detect_distro_info()
    ee = get_ee_env()

    checks = {
        "pipewire": bool(shutil.which("pipewire") and shutil.which("pw-link") and shutil.which("pw-dump")),
        "pactl": bool(shutil.which("pactl")),
        "wireplumber": bool(shutil.which("wpctl")),
        "easyeffects": bool(ee["available"]),
    }

    missing_keys = [k for k in ("pipewire", "pactl", "wireplumber", "easyeffects") if not checks[k]]
    install_cmd = build_distro_install_command(distro["family"], missing_keys)

    udev_ok = True
    if dev_info and dev_info.get("present"):
        proto = dev_info.get("protocol", "audio_only")
        if proto != "audio_only" and not dev_info.get("hidraw"):
            udev_ok = False

    rules_file = os.path.join(PLUGIN_ASSETS_DIR, "99-razer-blackshark.rules")
    udev_cmd = ""
    if not udev_ok:
        if distro["family"] == "nixos":
            udev_cmd = (
                'services.udev.packages = [ (pkgs.writeTextDir '
                '"lib/udev/rules.d/99-razer-blackshark.rules" '
                "(builtins.readFile ./assets/99-razer-blackshark.rules)) ];"
            )
        else:
            udev_cmd = (
                f'sudo cp "{rules_file}" /etc/udev/rules.d/99-razer-blackshark.rules '
                "&& sudo udevadm control --reload-rules && sudo udevadm trigger"
            )

    report = {
        "distro": distro,
        "checks": checks,
        "missing_keys": missing_keys,
        "ee_backend": ee["backend"],
        "ee_major_version": ee["major_version"],
        "systemd_user": has_user_systemd(),
        "udev_ok": udev_ok,
        "install_command": install_cmd,
        "udev_command": udev_cmd,
        "needs_attention": bool(missing_keys) or (not udev_ok),
    }

    if include_runtime:
        report["optional_checks"] = {
            "pw_loopback": bool(shutil.which("pw-loopback")),
            "pw_play": bool(shutil.which("pw-play")),
            "pw_metadata": bool(shutil.which("pw-metadata")),
            "file_dialog": _has_file_dialog_backend(),
        }
        report["services"] = {
            "easyeffects_running": is_easyeffects_process_running(),
            "easyeffects_pipeline_alive": is_easyeffects_pipeline_alive(),
            "volume_sync_active": _service_is_active("blackshark-volume-sync.service"),
            "spatial_active": _service_is_active(SPATIAL_SERVICE),
            "dms_settings_path": resolve_dms_settings_path(),
        }
    return report


def cmd_doctor():
    dev_info = detect_blackshark_device()
    rep = {
        "device": dev_info,
        "system_check": get_system_check(dev_info, include_runtime=True),
    }
    print(json.dumps(rep, indent=2, ensure_ascii=False))
