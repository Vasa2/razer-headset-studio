"""EasyEffects 7/8 (native & Flatpak) process, IPC socket, and config management."""

import os
import re
import shutil
import socket
import subprocess
import sys
import time

from .storage import atomic_write_text, read_text_safe

_EE_ENV_CACHE = None
_SYSTEMD_USER_CACHE = None

_DISPLAY_ENV_KEYS = (
    "WAYLAND_DISPLAY",
    "DISPLAY",
    "XDG_RUNTIME_DIR",
    "DBUS_SESSION_BUS_ADDRESS",
    "XDG_CURRENT_DESKTOP",
    "XDG_SESSION_TYPE",
    "XAUTHORITY",
)


def reset_ee_caches():
    global _EE_ENV_CACHE, _SYSTEMD_USER_CACHE
    _EE_ENV_CACHE = None
    _SYSTEMD_USER_CACHE = None


def has_user_systemd():
    """Return True when systemd user session manager is active."""
    global _SYSTEMD_USER_CACHE
    if _SYSTEMD_USER_CACHE is not None:
        return _SYSTEMD_USER_CACHE
    if not shutil.which("systemctl"):
        _SYSTEMD_USER_CACHE = False
        return False
    try:
        r = subprocess.run(
            ["systemctl", "--user", "show-environment"],
            stdout=subprocess.DEVNULL,
            stderr=subprocess.DEVNULL,
            timeout=1.5,
        )
        _SYSTEMD_USER_CACHE = (r.returncode == 0)
    except Exception:
        _SYSTEMD_USER_CACHE = False
    return _SYSTEMD_USER_CACHE


def get_systemd_user_environment():
    """Fetch selected session/display environment variables from systemd --user."""
    env_map = {}
    if not has_user_systemd():
        return env_map
    try:
        out = subprocess.check_output(
            ["systemctl", "--user", "show-environment"],
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=1.5,
        )
        for line in out.splitlines():
            if "=" not in line:
                continue
            k, v = line.split("=", 1)
            if k in _DISPLAY_ENV_KEYS and v:
                env_map[k] = v
    except Exception:
        pass
    return env_map


def build_ee_subprocess_env(headless_ok=True, base_env=None):
    """Build subprocess environment safe against Qt6 EasyEffects display initialization crashes."""
    env = dict(os.environ if base_env is None else base_env)
    if not env.get("WAYLAND_DISPLAY") or not env.get("DISPLAY"):
        sys_env = get_systemd_user_environment()
        for k, v in sys_env.items():
            if not env.get(k):
                env[k] = v

    has_display = bool(env.get("WAYLAND_DISPLAY") or env.get("DISPLAY"))
    if headless_ok and not has_display and not env.get("QT_QPA_PLATFORM"):
        env["QT_QPA_PLATFORM"] = "offscreen"
    return env


def _has_flatpak_easyeffects():
    app_id = "com.github.wwmm.easyeffects"
    if not shutil.which("flatpak"):
        return False
    candidates = (
        f"/var/lib/flatpak/app/{app_id}",
        os.path.expanduser(f"~/.local/share/flatpak/app/{app_id}"),
        os.path.expanduser(f"~/.var/app/{app_id}"),
    )
    if any(os.path.isdir(p) for p in candidates):
        return True
    try:
        r = subprocess.run(["flatpak", "info", app_id], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=1.5)
        return r.returncode == 0
    except Exception:
        return False


def _detect_ee_major_version(cmd_prefix, config_dir, data_dir):
    if os.path.exists(os.path.join(config_dir, "db", "easyeffectsrc")):
        return 8
    if not os.path.exists(os.path.join(data_dir, "output")) and os.path.exists(os.path.join(config_dir, "output")):
        return 7
    try:
        out = subprocess.check_output(
            cmd_prefix + ["--version"],
            stderr=subprocess.DEVNULL,
            text=True,
            timeout=1.5,
            env=build_ee_subprocess_env(headless_ok=True),
        )
        m = re.search(r"(\d+)\.\d+", out)
        if m:
            return int(m.group(1))
    except Exception:
        pass
    return None


def get_ee_env():
    """Resolve EasyEffects binary (native vs Flatpak), major version (7 GTK vs 8 Qt6), and paths."""
    global _EE_ENV_CACHE
    if _EE_ENV_CACHE is not None:
        return _EE_ENV_CACHE

    uid = os.getuid()
    native_bin = shutil.which("easyeffects")
    if native_bin:
        backend = "native"
        cmd_prefix = [native_bin]
        config_dir = os.path.expanduser("~/.config/easyeffects")
        data_dir = os.path.expanduser("~/.local/share/easyeffects")
        sockets = [f"/run/user/{uid}/EasyEffectsServer"]
    elif _has_flatpak_easyeffects():
        backend = "flatpak"
        flatpak_bin = shutil.which("flatpak") or "flatpak"
        cmd_prefix = [flatpak_bin, "run", "com.github.wwmm.easyeffects"]
        config_dir = os.path.expanduser("~/.var/app/com.github.wwmm.easyeffects/config/easyeffects")
        data_dir = os.path.expanduser("~/.var/app/com.github.wwmm.easyeffects/data/easyeffects")
        sockets = [
            f"/run/user/{uid}/app/com.github.wwmm.easyeffects/EasyEffectsServer",
            f"/run/user/{uid}/EasyEffectsServer",
        ]
    else:
        backend = "none"
        cmd_prefix = []
        config_dir = os.path.expanduser("~/.config/easyeffects")
        data_dir = os.path.expanduser("~/.local/share/easyeffects")
        sockets = [f"/run/user/{uid}/EasyEffectsServer"]

    major_ver = _detect_ee_major_version(cmd_prefix, config_dir, data_dir) if backend != "none" else None
    use_legacy_cfg_presets = (
        (major_ver == 7)
        and (not os.path.exists(os.path.join(data_dir, "output")))
        and os.path.exists(os.path.join(config_dir, "output"))
    )
    presets_base = config_dir if use_legacy_cfg_presets else data_dir
    service_args = ["--gapplication-service"] if major_ver == 7 else ["--hide-window", "--service-mode"]

    _EE_ENV_CACHE = {
        "available": backend != "none",
        "backend": backend,
        "cmd_prefix": cmd_prefix,
        "major_version": major_ver,
        "service_args": service_args,
        "config_dir": config_dir,
        "data_dir": data_dir,
        "db_dir": os.path.join(config_dir, "db"),
        "db_rc": os.path.join(config_dir, "db", "easyeffectsrc"),
        "eq_rc": os.path.join(config_dir, "db", "equalizerrc"),
        "output_presets_dir": os.path.join(presets_base, "output"),
        "input_presets_dir": os.path.join(presets_base, "input"),
        "output_preset_file": os.path.join(presets_base, "output", "BlackSharkOutput.json"),
        "mic_preset_file": os.path.join(presets_base, "input", "BlackSharkMic.json"),
        "sockets": sockets,
    }
    return _EE_ENV_CACHE


def is_easyeffects_process_running():
    try:
        p = subprocess.run(["pgrep", "-x", "easyeffects"], capture_output=True)
        return p.returncode == 0
    except Exception:
        return False


def run_ee_cmd(args, timeout=2, capture_output=False):
    ee = get_ee_env()
    if not ee["available"]:
        return None
    env = build_ee_subprocess_env(headless_ok=True)
    if capture_output:
        return subprocess.run(
            ee["cmd_prefix"] + list(args),
            capture_output=True,
            text=True,
            timeout=timeout,
            env=env,
        )
    return subprocess.run(
        ee["cmd_prefix"] + list(args),
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        timeout=timeout,
        env=env,
    )


def get_ee_socket_path():
    ee = get_ee_env()
    for sp in ee["sockets"]:
        if os.path.exists(sp):
            return sp
    return ee["sockets"][0]


def ensure_easyeffects_running():
    if is_easyeffects_process_running():
        return True
    ee = get_ee_env()
    if not ee["available"]:
        return False
    launch_cmd = ee["cmd_prefix"] + ee["service_args"]
    env = build_ee_subprocess_env(headless_ok=True)
    try:
        if has_user_systemd() and shutil.which("systemd-run"):
            subprocess.run(["systemctl", "--user", "reset-failed", "easyeffects-user.service"], capture_output=True)
            sys_run_cmd = ["systemd-run", "--user", "--unit=easyeffects-user"]
            for k in _DISPLAY_ENV_KEYS + ("QT_QPA_PLATFORM",):
                if env.get(k):
                    sys_run_cmd.append(f"--setenv={k}={env[k]}")
            subprocess.run(sys_run_cmd + launch_cmd, capture_output=True)
        else:
            subprocess.Popen(
                launch_cmd,
                start_new_session=True,
                stdout=subprocess.DEVNULL,
                stderr=subprocess.DEVNULL,
                env=env,
            )
        time.sleep(1.0)
        return True
    except Exception:
        return False


def ee_load_preset(section_name, preset_name):
    """Load an EasyEffects preset via UNIX socket first, falling back to CLI."""
    sock_path = get_ee_socket_path()
    if sock_path and os.path.exists(sock_path):
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.settimeout(0.5)
                s.connect(sock_path)
                s.sendall(f"load_preset:{section_name}:{preset_name}\n".encode("utf-8"))
                return True
        except Exception:
            pass
    try:
        res = run_ee_cmd(["-l", preset_name], timeout=3)
        return res is not None and res.returncode == 0
    except Exception:
        return False


def make_eq_channel_bands(gains):
    freqs = (32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000)
    res = {}
    for i, f in enumerate(freqs):
        res[f"band{i}"] = {
            "frequency": float(f),
            "gain": float(gains[i]),
            "mode": "RLC (BT)",
            "mute": False,
            "q": 1.4,
            "slope": "x1",
            "solo": False,
            "type": "Bell",
        }
    return res


def make_limiter_preset(threshold=-0.5, attack=5.0, release=10.0, oversampling="Half x2/24 bit"):
    """Build an EasyEffects 8.x LSP Limiter block that catches peaks without boosting volume."""
    return {
        "alr": False,
        "alr-attack": 5.0,
        "alr-knee": 0.0,
        "alr-release": 50.0,
        "attack": attack,
        "bypass": False,
        "dithering": "None",
        "gain-boost": False,
        "input-gain": 0.0,
        "lookahead": 5.0,
        "mode": "Herm Thin",
        "output-gain": 0.0,
        "oversampling": oversampling,
        "release": release,
        "sidechain-preamp": 0.0,
        "sidechain-type": "Internal",
        "stereo-link": 100.0,
        "threshold": threshold,
    }


def is_easyeffects_pipeline_alive():
    """Verify EasyEffects SOE nodes exist and easyeffects_sink feeds into ee_soe_*."""
    try:
        links = subprocess.check_output(["pw-link", "-l"], stderr=subprocess.DEVNULL, text=True)
        in_monitor = False
        for line in links.splitlines():
            if line.startswith("easyeffects_sink:monitor_FL"):
                in_monitor = True
                continue
            if in_monitor:
                if not line.startswith(" "):
                    break
                if "|-> ee_soe_" in line:
                    return True
    except Exception:
        pass
    return False


def parse_ee_equalizerrc(sec_prefix):
    db_path = get_ee_env()["eq_rc"]
    text = read_text_safe(db_path, "")
    if not text:
        return None
    try:
        sections = {}
        cur = None
        for line in text.splitlines():
            l = line.strip()
            if l.startswith("[") and l.endswith("]"):
                cur = l
                sections[cur] = {}
            elif cur and "=" in l:
                k, v = l.split("=", 1)
                sections[cur][k.strip()] = v.strip()

        main_sec = sections.get(f"[{sec_prefix}][Equalizer#0]", {})
        left_sec = sections.get(f"[{sec_prefix}][Equalizer#0#left]", {}) or sections.get(
            f"[{sec_prefix}][Equalizer#0#right]", {}
        )
        if not left_sec:
            return None

        preamp = float(main_sec.get("inputGain", 0.0))
        num_bands = int(main_sec.get("numBands", 10))

        bands_dict = {}
        for k, v in left_sec.items():
            if k.startswith("band"):
                m = re.match(r"^(\d+)([A-Za-z]+)$", k[4:])
                if m:
                    idx = int(m.group(1))
                    bands_dict.setdefault(idx, {})[m.group(2).lower()] = v

        type_map = {-1: "Low-shelf", 0: "Bell", 1: "High-shelf", 2: "Low-pass", 3: "High-pass", 4: "Notch"}
        param_bands = []
        for idx in sorted(bands_dict.keys()):
            if num_bands > 0 and idx >= num_bands:
                continue
            b = bands_dict[idx]
            freq = float(b.get("frequency", 1000.0))
            gain = float(b.get("gain", 0.0))
            q = float(b.get("q", 1.41))
            t_code = int(b.get("type", 0))
            t_str = "Low-shelf" if (t_code == -1 and freq < 1000) else (
                "High-shelf" if t_code == -1 else type_map.get(t_code, "Bell")
            )
            param_bands.append({
                "frequency": round(freq, 1),
                "gain": round(gain, 1),
                "q": round(q, 2),
                "type": t_str,
                "mode": "RLC (BT)",
                "slope": "x1",
                "mute": b.get("mute", "false").lower() in ("true", "1"),
                "solo": b.get("solo", "false").lower() in ("true", "1"),
            })
        return {
            "preamp": round(preamp, 1),
            "param_bands": param_bands,
            "mtime": os.path.getmtime(db_path),
            "source": "EasyEffects Live DB (equalizerrc)",
        }
    except Exception:
        return None


def parse_ee_preset_json(json_path, section_name="output"):
    if not os.path.exists(json_path):
        return None
    try:
        import json

        with open(json_path, "r", encoding="utf-8") as f:
            data = json.load(f)
        eq = data.get(section_name, {}).get("equalizer", {})
        if not eq:
            return None
        preamp = float(eq.get("input-gain", 0.0))
        left = eq.get("left", {}) or eq.get("right", {})
        if not left:
            return None

        param_bands = []
        for k in sorted(left.keys(), key=lambda x: int(x.replace("band", "")) if x.replace("band", "").isdigit() else 0):
            b = left[k]
            param_bands.append({
                "frequency": round(float(b.get("frequency", 1000.0)), 1),
                "gain": round(float(b.get("gain", 0.0)), 1),
                "q": round(float(b.get("q", 1.41)), 2),
                "type": b.get("type", "Bell"),
                "mode": b.get("mode", "RLC (BT)"),
                "slope": b.get("slope", "x1"),
                "mute": bool(b.get("mute", False)),
                "solo": bool(b.get("solo", False)),
            })
        return {
            "preamp": round(preamp, 1),
            "param_bands": param_bands,
            "mtime": os.path.getmtime(json_path),
            "source": f"EasyEffects Preset ({os.path.basename(json_path)})",
        }
    except Exception:
        return None


def parse_ee_via_ipc(section_name="output"):
    sock_path = get_ee_socket_path()
    if not sock_path or not os.path.exists(sock_path):
        return None
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(1.0)
            s.connect(sock_path)

            def query(prop):
                s.sendall(f"get_property:{section_name}:equalizer:0:{prop}\n".encode("utf-8"))
                return s.recv(1024).decode("utf-8", errors="ignore").strip()

            nb_str = query("numBands")
            if not nb_str or not nb_str.isdigit():
                return None
            num_bands = int(nb_str)
            if num_bands <= 0:
                return None

            try:
                preamp = float(query("inputGain"))
            except Exception:
                preamp = 0.0

            type_map = {
                -1: "Low-shelf",
                0: "Bell",
                1: "Bell",
                2: "Low-shelf",
                3: "High-shelf",
                4: "Low-pass",
                5: "High-pass",
                6: "Notch",
            }
            param_bands = []
            for i in range(num_bands):
                g_str = query(f"left:band{i}Gain")
                f_str = query(f"left:band{i}Frequency")
                q_str = query(f"left:band{i}Q")
                t_str = query(f"left:band{i}Type")
                mute_str = query(f"left:band{i}Mute")
                solo_str = query(f"left:band{i}Solo")

                gain = float(g_str) if g_str else 0.0
                freq = float(f_str) if f_str else 1000.0
                q_val = float(q_str) if q_str else 1.41
                try:
                    t_code = int(t_str)
                except Exception:
                    t_code = 1

                t_name = (
                    ("Low-shelf" if freq < 1000 else "High-shelf")
                    if t_code == -1
                    else type_map.get(t_code, "Bell")
                )
                param_bands.append({
                    "frequency": round(freq, 1),
                    "gain": round(gain, 1),
                    "q": round(q_val, 2),
                    "type": t_name,
                    "mode": "RLC (BT)",
                    "slope": "x1",
                    "mute": mute_str.lower() in ("true", "1") if mute_str else False,
                    "solo": solo_str.lower() in ("true", "1") if solo_str else False,
                })
            return {
                "preamp": round(preamp, 1),
                "param_bands": param_bands,
                "source": "EasyEffects Live IPC Socket",
            }
    except Exception:
        return None


def get_freshest_ee_eq(section_name="output"):
    parsed_ipc = parse_ee_via_ipc(section_name)
    if parsed_ipc and parsed_ipc.get("param_bands"):
        return parsed_ipc

    sec_prefix = "soe" if section_name == "output" else "sie"
    ee = get_ee_env()
    default_json = ee["output_preset_file"] if section_name == "output" else ee["mic_preset_file"]

    active_preset = None
    if ee["available"]:
        try:
            res = run_ee_cmd(["-a", section_name], timeout=2, capture_output=True)
            if res and res.returncode == 0 and res.stdout.strip():
                active_preset = res.stdout.strip().splitlines()[0].strip()
        except Exception:
            pass

    json_candidates = []
    if active_preset:
        base_dir = ee["output_presets_dir"] if section_name == "output" else ee["input_presets_dir"]
        preset_file = os.path.join(base_dir, f"{active_preset}.json")
        if os.path.exists(preset_file):
            json_candidates.append(preset_file)
    if os.path.exists(default_json) and default_json not in json_candidates:
        json_candidates.append(default_json)

    best_json = json_candidates[0] if json_candidates else default_json
    parsed_json = parse_ee_preset_json(best_json, section_name) if os.path.exists(best_json) else None
    parsed_db = parse_ee_equalizerrc(sec_prefix)

    if parsed_json and parsed_db:
        if parsed_db.get("mtime", 0) >= parsed_json.get("mtime", 0) and parsed_db.get("param_bands"):
            return parsed_db
        if parsed_json.get("param_bands"):
            return parsed_json
        if parsed_db.get("param_bands"):
            return parsed_db

    if parsed_json and parsed_json.get("param_bands"):
        return parsed_json
    if parsed_db and parsed_db.get("param_bands"):
        return parsed_db
    return None


def ensure_easyeffects_device_binding(hw_sink, hw_src=None, on_restarted=None):
    """Ensure EasyEffects targets the active Razer sink/source without needless restarts."""
    if not hw_sink:
        return False
    ee = get_ee_env()
    if not ee["available"]:
        return False
    ee_cfg = ee["db_rc"]

    if (
        not os.path.exists(ee_cfg)
        and ee["backend"] == "native"
        and ee.get("major_version") == 7
        and shutil.which("gsettings")
    ):
        try:
            schemas = subprocess.check_output(["gsettings", "list-schemas"], stderr=subprocess.DEVNULL, text=True, timeout=1.5)
            if "com.github.wwmm.easyeffects.streamoutputs" in schemas:
                subprocess.run(["gsettings", "set", "com.github.wwmm.easyeffects.streamoutputs", "output-device", hw_sink], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                subprocess.run(["gsettings", "set", "com.github.wwmm.easyeffects.streamoutputs", "use-default-output-device", "false"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            if hw_src and "com.github.wwmm.easyeffects.streaminputs" in schemas:
                subprocess.run(["gsettings", "set", "com.github.wwmm.easyeffects.streaminputs", "input-device", hw_src], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
                subprocess.run(["gsettings", "set", "com.github.wwmm.easyeffects.streaminputs", "use-default-input-device", "false"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        except Exception:
            pass
        ensure_easyeffects_running()
        return True

    cur_out_dev = None
    cur_in_dev = None
    txt = read_text_safe(ee_cfg, "")
    for line in txt.splitlines():
        if line.startswith("outputDevice="):
            cur_out_dev = line.split("=", 1)[1].strip()
        elif line.startswith("inputDevice="):
            cur_in_dev = line.split("=", 1)[1].strip()

    stale_out = bool(cur_out_dev and cur_out_dev != hw_sink)
    stale_in = bool(hw_src and cur_in_dev and cur_in_dev != hw_src)
    running = is_easyeffects_process_running()
    pipe_dead = not is_easyeffects_pipeline_alive()

    if not (stale_out or stale_in or pipe_dead or not running):
        return False

    if running and (stale_out or stale_in or pipe_dead):
        try:
            run_ee_cmd(["-q"], timeout=2)
        except Exception:
            pass
        for _ in range(20):
            if not is_easyeffects_process_running():
                break
            time.sleep(0.1)

    if txt:
        try:
            new_txt = re.sub(r"^outputDevice=.*$", f"outputDevice={hw_sink}", txt, flags=re.M)
            new_txt = re.sub(r"^useDefaultOutputDevice=.*$", "useDefaultOutputDevice=false", new_txt, flags=re.M)
            if hw_src:
                new_txt = re.sub(r"^inputDevice=.*$", f"inputDevice={hw_src}", new_txt, flags=re.M)
            if new_txt != txt:
                atomic_write_text(ee_cfg, new_txt)
        except Exception:
            pass

    ensure_easyeffects_running()
    for _ in range(20):
        out = subprocess.run(["pactl", "list", "sinks", "short"], capture_output=True, text=True)
        if "easyeffects_sink" in out.stdout:
            break
        time.sleep(0.1)
    time.sleep(0.3)
    if on_restarted:
        on_restarted()
    return True


def cmd_open_easyeffects():
    import json

    ee = get_ee_env()
    if not ee["available"]:
        print(json.dumps({"success": False, "error": "easyeffects_not_installed"}))
        sys.exit(1)
    subprocess.Popen(
        ee["cmd_prefix"],
        start_new_session=True,
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        env=build_ee_subprocess_env(headless_ok=False),
    )
    print(json.dumps({"success": True, "backend": ee["backend"]}))
