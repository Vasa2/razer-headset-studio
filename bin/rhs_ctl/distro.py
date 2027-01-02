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


_FAMILY_GROUPS = (
    ("nixos", {"nixos"}, set()),
    ("arch", {"arch", "cachyos", "endeavouros", "manjaro", "garuda", "artix", "steamos"}, {"arch"}),
    ("fedora_group", {"fedora", "nobara", "bazzite", "aurora", "bluefin", "ultramarine", "centos", "rhel", "rocky", "almalinux"}, {"fedora", "rhel"}),
    ("debian", {"ubuntu", "debian", "linuxmint", "pop", "zorin", "elementary", "kali", "neon", "mx", "antix"}, {"ubuntu", "debian"}),
    ("void", {"void"}, {"void"}),
)


def detect_distro_info(os_release_path=None):
    """Classify the host Linux distribution into a package-manager family."""
    osr = parse_os_release(os_release_path)
    did = osr.get("ID", "").lower().strip()
    id_like = set(osr.get("ID_LIKE", "").lower().split())
    variant = osr.get("VARIANT_ID", "").lower().strip()
    pretty = osr.get("PRETTY_NAME") or osr.get("NAME") or (did.capitalize() if did else "Linux")
    is_ostree = os.path.exists("/run/ostree-booted") or variant in ("silverblue", "kinoite", "sericea", "onyx", "bazzite", "ublue") or did in ("bazzite", "aurora", "bluefin")
    family = "generic"
    for fam, ids, likes in _FAMILY_GROUPS:
        if did in ids or (id_like & likes):
            family = ("fedora_ostree" if is_ostree else "fedora") if fam == "fedora_group" else fam
            break
    else:
        if did.startswith("opensuse") or did in ("sles", "suse") or ("opensuse" in id_like or "suse" in id_like):
            family = "opensuse"
        elif did in ("alpine", "gentoo"):
            family = did
    return {"id": did or "linux", "name": pretty, "family": family}


def build_distro_install_command(family, missing_keys):
    """Build a single copy-pasteable install command strictly for the user's detected Linux distribution."""
    if not missing_keys:
        return ""
    if family == "nixos":
        lines = (["services.pipewire.enable = true;"] if ("pipewire" in missing_keys or "wireplumber" in missing_keys) else []) + (["services.pipewire.pulse.enable = true;"] if "pactl" in missing_keys else []) + (["environment.systemPackages = [ pkgs.easyeffects ];"] if "easyeffects" in missing_keys else [])
        return " ".join(lines)
    if family == "fedora_ostree":
        base_map = {"pipewire": "pipewire-utils", "pactl": "pulseaudio-utils", "wireplumber": "wireplumber"}
        base_pkgs = list(dict.fromkeys(base_map[k] for k in missing_keys if k in base_map))
        cmds = (["rpm-ostree install " + " ".join(base_pkgs)] if base_pkgs else []) + (["flatpak install -y flathub com.github.wwmm.easyeffects"] if "easyeffects" in missing_keys else [])
        return " && ".join(cmds)
    if family in _DISTRO_PKG_TABLE:
        tpl, pkg_map = _DISTRO_PKG_TABLE[family]
        pkgs = list(dict.fromkeys(tok for k in missing_keys for tok in pkg_map.get(k, "").split()))
        return tpl.format(pkgs=" ".join(pkgs)) if pkgs else ""
    fallback = {"pipewire": "pipewire", "pactl": "pactl (pulseaudio-utils / pipewire-pulse)", "wireplumber": "wireplumber", "easyeffects": "easyeffects"}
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
        res = subprocess.run(["systemctl", "--user", "is-active", "--quiet", unit_name], timeout=3)
        return res.returncode == 0
    except Exception:
        return False


def _build_udev_command(udev_ok, family):
    if udev_ok:
        return ""
    if family == "nixos":
        return 'services.udev.packages = [ (pkgs.writeTextDir "lib/udev/rules.d/99-razer-blackshark.rules" (builtins.readFile ./assets/99-razer-blackshark.rules)) ];'
    rules_file = os.path.join(PLUGIN_ASSETS_DIR, "99-razer-blackshark.rules")
    return f'sudo cp "{rules_file}" /etc/udev/rules.d/99-razer-blackshark.rules && sudo udevadm control --reload-rules && sudo udevadm trigger'


def get_system_check(dev_info=None, include_runtime=False):
    """Inspect host distro, audio binaries, EasyEffects backend, and HID udev permissions."""
    distro, ee = detect_distro_info(), get_ee_env()
    checks = {
        "pipewire": bool(shutil.which("pipewire") and shutil.which("pw-link") and shutil.which("pw-dump")),
        "pactl": bool(shutil.which("pactl")),
        "wireplumber": bool(shutil.which("wpctl")),
        "easyeffects": bool(ee["available"]),
    }
    missing_keys = [k for k in ("pipewire", "pactl", "wireplumber", "easyeffects") if not checks[k]]
    udev_ok = not (dev_info and dev_info.get("present") and dev_info.get("protocol", "audio_only") != "audio_only" and not dev_info.get("hidraw"))
    report = {
        "distro": distro, "checks": checks, "missing_keys": missing_keys,
        "ee_backend": ee["backend"], "ee_major_version": ee["major_version"], "systemd_user": has_user_systemd(),
        "udev_ok": udev_ok, "install_command": build_distro_install_command(distro["family"], missing_keys),
        "udev_command": _build_udev_command(udev_ok, distro["family"]), "needs_attention": bool(missing_keys) or (not udev_ok),
    }
    if include_runtime:
        report["optional_checks"] = {k: bool(shutil.which(b)) for k, b in (("pw_loopback", "pw-loopback"), ("pw_play", "pw-play"), ("pw_metadata", "pw-metadata"))}
        report["optional_checks"]["file_dialog"] = _has_file_dialog_backend()
        report["services"] = {
            "easyeffects_running": is_easyeffects_process_running(), "easyeffects_pipeline_alive": is_easyeffects_pipeline_alive(),
            "volume_sync_active": _service_is_active("blackshark-volume-sync.service"),
            "spatial_active": _service_is_active(SPATIAL_SERVICE), "dms_settings_path": resolve_dms_settings_path(),
        }
    return report


def cmd_doctor():
    dev_info = detect_blackshark_device()
    rep = {
        "device": dev_info,
        "system_check": get_system_check(dev_info, include_runtime=True),
    }
    print(json.dumps(rep, indent=2, ensure_ascii=False))
