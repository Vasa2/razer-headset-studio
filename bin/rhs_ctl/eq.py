"""Output DSP (Bass Boost, Voice Clarity, Limiter, EQ), biquad math, and AutoEQ parser."""

import json
import math
import os
import re
import shutil
import subprocess
import sys

from .constants import (
    DEFAULT_PROFILES,
    DEFAULT_SW_PROFILES,
    TARGET_FREQS,
    get_software_profile_bands,
    get_software_profile_parametric,
    get_software_profile_preamp,
    is_factory_preset,
    is_factory_software_preset,
)
from .devices import detect_blackshark_device
from .easyeffects import (
    ee_load_preset,
    ensure_easyeffects_running,
    get_ee_env,
    get_freshest_ee_eq,
    make_eq_channel_bands,
    make_limiter_preset,
)
from .hid import raw_write_hardware_bands
from .storage import (
    atomic_write_json,
    file_lock,
    get_active_preset_name,
    load_bass_boost,
    load_eq_mode,
    load_profiles,
    load_software_profiles,
    load_sound_normalization,
    load_user_profiles,
    load_user_software_profiles,
    load_voice_clarity,
    remove_from_dms_preset_list,
    save_bass_boost,
    save_eq_mode,
    save_sound_normalization,
    save_user_profiles,
    save_user_software_profiles,
    save_voice_clarity,
    set_active_preset_name,
    update_dms_preset_list,
)

_EMOJI_STRIP_RE = re.compile(r"[\U00010000-\U0010ffff]|[\u2600-\u27bf]")


def has_file_dialog_tool():
    if shutil.which("zenity") or shutil.which("kdialog"):
        return True
    try:
        import importlib.util

        return importlib.util.find_spec("PySide6.QtWidgets") is not None
    except Exception:
        return False


def pick_files_dialog(title, filter_desc):
    """Return (paths, tool_available) via PySide6, Zenity, or Kdialog."""
    if not has_file_dialog_tool():
        return [], False

    try:
        from PySide6.QtWidgets import QApplication, QFileDialog

        app = QApplication.instance() or QApplication(["rhs-ctl"])
        selected, _ = QFileDialog.getOpenFileNames(
            None,
            title,
            os.path.expanduser("~"),
            "EQ Profiles (*.txt *.csv *.json *.conf);;All Files (*)",
        )
        return (list(selected) if selected else []), True
    except Exception:
        pass

    zenity_bin = shutil.which("zenity")
    if zenity_bin:
        try:
            res = subprocess.run(
                [
                    zenity_bin,
                    "--file-selection",
                    "--multiple",
                    "--separator=|",
                    f"--title={title}",
                    f"--file-filter={filter_desc} | *.txt *.csv *.json *.conf",
                ],
                capture_output=True,
                text=True,
            )
            if res.returncode == 0 and res.stdout.strip():
                return [f for f in res.stdout.strip().split("|") if f], True
            return [], True
        except Exception:
            pass

    kdialog_bin = shutil.which("kdialog")
    if kdialog_bin:
        try:
            res = subprocess.run(
                [
                    kdialog_bin,
                    "--getopenfilename",
                    "--multiple",
                    "--separate-output",
                    os.path.expanduser("~"),
                    "*.txt *.csv *.json *.conf | EQ Profiles",
                ],
                capture_output=True,
                text=True,
            )
            if res.returncode == 0 and res.stdout.strip():
                return [line.strip() for line in res.stdout.splitlines() if line.strip()], True
            return [], True
        except Exception:
            pass
    return [], False


def eval_parametric_filter_db(pb, freq_hz):
    """Evaluate continuous RLC biquad frequency response in dB for one parametric filter."""
    if pb.get("mute", False) or freq_hz <= 0.0:
        return 0.0
    f0 = max(1.0, float(pb.get("frequency", 1000.0)))
    g = float(pb.get("gain", 0.0))
    q = max(0.1, float(pb.get("q", 1.41)))
    t = pb.get("type", "Bell")

    if g == 0.0 and t not in ("Low-pass", "High-pass", "Notch"):
        return 0.0

    r = freq_hz / f0
    if t == "Bell":
        a = 10.0 ** (g / 40.0)
        w = r - (1.0 / r)
        num = w * w + (a / q) ** 2
        den = w * w + (1.0 / (a * q)) ** 2
        return 10.0 * math.log10(max(1e-12, num / den))
    if t == "Low-shelf":
        a = 10.0 ** (g / 40.0)
        mid = (r * math.sqrt(a) / q) ** 2
        num = (a - r * r) ** 2 + mid
        den = (1.0 - a * r * r) ** 2 + mid
        return 10.0 * math.log10(max(1e-12, (a * a) * num / den))
    if t == "High-shelf":
        a = 10.0 ** (g / 40.0)
        inv_r = 1.0 / r
        mid = (inv_r * math.sqrt(a) / q) ** 2
        num = (a - inv_r * inv_r) ** 2 + mid
        den = (1.0 - a * inv_r * inv_r) ** 2 + mid
        return 10.0 * math.log10(max(1e-12, (a * a) * num / den))
    if t == "Low-pass":
        w4 = r ** 4
        return -10.0 * math.log10(1.0 + w4)
    if t == "High-pass":
        w4 = (1.0 / r) ** 4
        return -10.0 * math.log10(1.0 + w4)
    if t == "Notch":
        w = r - (1.0 / r)
        num = w * w
        den = w * w + (1.0 / q) ** 2
        return 10.0 * math.log10(max(1e-4, num / den))
    return 0.0


def calc_10_bands_from_param(param_bands, target_freqs, min_val=-15.0, max_val=15.0, integer_output=False):
    """Evaluate parametric biquad filters across canonical band frequencies."""
    is_direct = len(param_bands) == len(target_freqs) and all(
        abs(float(param_bands[i].get("frequency", 0.0)) - target_freqs[i]) <= 2.0
        and not param_bands[i].get("mute", False)
        and param_bands[i].get("type", "Bell") == "Bell"
        for i in range(len(target_freqs))
    )
    if is_direct:
        vals = [max(min_val, min(max_val, float(b.get("gain", 0.0)))) for b in param_bands]
    else:
        vals = []
        for f in target_freqs:
            tot = sum(eval_parametric_filter_db(pb, f) for pb in param_bands)
            vals.append(max(min_val, min(max_val, tot)))

    if integer_output:
        return [int(round(v)) for v in vals]
    return [round(v, 1) for v in vals]


def _clamp_eq_list(values, db_min, db_max, integer_output):
    res = []
    for raw in values:
        clamped = max(db_min, min(db_max, float(raw)))
        res.append(int(round(clamped)) if integer_output else round(clamped, 1))
    return res


def _interp_graphic_eq(freq_map, target_freqs, db_min, db_max, integer_output):
    sorted_freqs = sorted(freq_map.keys())
    vals = []
    for tf in target_freqs:
        if tf in freq_map:
            g = freq_map[tf]
        elif tf <= sorted_freqs[0]:
            g = freq_map[sorted_freqs[0]]
        elif tf >= sorted_freqs[-1]:
            g = freq_map[sorted_freqs[-1]]
        else:
            hi_idx = next(idx for idx, f in enumerate(sorted_freqs) if f >= tf)
            f0, f1 = sorted_freqs[hi_idx - 1], sorted_freqs[hi_idx]
            g0, g1 = freq_map[f0], freq_map[f1]
            t = (math.log10(tf) - math.log10(f0)) / max(1e-9, math.log10(f1) - math.log10(f0))
            g = g0 + t * (g1 - g0)
        vals.append(g)
    return _clamp_eq_list(vals, db_min, db_max, integer_output)


def parse_eq_profile(
    text,
    target_freqs=TARGET_FREQS,
    db_min=-9.0,
    db_max=6.0,
    integer_output=True,
    allow_raw_fallback=True,
):
    """Unified AutoEQ/EasyEffects/GraphicEQ/ParametricEQ/CSV/JSON parser returning {bands, preamp, parametric_bands}."""
    stripped = text.strip()
    empty_bands = [0 if integer_output else 0.0] * len(target_freqs)
    preamp = 0.0

    m_pre = re.search(r"Preamp:\s*([+-]?\d+(?:\.\d+)?)\s*dB", stripped, re.I)
    if m_pre:
        preamp = float(m_pre.group(1))

    # 1. JSON (array, RHS profile, or EasyEffects preset section)
    if stripped.startswith("{") or stripped.startswith("["):
        try:
            data = json.loads(stripped)
            if isinstance(data, list) and len(data) == len(target_freqs):
                return {
                    "bands": _clamp_eq_list(data, db_min, db_max, integer_output),
                    "preamp": 0.0,
                    "parametric_bands": [],
                }
            if isinstance(data, dict):
                if "output" in data and isinstance(data["output"], dict) and "equalizer" in data["output"]:
                    data = data["output"]["equalizer"]
                elif "input" in data and isinstance(data["input"], dict) and "equalizer" in data["input"]:
                    data = data["input"]["equalizer"]

                p_amp = float(data.get("preamp", data.get("input-gain", 0.0)))
                p_bands = data.get("parametric_bands", data.get("parametricBands", [])) or []
                bands_list = data.get("bands", [])
                if isinstance(bands_list, list) and len(bands_list) >= len(target_freqs):
                    return {
                        "bands": _clamp_eq_list(bands_list[: len(target_freqs)], db_min, db_max, integer_output),
                        "preamp": round(p_amp, 1),
                        "parametric_bands": p_bands,
                    }
                left = data.get("left") or data.get("right")
                if isinstance(left, dict) and left:
                    ee_param = []
                    for k in sorted(
                        left.keys(),
                        key=lambda x: int(x.replace("band", "")) if x.replace("band", "").isdigit() else 0,
                    ):
                        b = left[k]
                        ee_param.append({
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
                        "bands": calc_10_bands_from_param(ee_param, target_freqs, db_min, db_max, integer_output),
                        "preamp": round(p_amp, 1),
                        "parametric_bands": ee_param,
                    }
        except Exception:
            pass

    # 2. EqualizerAPO GraphicEQ
    if "GraphicEQ:" in stripped:
        content = stripped.split("GraphicEQ:", 1)[1].strip()
        freq_map = {}
        for pair in content.split(";"):
            parts = pair.strip().split()
            if len(parts) >= 2:
                try:
                    freq_map[float(parts[0])] = float(parts[1])
                except ValueError:
                    pass
        if freq_map:
            return {
                "bands": _interp_graphic_eq(freq_map, target_freqs, db_min, db_max, integer_output),
                "preamp": round(preamp, 1),
                "parametric_bands": [],
            }

    # 3. ParametricEQ (EqualizerAPO Filter lines)
    if "Filter" in stripped and ("Fc" in stripped or "Gain" in stripped):
        type_map = {
            "PK": "Bell",
            "LSC": "Low-shelf",
            "HSC": "High-shelf",
            "LP": "Low-pass",
            "LPQ": "Low-pass",
            "HP": "High-pass",
            "HPQ": "High-pass",
            "NO": "Notch",
        }
        parametric_bands = []
        filter_re = re.compile(
            r"(PK|LSC|HSC|LPQ?|HPQ?|NO)\s+Fc\s+(\d+(?:\.\d+)?)\s*Hz"
            r"(?:\s+Gain\s+([+-]?\d+(?:\.\d+)?)\s*dB)?(?:\s+Q\s+(\d+(?:\.\d+)?))?",
            re.I,
        )
        for line in stripped.splitlines():
            m = filter_re.search(line)
            if not m:
                continue
            ftype = m.group(1).upper()
            fc = float(m.group(2))
            gain = float(m.group(3) or 0.0)
            q = float(m.group(4) or 1.41)
            parametric_bands.append({
                "frequency": round(fc, 1),
                "gain": round(gain, 1),
                "q": round(q, 2),
                "type": type_map.get(ftype, "Bell"),
                "mode": "RLC (BT)",
                "slope": "x1",
                "mute": False,
                "solo": False,
            })
        if parametric_bands:
            return {
                "bands": calc_10_bands_from_param(
                    parametric_bands, target_freqs, db_min, db_max, integer_output
                ),
                "preamp": round(preamp, 1),
                "parametric_bands": parametric_bands,
            }

    # 4. Fixed-band Markdown / CSV table
    table_map = {}
    for line in stripped.splitlines():
        parts = [p.strip() for p in line.replace("|", " ").replace(",", " ").split() if p.strip()]
        if len(parts) < 2:
            continue
        for idx, p in enumerate(parts):
            try:
                f = float(p)
            except ValueError:
                continue
            closest_target = min(target_freqs, key=lambda tf: abs(tf - f))
            if abs(closest_target - f) <= f * 0.15:
                for candidate in reversed(parts[idx + 1 :]):
                    try:
                        table_map[closest_target] = float(candidate)
                        break
                    except ValueError:
                        pass
    if table_map:
        return {
            "bands": _interp_graphic_eq(table_map, target_freqs, db_min, db_max, integer_output),
            "preamp": round(preamp, 1),
            "parametric_bands": [],
        }

    # 5. Raw space/comma-separated numbers
    if allow_raw_fallback:
        raw_nums = re.findall(r"[+-]?\d+(?:\.\d+)?", stripped)
        if len(raw_nums) >= len(target_freqs):
            return {
                "bands": _clamp_eq_list(raw_nums[: len(target_freqs)], db_min, db_max, integer_output),
                "preamp": round(preamp, 1),
                "parametric_bands": [],
            }

    return {"bands": empty_bands, "preamp": round(preamp, 1), "parametric_bands": []}


def parse_eq_content(text):
    return parse_eq_profile(text, TARGET_FREQS, -9.0, 6.0, integer_output=True)["bands"]


def parse_software_eq_content(text):
    return parse_eq_profile(text, TARGET_FREQS, -15.0, 15.0, integer_output=False)


def _split_bands_args(bands_args):
    if len(bands_args) == 1 and (isinstance(bands_args[0], list) or "," in str(bands_args[0]) or " " in str(bands_args[0])):
        if isinstance(bands_args[0], list):
            return bands_args[0]
        return str(bands_args[0]).replace(",", " ").split()
    return bands_args


def apply_output_dsp():
    ee = get_ee_env()
    os.makedirs(ee["output_presets_dir"], exist_ok=True)
    bb = load_bass_boost()
    vc = load_voice_clarity()
    sn = load_sound_normalization()
    dev_info = detect_blackshark_device()
    caps = dev_info.get("capabilities", {})
    eq_mode_info = load_eq_mode()
    eq_mode = eq_mode_info.get("mode", "hardware") if caps.get("hw_eq", False) else "software"

    plugins_order = []
    preset_data = {"blocklist": []}

    # Tuned for 50mm headset drivers: isolate <85 Hz sub-bass so vocals stay clear.
    if bb.get("enabled", False):
        lvl = max(1.0, min(15.0, float(bb.get("level", 4))))
        preset_data["bass_enhancer"] = {
            "amount": round(lvl, 1),
            "blend": 3.5,
            "bypass": False,
            "floor": 12.0,
            "floor-active": True,
            "harmonics": 6.5,
            "input-gain": 0.0,
            "output-gain": 0.0,
            "scope": 85.0,
            "listen": False,
        }
        plugins_order.append("bass_enhancer")

    vc_gains = [0.0] * 10
    if vc.get("enabled", False):
        vc_lvl = max(1.0, min(15.0, float(vc.get("level", 4))))
        vc_gains[5] = round(vc_lvl * 0.55, 1)
        vc_gains[6] = round(vc_lvl * 1.0, 1)
        vc_gains[7] = round(vc_lvl * 0.50, 1)

    if eq_mode == "software":
        sw_profiles = load_software_profiles()
        sw_name = eq_mode_info.get("software_preset", "AutoEQ (Harman Studio)")
        prof_entry = sw_profiles.get(sw_name, DEFAULT_SW_PROFILES.get("AutoEQ (Harman Studio)", [0.0] * 10))
        base_gains = get_software_profile_bands(prof_entry)
        effective_gains = [round(base_gains[i] + vc_gains[i], 1) for i in range(10)]
        preamp_val = get_software_profile_preamp(prof_entry)
        param_bands = get_software_profile_parametric(prof_entry)

        if param_bands:
            left_ch = {}
            for pb in param_bands:
                if pb.get("mute", False):
                    continue
                left_ch[f"band{len(left_ch)}"] = {
                    "frequency": float(pb.get("frequency", 1000.0)),
                    "gain": float(pb.get("gain", 0.0)),
                    "mode": pb.get("mode", "RLC (BT)"),
                    "mute": False,
                    "q": float(pb.get("q", 1.41)),
                    "slope": pb.get("slope", "x1"),
                    "solo": bool(pb.get("solo", False)),
                    "type": pb.get("type", "Bell"),
                }
            if vc.get("enabled", False):
                for f_hz, g_db in ((1000.0, vc_gains[5]), (2000.0, vc_gains[6]), (4000.0, vc_gains[7])):
                    if g_db != 0.0:
                        left_ch[f"band{len(left_ch)}"] = {
                            "frequency": f_hz,
                            "gain": float(g_db),
                            "mode": "RLC (BT)",
                            "mute": False,
                            "q": 1.6,
                            "slope": "x1",
                            "solo": False,
                            "type": "Bell",
                        }
            preset_data["equalizer"] = {
                "bypass": False,
                "input-gain": round(preamp_val, 1),
                "output-gain": 0.0,
                "mode": "IIR",
                "num-bands": len(left_ch),
                "left": left_ch,
                "right": dict(left_ch),
            }
        else:
            preset_data["equalizer"] = {
                "bypass": False,
                "input-gain": round(preamp_val, 1),
                "output-gain": 0.0,
                "mode": "IIR",
                "num-bands": 10,
                "left": make_eq_channel_bands(effective_gains),
                "right": make_eq_channel_bands(effective_gains),
            }
        plugins_order.append("equalizer")
    elif vc.get("enabled", False):
        preset_data["equalizer"] = {
            "bypass": False,
            "input-gain": 0.0,
            "output-gain": 0.0,
            "mode": "IIR",
            "num-bands": 10,
            "left": make_eq_channel_bands(vc_gains),
            "right": make_eq_channel_bands(vc_gains),
        }
        plugins_order.append("equalizer")

    if sn.get("enabled", False):
        sn_lvl = float(sn.get("level", 8))
        target_db = max(-22.0, min(-8.0, -23.0 + sn_lvl))
        preset_data["autogain"] = {
            "bypass": False,
            "input-gain": 0.0,
            "maximum-history": 10.0,
            "output-gain": 0.0,
            "reference": "Geometric Mean",
            "silence-threshold": -60.0,
            "target": round(target_db, 1),
            "window": 3.0,
        }
        plugins_order.append("autogain")

    preset_data["limiter"] = make_limiter_preset(threshold=-0.5, attack=5.0, release=10.0, oversampling="Half x2/24 bit")
    plugins_order.append("limiter")
    preset_data["plugins_order"] = plugins_order

    out_file = ee["output_preset_file"]
    with file_lock(out_file):
        atomic_write_json(out_file, {"output": preset_data}, ensure_ascii=False)

    ensure_easyeffects_running()
    ee_load_preset("output", "BlackSharkOutput")


def cmd_eq_mode(fd, target_mode=None):
    dev_info = detect_blackshark_device()
    caps = dev_info.get("capabilities", {})
    mode_info = load_eq_mode()
    if target_mode is None or not str(target_mode).strip():
        print(mode_info.get("mode", "hardware") if caps.get("hw_eq", False) else "software")
        return

    m = str(target_mode).lower().strip()
    if m in ("soft", "software", "sw", "studio", "ee", "easyeffects"):
        new_mode = "software"
    elif m in ("hard", "hardware", "hw", "chip", "dsp"):
        new_mode = "hardware"
    elif m in ("toggle", "switch"):
        new_mode = "software" if mode_info.get("mode", "hardware") == "hardware" else "hardware"
    else:
        print(f"Error: Unknown mode '{target_mode}'. Use 'hardware' or 'software'.")
        sys.exit(1)

    if new_mode == "hardware" and not caps.get("hw_eq", False):
        print(f"Notice: Hardware chip EQ is not supported by {dev_info.get('name', 'this headset')}; staying in software mode.")
        new_mode = "software"

    mode_info["mode"] = new_mode
    save_eq_mode(mode_info)

    if new_mode == "software":
        if fd:
            raw_write_hardware_bands(fd, [0] * 10)
        apply_output_dsp()
        sw_p = mode_info.get("software_preset", "AutoEQ (Harman Studio)")
        print(f"OK: Switched EQ mode to SOFTWARE. Headset DSP chip reset to Flat (0 dB); EasyEffects studio EQ active ('{sw_p}').")
    else:
        apply_output_dsp()
        hw_name = get_active_preset_name() or "AutoEQ (Harman)"
        if fd:
            cmd_eq_preset(fd, hw_name)
        print(f"OK: Switched EQ mode to HARDWARE. Headset DSP chip active ('{hw_name}'); EasyEffects EQ bypassed.")


def cmd_software_eq_preset(name):
    clean = str(name).strip()
    profiles = load_software_profiles()
    match = next((k for k in profiles if k.lower().strip() == clean.lower().strip()), None)
    if not match:
        print(f"Error: Unknown software preset '{name}'. Available: {list(profiles.keys())}")
        sys.exit(1)

    mode_info = load_eq_mode()
    mode_info["software_preset"] = match
    save_eq_mode(mode_info)
    if mode_info.get("mode") == "software":
        apply_output_dsp()
    print(f"OK: Activated Software EQ preset '{match}': {profiles[match]} dB")


def cmd_software_eq_custom(bands_args):
    raw = _split_bands_args(bands_args)
    if len(raw) != 10:
        print("Error: Expected 10 band values.")
        sys.exit(1)

    bands = [round(max(-15.0, min(15.0, float(v))), 1) for v in raw]
    mode_info = load_eq_mode()
    cur_name = mode_info.get("software_preset", "Custom")
    user_p = load_user_software_profiles()
    user_p[cur_name] = bands
    save_user_software_profiles(user_p)
    if mode_info.get("mode") == "software":
        apply_output_dsp()
    print(f"OK: Software EQ custom bands applied to '{cur_name}': {bands} dB", file=sys.stderr)


def cmd_software_eq_save(name, bands_args):
    clean_name = str(name).strip()
    if not clean_name:
        print("Error: Profile name cannot be empty.", file=sys.stderr)
        sys.exit(1)

    combined = " ".join(bands_args) if isinstance(bands_args, list) else str(bands_args)
    user_p = load_user_software_profiles()

    if combined.strip().startswith("{"):
        try:
            payload = json.loads(combined.strip())
            if isinstance(payload, dict):
                p_bands = payload.get("parametric_bands", payload.get("parametricBands", [])) or []
                g_bands = payload.get("bands")
                preamp = float(payload.get("preamp", 0.0))
                if not (isinstance(g_bands, list) and len(g_bands) == 10) and p_bands:
                    g_bands = calc_10_bands_from_param(p_bands, TARGET_FREQS, -15.0, 15.0)
                if not isinstance(g_bands, list) or len(g_bands) != 10:
                    g_bands = [0.0] * 10
                clean_payload = {
                    "preamp": round(preamp, 1),
                    "bands": [round(max(-15.0, min(15.0, float(v))), 1) for v in g_bands],
                    "parametric_bands": p_bands,
                }
                user_p[clean_name] = clean_payload
                save_user_software_profiles(user_p)
                update_dms_preset_list(
                    "softwarePresetConfig",
                    [{"name": clean_name, **clean_payload}],
                    is_factory_software_preset,
                    include_preamp=True,
                )
                mode_info = load_eq_mode()
                mode_info["software_preset"] = clean_name
                save_eq_mode(mode_info)
                if mode_info.get("mode") == "software":
                    apply_output_dsp()
                print(f"OK: Saved Software EQ parametric profile '{clean_name}'", file=sys.stderr)
                return
        except Exception as exc:
            print(f"Notice: JSON parse failed, treating as numbers: {exc}", file=sys.stderr)

    raw = _split_bands_args(bands_args)
    if len(raw) != 10:
        print("Error: Expected 10 band values or JSON payload.", file=sys.stderr)
        sys.exit(1)

    bands = [round(max(-15.0, min(15.0, float(v))), 1) for v in raw]
    user_p[clean_name] = bands
    save_user_software_profiles(user_p)
    update_dms_preset_list(
        "softwarePresetConfig",
        [{"name": clean_name, "bands": bands, "preamp": 0.0}],
        is_factory_software_preset,
        include_preamp=True,
    )

    mode_info = load_eq_mode()
    mode_info["software_preset"] = clean_name
    save_eq_mode(mode_info)
    if mode_info.get("mode") == "software":
        apply_output_dsp()
    print(f"OK: Saved Software EQ profile '{clean_name}': {bands} dB", file=sys.stderr)


def cmd_software_eq_delete(name):
    clean = str(name).strip()
    if is_factory_software_preset(clean):
        print(f"Error: Cannot delete builtin software preset '{clean}'.")
        sys.exit(1)
    user_p = load_user_software_profiles()
    match = next((k for k in user_p if k.lower().strip() == clean.lower().strip()), None)
    if match:
        del user_p[match]
        save_user_software_profiles(user_p)
        remove_from_dms_preset_list("softwarePresetConfig", match, is_factory_software_preset)
        print(f"OK: Deleted Software EQ profile '{match}'")
        mode_info = load_eq_mode()
        if mode_info.get("software_preset") == match:
            mode_info["software_preset"] = "AutoEQ (Harman Studio)"
            save_eq_mode(mode_info)
            if mode_info.get("mode") == "software":
                apply_output_dsp()
    else:
        print(f"Error: Profile '{name}' not found.")
        sys.exit(1)


def cmd_software_eq_reset(name):
    clean = str(name).strip()
    user_p = load_user_software_profiles()
    match = next((k for k in user_p if k.lower().strip() == clean.lower().strip()), None)
    if match:
        del user_p[match]
        save_user_software_profiles(user_p)
        print(f"OK: Reset custom override for software preset '{match}'")
    mode_info = load_eq_mode()
    mode_info["software_preset"] = clean
    save_eq_mode(mode_info)
    if mode_info.get("mode") == "software":
        apply_output_dsp()


def cmd_software_eq_profiles():
    print(json.dumps(load_software_profiles(), indent=2, ensure_ascii=False))


def cmd_software_eq_sync_from_ee(target_name=None):
    parsed = get_freshest_ee_eq("output")
    if not parsed or not parsed.get("param_bands"):
        print(json.dumps({
            "success": False,
            "error_code": "ee_output_eq_not_found",
            "error": "No output equalizer configuration found in EasyEffects",
        }))
        return
    try:
        preamp = float(parsed.get("preamp", 0.0))
        param_bands = parsed["param_bands"]
        src = parsed.get("source", "EasyEffects")
        ten_bands = calc_10_bands_from_param(param_bands, TARGET_FREQS, -15.0, 15.0)

        mode_info = load_eq_mode()
        clean_name = str(target_name).strip() if target_name else mode_info.get("software_preset", "AutoEQ (Harman Studio)")
        clean_name = _EMOJI_STRIP_RE.sub("", clean_name).strip()

        user_p = load_user_software_profiles()
        payload = {
            "preamp": round(preamp, 1),
            "bands": ten_bands,
            "parametric_bands": param_bands,
        }
        user_p[clean_name] = payload
        save_user_software_profiles(user_p)

        update_dms_preset_list(
            "softwarePresetConfig",
            [{"name": clean_name, **payload}],
            is_factory_software_preset,
            include_preamp=True,
        )

        mode_info["mode"] = "software"
        mode_info["software_preset"] = clean_name
        save_eq_mode(mode_info)
        apply_output_dsp()

        print(json.dumps({
            "success": True,
            "preset": clean_name,
            "preamp": round(preamp, 1),
            "bands": ten_bands,
            "parametric_bands": param_bands,
            "num_filters": len(param_bands),
            "source": src,
        }, ensure_ascii=False))
    except Exception as exc:
        print(json.dumps({"success": False, "error": str(exc)}))


def cmd_software_eq_import(file_paths):
    user_p = load_user_software_profiles()
    imported_items = []

    for path in file_paths:
        path = os.path.expanduser(path)
        if not os.path.exists(path):
            print(f"Warning: File not found: {path}", file=sys.stderr)
            continue
        base_name = os.path.splitext(os.path.basename(path))[0]
        prof_name = base_name.replace("_", " ").replace("-", " ").title()
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                content = f.read()
            parsed = parse_software_eq_content(content)
            bands = parsed["bands"]
            preamp = parsed["preamp"]
            parametric_bands = parsed["parametric_bands"]

            user_p[prof_name] = (
                {"bands": bands, "preamp": preamp, "parametric_bands": parametric_bands}
                if parametric_bands
                else bands
            )
            imported_items.append({
                "name": prof_name,
                "bands": bands,
                "preamp": preamp,
                "parametric_bands": parametric_bands,
                "file": os.path.basename(path),
            })
            print(
                f"OK: Imported Software EQ '{prof_name}': {len(parametric_bands) if parametric_bands else 10} bands, preamp: {preamp} dB",
                file=sys.stderr,
            )
        except Exception as exc:
            print(f"Error reading {path}: {exc}", file=sys.stderr)

    if imported_items:
        save_user_software_profiles(user_p)
        update_dms_preset_list("softwarePresetConfig", imported_items, is_factory_software_preset, include_preamp=True)
        mode_info = load_eq_mode()
        mode_info["software_preset"] = imported_items[-1]["name"]
        save_eq_mode(mode_info)
        if mode_info.get("mode") == "software":
            apply_output_dsp()
        print(json.dumps({"success": True, "imported": imported_items}))
    else:
        print(json.dumps({"success": False, "error_code": "no_valid_profiles", "error": "No valid profiles parsed"}))


def cmd_software_eq_import_dialog():
    file_paths, tool_ok = pick_files_dialog("Select AutoEQ profiles for Studio EQ", "EQ Profiles")
    if file_paths:
        cmd_software_eq_import(file_paths)
    elif not tool_ok:
        print(json.dumps({
            "success": False,
            "error_code": "no_file_dialog_tool",
            "error": "No file picker found (install zenity, kdialog, or pyside6)",
        }))
    else:
        print(json.dumps({"success": False, "cancelled": True}))


def cmd_eq_preset(fd, preset):
    dev_info = detect_blackshark_device()
    if not dev_info.get("capabilities", {}).get("hw_eq", False):
        print(f"Notice: Hardware EQ is not supported by {dev_info.get('name', 'this headset')}; use Studio 64-bit EQ.")
        return
    p = preset.strip()
    p_lower = p.lower()

    mode_info = load_eq_mode()
    switched = mode_info.get("mode") != "hardware"
    mode_info["mode"] = "hardware"
    mode_info["hardware_preset"] = p
    save_eq_mode(mode_info)
    if switched:
        apply_output_dsp()

    rom_map = {"flat": 0x00, "flat (0 db)": 0x00, "flat (0db)": 0x00, "game": 0x07, "music": 0x08, "movie": 0x09}
    bb = load_bass_boost()
    vc = load_voice_clarity()
    user_p = load_user_profiles()
    has_user_override = any(k.lower().strip() == p_lower for k in user_p)
    has_enhancements = bb.get("enabled", False) or vc.get("enabled", False)

    if p_lower in rom_map and not has_user_override and not has_enhancements:
        from .hid import send_command

        pid = rom_map[p_lower]
        send_command(fd, 0x93, [pid])
        send_command(fd, 0x9E, [0x01])
        send_command(fd, 0x9D, [0x00])
        set_active_preset_name(p)
        print(f"OK: Switched hardware ROM EQ to {p.upper()} (ID: {hex(pid)})")
        return

    profiles = load_profiles()
    target_profile = None
    target_name = None
    for name, bands in profiles.items():
        if name.lower().strip() == p_lower:
            target_profile, target_name = list(bands), name
            break
        if p_lower in ("autoeq", "autoeq (harman)", "autoeq (harman) 🎯") and name == "AutoEQ (Harman)":
            target_profile, target_name = list(bands), name
            break
        if p_lower in ("fps", "fps (footsteps)", "fps (шаги)") and name == "FPS (Footsteps)":
            target_profile, target_name = list(bands), name
            break
        if p_lower in ("flat", "flat (0 db)", "flat (0db)") and name == "Flat (0 dB)":
            target_profile, target_name = list(bands), name
            break

    if target_profile:
        cmd_eq_custom(fd, target_profile)
        set_active_preset_name(target_name)
        print(f"OK: Activated EQ profile '{target_name}': {target_profile} dB")
    else:
        print(f"Error: Unknown preset or profile '{preset}'. Available: {list(rom_map.keys()) + list(profiles.keys())}")
        sys.exit(1)


def cmd_eq_reset(fd, name):
    user_p = load_user_profiles()
    key_to_del = next((k for k in user_p if k.lower().strip() == name.lower().strip()), None)
    if key_to_del:
        del user_p[key_to_del]
        save_user_profiles(user_p)
        print(f"OK: Cleared custom override for '{key_to_del}'")
    cmd_eq_preset(fd, name)


def cmd_eq_custom(fd, bands_args):
    dev_info = detect_blackshark_device()
    if not dev_info.get("capabilities", {}).get("hw_eq", False):
        print(f"Notice: Hardware custom EQ is not supported by {dev_info.get('name', 'this headset')}; use software-eq-custom.")
        return
    raw = _split_bands_args(bands_args)
    if len(raw) != 10:
        print("Error: Expected 10 band values (in dB, -9 to +6).")
        sys.exit(1)

    bands = [max(-9, min(6, int(round(float(v))))) for v in raw]
    mode_info = load_eq_mode()
    if mode_info.get("mode") != "hardware":
        mode_info["mode"] = "hardware"
        save_eq_mode(mode_info)
        apply_output_dsp()

    raw_write_hardware_bands(fd, bands)
    print(f"OK: Hardware 10-band custom EQ written: {bands} dB", file=sys.stderr)


def cmd_eq_save(fd, name, bands_args):
    raw = _split_bands_args(bands_args)
    if len(raw) != 10:
        print("Error: Expected 10 band values.", file=sys.stderr)
        sys.exit(1)

    bands = [max(-9, min(6, int(round(float(v))))) for v in raw]
    name_clean = name.strip()
    user_p = load_user_profiles()
    match_key = next((k for k in user_p if k.lower().strip() == name_clean.lower()), None)
    user_p[match_key or name_clean] = bands

    save_user_profiles(user_p)
    set_active_preset_name(name_clean)
    if fd:
        cmd_eq_custom(fd, bands)
    print(f"OK: Saved EQ profile '{name_clean}': {bands} dB", file=sys.stderr)


def cmd_eq_delete(name):
    clean_name = name.strip()
    if is_factory_preset(clean_name):
        print(f"Notice: '{clean_name}' is a factory preset and cannot be deleted. Cleaned from custom list if duplicate.", file=sys.stderr)
        remove_from_dms_preset_list("presetConfig", clean_name, is_factory_preset)
        return

    user_p = load_user_profiles()
    key_to_del = next((k for k in user_p if k.lower().strip() == clean_name.lower()), None)
    if key_to_del:
        del user_p[key_to_del]
        save_user_profiles(user_p)
        remove_from_dms_preset_list("presetConfig", key_to_del, is_factory_preset)
        print(f"OK: Deleted profile '{key_to_del}'")
    else:
        remove_from_dms_preset_list("presetConfig", clean_name, is_factory_preset)
        print(f"OK: Profile '{clean_name}' removed")


def cmd_eq_import(fd, file_paths):
    user_p = load_user_profiles()
    imported = []

    for path in file_paths:
        if not os.path.exists(path):
            print(f"Warning: File '{path}' does not exist", file=sys.stderr)
            continue
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                content = f.read()
            bands = parse_eq_content(content)
            base_name = os.path.splitext(os.path.basename(path))[0].strip() or os.path.basename(path).strip() or "Imported EQ"

            all_known_lower = {k.lower().strip(): k for k in {**DEFAULT_PROFILES, **user_p}}
            for imp in imported:
                all_known_lower[imp["name"].lower().strip()] = imp["name"]

            final_name = base_name
            counter = 2
            while final_name.lower().strip() in all_known_lower:
                final_name = f"{base_name} ({counter})"
                counter += 1

            user_p[final_name] = bands
            imported.append({"name": final_name, "bands": bands, "file": path})
            print(f"OK: Imported '{final_name}': {bands} dB", file=sys.stderr)
        except Exception as exc:
            print(f"Error importing '{path}': {exc}", file=sys.stderr)

    if imported:
        save_user_profiles(user_p)
        update_dms_preset_list("presetConfig", imported, is_factory_preset, include_preamp=False)
        last = imported[-1]
        set_active_preset_name(last["name"])
        if fd:
            cmd_eq_custom(fd, last["bands"])

    all_profiles = dict(DEFAULT_PROFILES)
    all_profiles.update(user_p)
    print(json.dumps({"success": True, "imported": imported, "profiles": list(all_profiles.keys())}))


def cmd_eq_import_dialog(fd):
    file_paths, tool_ok = pick_files_dialog("Select AutoEQ profiles", "EQ Profiles")
    if file_paths:
        cmd_eq_import(fd, file_paths)
    elif not tool_ok:
        print(json.dumps({
            "success": False,
            "error_code": "no_file_dialog_tool",
            "error": "No file picker found (install zenity, kdialog, or pyside6)",
        }))
    else:
        print(json.dumps({"success": False, "cancelled": True}))


def _parse_toggle_action(action):
    act = str(action).lower().strip()
    if act in ("on", "enable", "1", "true"):
        return True
    if act in ("off", "disable", "0", "false"):
        return False
    return None


def cmd_bass_boost(fd, action, level_str=None):
    state = load_bass_boost()
    toggled = _parse_toggle_action(action)
    if toggled is not None:
        state["enabled"] = toggled
    if level_str is not None:
        try:
            state["level"] = max(1, min(15, int(level_str)))
        except ValueError:
            pass
    save_bass_boost(state)
    apply_output_dsp()

    mode_info = load_eq_mode()
    if mode_info.get("mode", "hardware") == "hardware" and fd:
        active = get_active_preset_name() or "AutoEQ (Harman)"
        base_bands = list(load_profiles().get(active, [0] * 10))
        raw_write_hardware_bands(fd, [max(-9, min(6, int(round(float(v))))) for v in base_bands])
    print(f"OK: Bass Boost {'enabled (+' + str(state['level']) + ' dB)' if state['enabled'] else 'disabled'}")


def cmd_voice_clarity(fd, action, level_str=None):
    state = load_voice_clarity()
    toggled = _parse_toggle_action(action)
    if toggled is not None:
        state["enabled"] = toggled
    if level_str is not None:
        try:
            state["level"] = max(1, min(15, int(level_str)))
        except ValueError:
            pass
    save_voice_clarity(state)
    apply_output_dsp()

    mode_info = load_eq_mode()
    if mode_info.get("mode", "hardware") == "hardware" and fd:
        active = get_active_preset_name() or "AutoEQ (Harman)"
        base_bands = list(load_profiles().get(active, [0] * 10))
        raw_write_hardware_bands(fd, [max(-9, min(6, int(round(float(v))))) for v in base_bands])
    print(f"OK: Voice Clarity {'enabled (+' + str(state['level']) + ' dB)' if state['enabled'] else 'disabled'}")


def cmd_sound_normalization(action, level_str=None):
    from .storage import normalize_sound_norm_level

    state = load_sound_normalization()
    toggled = _parse_toggle_action(action)
    if toggled is not None:
        state["enabled"] = toggled
    if level_str is not None:
        state["level"] = normalize_sound_norm_level(level_str)
    save_sound_normalization(state)
    apply_output_dsp()
    print(f"OK: Sound Normalization {'enabled (+' + str(state['level']) + ' dB)' if state['enabled'] else 'disabled'}")
