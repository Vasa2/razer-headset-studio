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
_SYSTEMD_ENV_CACHE = None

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
    global _EE_ENV_CACHE, _SYSTEMD_USER_CACHE, _SYSTEMD_ENV_CACHE
    _EE_ENV_CACHE = None
    _SYSTEMD_USER_CACHE = None
    _SYSTEMD_ENV_CACHE = None


def _probe_user_systemd_env():
    global _SYSTEMD_USER_CACHE, _SYSTEMD_ENV_CACHE
    if _SYSTEMD_USER_CACHE is not None and _SYSTEMD_ENV_CACHE is not None:
        return _SYSTEMD_USER_CACHE, _SYSTEMD_ENV_CACHE
    if not shutil.which("systemctl"):
        _SYSTEMD_USER_CACHE, _SYSTEMD_ENV_CACHE = False, {}
        return False, {}
    try:
        r = subprocess.run(
            ["systemctl", "--user", "show-environment"],
            capture_output=True,
            text=True,
            timeout=1.5,
        )
        if r.returncode != 0:
            _SYSTEMD_USER_CACHE, _SYSTEMD_ENV_CACHE = False, {}
            return False, {}
        env_map = {}
        for line in r.stdout.splitlines():
            if "=" not in line:
                continue
            k, v = line.split("=", 1)
            if k in _DISPLAY_ENV_KEYS and v:
                env_map[k] = v
        _SYSTEMD_USER_CACHE, _SYSTEMD_ENV_CACHE = True, env_map
    except Exception:
        _SYSTEMD_USER_CACHE, _SYSTEMD_ENV_CACHE = False, {}
    return _SYSTEMD_USER_CACHE, _SYSTEMD_ENV_CACHE


def has_user_systemd():
    """Return True when systemd user session manager is active."""
    return _probe_user_systemd_env()[0]


def get_systemd_user_environment():
    """Fetch selected session/display environment variables from systemd --user."""
    return dict(_probe_user_systemd_env()[1])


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


def _ee_runtime_dirs():
    xdg = os.environ.get("XDG_RUNTIME_DIR", "").strip()
    fallback = f"/run/user/{os.getuid()}"
    dirs = [xdg] if xdg and os.path.isabs(xdg) else []
    if fallback not in dirs:
        dirs.append(fallback)
    return dirs


def _resolve_ee_backend():
    rdirs = _ee_runtime_dirs()
    native_bin = shutil.which("easyeffects")
    if native_bin:
        return "native", [native_bin], os.path.expanduser("~/.config/easyeffects"), os.path.expanduser("~/.local/share/easyeffects"), [f"{d}/EasyEffectsServer" for d in rdirs]
    if _has_flatpak_easyeffects():
        fb = shutil.which("flatpak") or "flatpak"
        socks = [f"{d}/app/com.github.wwmm.easyeffects/EasyEffectsServer" for d in rdirs] + [f"{d}/EasyEffectsServer" for d in rdirs]
        return (
            "flatpak", [fb, "run", "com.github.wwmm.easyeffects"],
            os.path.expanduser("~/.var/app/com.github.wwmm.easyeffects/config/easyeffects"),
            os.path.expanduser("~/.var/app/com.github.wwmm.easyeffects/data/easyeffects"),
            socks,
        )
    return "none", [], os.path.expanduser("~/.config/easyeffects"), os.path.expanduser("~/.local/share/easyeffects"), [f"{d}/EasyEffectsServer" for d in rdirs]


def get_ee_env():
    """Resolve EasyEffects binary (native vs Flatpak), major version (7 GTK vs 8 Qt6), and paths."""
    global _EE_ENV_CACHE
    if _EE_ENV_CACHE is not None:
        return _EE_ENV_CACHE
    backend, cmd_prefix, cfg_dir, data_dir, sockets = _resolve_ee_backend()
    major_ver = _detect_ee_major_version(cmd_prefix, cfg_dir, data_dir) if backend != "none" else None
    use_legacy = (major_ver == 7) and (not os.path.exists(os.path.join(data_dir, "output"))) and os.path.exists(os.path.join(cfg_dir, "output"))
    presets_base = cfg_dir if use_legacy else data_dir
    _EE_ENV_CACHE = {
        "available": backend != "none", "backend": backend, "cmd_prefix": cmd_prefix, "major_version": major_ver,
        "service_args": ["--gapplication-service"] if major_ver == 7 else ["--hide-window", "--service-mode"],
        "config_dir": cfg_dir, "data_dir": data_dir, "db_dir": os.path.join(cfg_dir, "db"),
        "db_rc": os.path.join(cfg_dir, "db", "easyeffectsrc"), "eq_rc": os.path.join(cfg_dir, "db", "equalizerrc"),
        "output_presets_dir": os.path.join(presets_base, "output"), "input_presets_dir": os.path.join(presets_base, "input"),
        "output_preset_file": os.path.join(presets_base, "output", "BlackSharkOutput.json"),
        "mic_preset_file": os.path.join(presets_base, "input", "BlackSharkMic.json"), "sockets": sockets,
    }
    return _EE_ENV_CACHE


def is_easyeffects_process_running():
    """Return True if an easyeffects process is active, using pgrep or /proc fallback."""
    if shutil.which("pgrep"):
        try:
            return subprocess.run(["pgrep", "-x", "easyeffects"], capture_output=True, timeout=2).returncode == 0
        except Exception:
            pass
    try:
        for pid in os.listdir("/proc"):
            if pid.isdigit() and read_text_safe(f"/proc/{pid}/comm", "").strip() == "easyeffects":
                return True
    except Exception:
        pass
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
            subprocess.run(["systemctl", "--user", "reset-failed", "easyeffects-user.service"], capture_output=True, timeout=3)
            sys_run_cmd = ["systemd-run", "--user", "--unit=easyeffects-user"]
            for k in _DISPLAY_ENV_KEYS + ("QT_QPA_PLATFORM",):
                if env.get(k):
                    sys_run_cmd.append(f"--setenv={k}={env[k]}")
            subprocess.run(sys_run_cmd + launch_cmd, capture_output=True, timeout=5)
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


_EE_FILTER_TYPE_MAP = {
    0: "Off",
    1: "Bell",
    2: "Low-shelf",
    3: "High-shelf",
    4: "Low-pass",
    5: "High-pass",
    6: "Notch",
}


def _decode_ee_filter_type(t_code, freq):
    if t_code == -1:
        return "Low-shelf" if freq < 1000 else "High-shelf"
    return _EE_FILTER_TYPE_MAP.get(t_code, "Bell")


def _recv_line(sock, limit=4096):
    chunks = bytearray()
    while len(chunks) < limit:
        part = sock.recv(1024)
        if not part:
            break
        chunks.extend(part)
        if b"\n" in part:
            break
    return bytes(chunks).decode("utf-8", errors="ignore").splitlines()[0].strip() if chunks else ""


def _upsert_ini_key(text, section, key, value):
    sec_hdr = f"[{section}]"
    key_rx = re.compile(rf"^{re.escape(key)}=.*$", re.M)
    if key_rx.search(text):
        return key_rx.sub(f"{key}={value}", text)
    if sec_hdr in text:
        return text.replace(sec_hdr, f"{sec_hdr}\n{key}={value}", 1)
    suffix = "\n" if (not text or text.endswith("\n")) else "\n\n"
    return f"{text}{suffix}{sec_hdr}\n{key}={value}\n"


def ee_load_preset(section_name, preset_name):
    """Load an EasyEffects preset via UNIX socket first, falling back to CLI."""
    sock_path = get_ee_socket_path()
    if sock_path and os.path.exists(sock_path):
        try:
            with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
                s.settimeout(0.5)
                s.connect(sock_path)
                s.sendall(f"load_preset:{section_name}:{preset_name}\n".encode("utf-8"))
                resp = _recv_line(s).lower()
                if "error" not in resp and "fail" not in resp and "unknown" not in resp:
                    return True
        except OSError:
            pass
    try:
        res = run_ee_cmd(["-l", preset_name], timeout=3)
        return res is not None and res.returncode == 0
    except Exception:
        return False


def make_eq_band(freq, gain, q=1.41, ftype="Bell", mode="RLC (BT)", slope="x1", mute=False, solo=False):
    return {
        "frequency": round(float(freq), 1),
        "gain": round(float(gain), 1),
        "mode": mode,
        "mute": bool(mute),
        "q": round(float(q), 2),
        "slope": slope,
        "solo": bool(solo),
        "type": ftype,
    }


def extract_left_parametric_bands(eq_dict):
    left = (eq_dict or {}).get("left") or (eq_dict or {}).get("right") or {}
    if not isinstance(left, dict) or not left:
        return []
    keys = sorted(left.keys(), key=lambda x: int(x.replace("band", "")) if x.replace("band", "").isdigit() else 0)
    return [
        make_eq_band(
            b.get("frequency", 1000.0),
            b.get("gain", 0.0),
            q=b.get("q", 1.41),
            ftype=b.get("type", "Bell"),
            mode=b.get("mode", "RLC (BT)"),
            slope=b.get("slope", "x1"),
            mute=b.get("mute", False),
            solo=b.get("solo", False),
        )
        for b in (left[k] for k in keys)
    ]


def make_eq_channel_bands(gains):
    freqs = (32, 64, 125, 250, 500, 1000, 2000, 4000, 8000, 16000)
    return {f"band{i}": make_eq_band(f, gains[i], q=1.4) for i, f in enumerate(freqs)}


def make_limiter_preset(threshold=-0.8, attack=2.0, release=4.0, lookahead=2.0, oversampling="Half x2/24 bit", alr=False, mode="Herm Wide", alr_knee=-2.0):
    """Build an EasyEffects 8.x LSP Limiter block obeying LSP attack/release bounds."""
    la = max(0.1, float(lookahead))
    atk = min(float(attack), la)
    rel = min(float(release), la * 2.0)
    return {
        "alr": bool(alr),
        "alr-attack": 5.0,
        "alr-knee": alr_knee,
        "alr-release": 50.0,
        "attack": atk,
        "bypass": False,
        "dithering": "None",
        "gain-boost": False,
        "input-gain": 0.0,
        "lookahead": la,
        "mode": mode,
        "output-gain": 0.0,
        "oversampling": oversampling,
        "release": rel,
        "sidechain-preamp": 0.0,
        "sidechain-type": "Internal",
        "stereo-link": 100.0,
        "threshold": threshold,
    }


def make_compressor_preset(threshold=-18.0, ratio=2.8, attack=4.0, release=140.0, knee=-6.0, makeup=0.0, hpf_mode="12 dB/oct", hpf_freq=100.0):
    """Build an EasyEffects 8.x LSP Compressor block with sidechain HPF to prevent bass pumping."""
    return {
        "attack": attack,
        "bypass": False,
        "hpf-frequency": hpf_freq,
        "hpf-mode": hpf_mode,
        "input-gain": 0.0,
        "knee": knee,
        "lpf-frequency": 20000.0,
        "lpf-mode": "Off",
        "makeup": makeup,
        "mode": "Downward",
        "output-gain": 0.0,
        "ratio": round(ratio, 2),
        "release": release,
        "release-threshold": -100.0,
        "sidechain-mode": "RMS",
        "sidechain-preamp": 0.0,
        "sidechain-type": "Feed-forward",
        "stereo-split": False,
        "threshold": threshold,
    }


def make_exciter_preset(amount=1.5, harmonics=3.0, scope=5500.0, ceil_freq=16000.0, blend=2.0):
    """Build a zero-latency EasyEffects 8.x Calf Exciter block for airy upper-frequency clarity."""
    return {
        "amount": round(float(amount), 1),
        "blend": blend,
        "bypass": False,
        "ceil": ceil_freq,
        "ceil-active": True,
        "harmonics": harmonics,
        "input-gain": 0.0,
        "listen": False,
        "output-gain": 0.0,
        "scope": scope,
    }


def make_crossfeed_preset(fcut=700.0, feed=4.5):
    """Build a zero-latency EasyEffects 8.x BS2B Crossfeed block for natural stereo imaging."""
    return {
        "bypass": False,
        "fcut": float(fcut),
        "feed": float(feed),
        "input-gain": 0.0,
        "output-gain": 0.0,
    }


def is_easyeffects_pipeline_alive():
    """Verify EasyEffects SOE nodes exist and easyeffects_sink feeds into ee_soe_*."""
    try:
        links = subprocess.check_output(["pw-link", "-l"], stderr=subprocess.DEVNULL, text=True, timeout=3)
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


def _parse_ini_sections(text):
    sections, cur = {}, None
    for line in text.splitlines():
        l = line.strip()
        if l.startswith("[") and l.endswith("]"):
            cur = l
            sections[cur] = {}
        elif cur and "=" in l:
            k, v = l.split("=", 1)
            sections[cur][k.strip()] = v.strip()
    return sections


def parse_ee_equalizerrc(sec_prefix):
    """Parse EasyEffects equalizerrc INI state for parametric band definitions."""
    db_path = get_ee_env()["eq_rc"]
    text = read_text_safe(db_path, "")
    if not text:
        return None
    try:
        sections = _parse_ini_sections(text)
        main_sec = sections.get(f"[{sec_prefix}][Equalizer#0]", {})
        left_sec = sections.get(f"[{sec_prefix}][Equalizer#0#left]", {}) or sections.get(f"[{sec_prefix}][Equalizer#0#right]", {})
        if not left_sec:
            return None
        num_bands = int(main_sec.get("numBands", 10))
        bands_dict = {}
        for k, v in left_sec.items():
            m = re.match(r"^(\d+)([A-Za-z]+)$", k[4:]) if k.startswith("band") else None
            if m:
                bands_dict.setdefault(int(m.group(1)), {})[m.group(2).lower()] = v
        param_bands = []
        for idx in sorted(bands_dict):
            if num_bands > 0 and idx >= num_bands:
                continue
            b = bands_dict[idx]
            freq, t_code = float(b.get("frequency", 1000.0)), int(b.get("type", 1))
            if t_code == 0:
                continue
            t_str = _decode_ee_filter_type(t_code, freq)
            param_bands.append({
                "frequency": round(freq, 1), "gain": round(float(b.get("gain", 0.0)), 1), "q": round(float(b.get("q", 1.41)), 2),
                "type": t_str, "mode": "RLC (BT)", "slope": "x1",
                "mute": b.get("mute", "false").lower() in ("true", "1"), "solo": b.get("solo", "false").lower() in ("true", "1"),
            })
        return {"preamp": round(float(main_sec.get("inputGain", 0.0)), 1), "param_bands": param_bands, "mtime": os.path.getmtime(db_path), "source": "EasyEffects Live DB (equalizerrc)"}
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
        param_bands = extract_left_parametric_bands(eq)
        if not param_bands:
            return None
        return {
            "preamp": round(preamp, 1),
            "param_bands": param_bands,
            "mtime": os.path.getmtime(json_path),
            "source": f"EasyEffects Preset ({os.path.basename(json_path)})",
        }
    except Exception:
        return None


def _read_ipc_band(query_fn, idx):
    g_str, f_str, q_str = query_fn(f"left:band{idx}Gain"), query_fn(f"left:band{idx}Frequency"), query_fn(f"left:band{idx}Q")
    t_str, mute_str, solo_str = query_fn(f"left:band{idx}Type"), query_fn(f"left:band{idx}Mute"), query_fn(f"left:band{idx}Solo")
    freq = float(f_str) if f_str else 1000.0
    try:
        t_code = int(t_str)
    except (ValueError, TypeError):
        t_code = 1
    if t_code == 0:
        return None
    t_name = _decode_ee_filter_type(t_code, freq)
    return {
        "frequency": round(freq, 1), "gain": round(float(g_str) if g_str else 0.0, 1),
        "q": round(float(q_str) if q_str else 1.41, 2), "type": t_name, "mode": "RLC (BT)", "slope": "x1",
        "mute": mute_str.lower() in ("true", "1") if mute_str else False,
        "solo": solo_str.lower() in ("true", "1") if solo_str else False,
    }


def parse_ee_via_ipc(section_name="output"):
    """Query live equalizer parameters from EasyEffects over its Unix IPC socket."""
    sock_path = get_ee_socket_path()
    if not sock_path or not os.path.exists(sock_path):
        return None
    try:
        with socket.socket(socket.AF_UNIX, socket.SOCK_STREAM) as s:
            s.settimeout(1.0)
            s.connect(sock_path)
            def query(prop):
                s.sendall(f"get_property:{section_name}:equalizer:0:{prop}\n".encode("utf-8"))
                return _recv_line(s)
            nb_str = query("numBands")
            num_bands = int(nb_str) if nb_str and nb_str.isdigit() else 0
            if num_bands <= 0:
                return None
            try:
                preamp = float(query("inputGain"))
            except (ValueError, TypeError):
                preamp = 0.0
            bands = [b for i in range(num_bands) if (b := _read_ipc_band(query, i)) is not None]
            return {"preamp": round(preamp, 1), "param_bands": bands, "source": "EasyEffects Live IPC Socket"}
    except (OSError, ValueError):
        return None


def get_freshest_ee_eq(section_name="output"):
    """Return the freshest available EQ snapshot across EasyEffects IPC, preset JSON, and DB."""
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
    base_dir = ee["output_presets_dir"] if section_name == "output" else ee["input_presets_dir"]
    cand = os.path.join(base_dir, f"{active_preset}.json") if active_preset else ""
    best_json = cand if (cand and os.path.exists(cand)) else default_json
    parsed_json = parse_ee_preset_json(best_json, section_name) if os.path.exists(best_json) else None
    parsed_db = parse_ee_equalizerrc(sec_prefix)
    if parsed_json and parsed_db:
        if parsed_db.get("mtime", 0) >= parsed_json.get("mtime", 0) and parsed_db.get("param_bands"):
            return parsed_db
        return parsed_json if parsed_json.get("param_bands") else (parsed_db if parsed_db.get("param_bands") else None)
    return parsed_json if (parsed_json and parsed_json.get("param_bands")) else (parsed_db if (parsed_db and parsed_db.get("param_bands")) else None)


def _apply_ee7_gsettings_binding(hw_sink, hw_src):
    try:
        schemas = subprocess.check_output(["gsettings", "list-schemas"], stderr=subprocess.DEVNULL, text=True, timeout=1.5)
        if "com.github.wwmm.easyeffects.streamoutputs" in schemas:
            subprocess.run(["gsettings", "set", "com.github.wwmm.easyeffects.streamoutputs", "output-device", hw_sink], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
            subprocess.run(["gsettings", "set", "com.github.wwmm.easyeffects.streamoutputs", "use-default-output-device", "false"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
        if hw_src and "com.github.wwmm.easyeffects.streaminputs" in schemas:
            subprocess.run(["gsettings", "set", "com.github.wwmm.easyeffects.streaminputs", "input-device", hw_src], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
            subprocess.run(["gsettings", "set", "com.github.wwmm.easyeffects.streaminputs", "use-default-input-device", "false"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
    except Exception:
        pass
    ensure_easyeffects_running()


def _restart_ee_with_binding(ee_cfg, txt, hw_sink, hw_src, running, need_restart):
    if running and need_restart:
        try:
            run_ee_cmd(["-q"], timeout=2)
        except Exception:
            pass
        for _ in range(20):
            if not is_easyeffects_process_running():
                break
            time.sleep(0.1)
    if txt is not None:
        try:
            new_txt = _upsert_ini_key(txt, "StreamOutputs", "outputDevice", hw_sink)
            new_txt = _upsert_ini_key(new_txt, "StreamOutputs", "useDefaultOutputDevice", "false")
            if hw_src:
                new_txt = _upsert_ini_key(new_txt, "StreamInputs", "inputDevice", hw_src)
            if new_txt != txt:
                atomic_write_text(ee_cfg, new_txt)
        except Exception:
            pass
    ensure_easyeffects_running()
    for _ in range(20):
        if "easyeffects_sink" in subprocess.run(["pactl", "list", "sinks", "short"], capture_output=True, text=True, timeout=3).stdout:
            break
        time.sleep(0.1)
    time.sleep(0.3)


def ensure_easyeffects_device_binding(hw_sink, hw_src=None, on_restarted=None):
    """Ensure EasyEffects targets the active Razer sink/source without needless restarts."""
    ee = get_ee_env()
    if not hw_sink or not ee["available"]:
        return False
    ee_cfg = ee["db_rc"]
    if not os.path.exists(ee_cfg) and ee["backend"] == "native" and ee.get("major_version") == 7 and shutil.which("gsettings"):
        _apply_ee7_gsettings_binding(hw_sink, hw_src)
        return True
    txt = read_text_safe(ee_cfg, "")
    vals = dict(line.split("=", 1) for line in txt.splitlines() if line.startswith(("outputDevice=", "inputDevice=")))
    stale_out = bool(vals.get("outputDevice", "").strip() and vals.get("outputDevice", "").strip() != hw_sink)
    stale_in = bool(hw_src and vals.get("inputDevice", "").strip() and vals.get("inputDevice", "").strip() != hw_src)
    running, pipe_dead = is_easyeffects_process_running(), not is_easyeffects_pipeline_alive()
    if not (stale_out or stale_in or pipe_dead or not running):
        return False
    _restart_ee_with_binding(ee_cfg, txt, hw_sink, hw_src, running, stale_out or stale_in or pipe_dead)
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
