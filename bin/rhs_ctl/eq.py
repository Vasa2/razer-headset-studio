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
    parse_toggle_action,
    split_bands_args,
)
from .devices import detect_blackshark_device
from .easyeffects import (
    ee_load_preset,
    ensure_easyeffects_running,
    extract_left_parametric_bands,
    get_ee_env,
    get_freshest_ee_eq,
    make_compressor_preset,
    make_crossfeed_preset,
    make_eq_band,
    make_eq_channel_bands,
    make_exciter_preset,
    make_limiter_preset,
)
from .hid import raw_write_hardware_bands
from .storage import (
    atomic_write_json,
    file_lock,
    get_active_preset_name,
    load_air_clarity,
    load_bass_boost,
    load_crossfeed,
    load_dsp_quality,
    load_eq_mode,
    load_pre_limiter_boost,
    load_profiles,
    load_software_profiles,
    load_sound_normalization,
    load_spatial_state,
    load_user_profiles,
    load_user_software_profiles,
    load_voice_clarity,
    remove_from_dms_preset_list,
    save_air_clarity,
    save_bass_boost,
    save_crossfeed,
    save_dsp_quality,
    save_eq_mode,
    save_pre_limiter_boost,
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


def _pick_via_pyside(title):
    from PySide6.QtWidgets import QApplication, QFileDialog
    QApplication.instance() or QApplication(["rhs-ctl"])
    selected, _ = QFileDialog.getOpenFileNames(None, title, os.path.expanduser("~"), "EQ Profiles (*.txt *.csv *.json *.conf);;All Files (*)")
    return (list(selected) if selected else []), True


def _pick_via_cli(cmd, sep=None):
    res = subprocess.run(cmd, capture_output=True, text=True)
    if res.returncode != 0 or not res.stdout.strip():
        return [], True
    parts = res.stdout.strip().split(sep) if sep else res.stdout.splitlines()
    return [p.strip() for p in parts if p.strip()], True


def pick_files_dialog(title, filter_desc):
    """Return (paths, tool_available) via PySide6, Zenity, or Kdialog."""
    if not has_file_dialog_tool():
        return [], False
    backends = [
        (True, lambda: _pick_via_pyside(title)),
        (shutil.which("zenity"), lambda: _pick_via_cli([shutil.which("zenity"), "--file-selection", "--multiple", "--separator=|", f"--title={title}", f"--file-filter={filter_desc} | *.txt *.csv *.json *.conf"], "|")),
        (shutil.which("kdialog"), lambda: _pick_via_cli([shutil.which("kdialog"), "--getopenfilename", "--multiple", "--separate-output", os.path.expanduser("~"), "*.txt *.csv *.json *.conf | EQ Profiles"])),
    ]
    for avail, fn in backends:
        if avail:
            try:
                return fn()
            except Exception:
                pass
    return [], False


def _shelf_db(ratio, a, q):
    mid = (ratio * math.sqrt(a) / q) ** 2
    r2 = ratio * ratio
    return 10.0 * math.log10(max(1e-12, (a * a) * ((a - r2) ** 2 + mid) / ((1.0 - a * r2) ** 2 + mid)))


def eval_parametric_filter_db(pb, freq_hz):
    """Evaluate continuous RLC biquad frequency response in dB for one parametric filter."""
    if pb.get("mute", False) or freq_hz <= 0.0:
        return 0.0
    f0, g, q, t = max(1.0, float(pb.get("frequency", 1000.0))), float(pb.get("gain", 0.0)), max(0.1, float(pb.get("q", 1.41))), pb.get("type", "Bell")
    if g == 0.0 and t not in ("Low-pass", "High-pass", "Notch"):
        return 0.0
    r = freq_hz / f0
    if t == "Bell":
        a, w = 10.0 ** (g / 40.0), r - (1.0 / r)
        return 10.0 * math.log10(max(1e-12, (w * w + (a / q) ** 2) / (w * w + (1.0 / (a * q)) ** 2)))
    if t == "Low-shelf":
        return _shelf_db(r, 10.0 ** (g / 40.0), q)
    if t == "High-shelf":
        return _shelf_db(1.0 / r, 10.0 ** (g / 40.0), q)
    if t == "Low-pass":
        return -10.0 * math.log10(1.0 + r ** 4)
    if t == "High-pass":
        return -10.0 * math.log10(1.0 + (1.0 / r) ** 4)
    if t == "Notch":
        w = r - (1.0 / r)
        return 10.0 * math.log10(max(1e-4, (w * w) / (w * w + (1.0 / q) ** 2)))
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
        v = float(raw)
        clamped = max(db_min, min(db_max, v if math.isfinite(v) else 0.0))
        res.append(int(round(clamped)) if integer_output else round(clamped, 1))
    return res


def _interp_graphic_eq(freq_map, target_freqs, db_min, db_max, integer_output):
    clean_map = {f: g for f, g in freq_map.items() if f > 0.0 and math.isfinite(f) and math.isfinite(g)}
    if not clean_map:
        return [0 if integer_output else 0.0] * len(target_freqs)
    sorted_freqs = sorted(clean_map.keys())
    vals = []
    for tf in target_freqs:
        if tf in clean_map:
            g = clean_map[tf]
        elif tf <= sorted_freqs[0]:
            g = clean_map[sorted_freqs[0]]
        elif tf >= sorted_freqs[-1]:
            g = clean_map[sorted_freqs[-1]]
        else:
            hi_idx = next(idx for idx, f in enumerate(sorted_freqs) if f >= tf)
            f0, f1 = sorted_freqs[hi_idx - 1], sorted_freqs[hi_idx]
            t = (math.log10(tf) - math.log10(f0)) / max(1e-9, math.log10(f1) - math.log10(f0))
            g = clean_map[f0] + t * (clean_map[f1] - clean_map[f0])
        vals.append(g)
    return _clamp_eq_list(vals, db_min, db_max, integer_output)


def _parse_json_eq(stripped, target_freqs, db_min, db_max, integer_output):
    if not (stripped.startswith("{") or stripped.startswith("[")):
        return None
    try:
        data = json.loads(stripped)
        if isinstance(data, list) and len(data) == len(target_freqs):
            return {"bands": _clamp_eq_list(data, db_min, db_max, integer_output), "preamp": 0.0, "parametric_bands": []}
        if isinstance(data, dict):
            for sec in ("output", "input"):
                if isinstance(data.get(sec), dict) and "equalizer" in data[sec]:
                    data = data[sec]["equalizer"]
                    break
            p_amp = round(float(data.get("preamp", data.get("input-gain", 0.0))), 1)
            p_bands = data.get("parametric_bands", data.get("parametricBands", [])) or []
            bands_list = data.get("bands", [])
            if isinstance(bands_list, list) and len(bands_list) >= len(target_freqs):
                return {"bands": _clamp_eq_list(bands_list[: len(target_freqs)], db_min, db_max, integer_output), "preamp": p_amp, "parametric_bands": p_bands}
            ee_param = extract_left_parametric_bands(data)
            if ee_param:
                return {"bands": calc_10_bands_from_param(ee_param, target_freqs, db_min, db_max, integer_output), "preamp": p_amp, "parametric_bands": ee_param}
    except Exception:
        pass
    return None


def _parse_graphic_or_param_eq(stripped, preamp, target_freqs, db_min, db_max, integer_output):
    if "GraphicEQ:" in stripped:
        freq_map = {}
        for pair in stripped.split("GraphicEQ:", 1)[1].strip().split(";"):
            parts = pair.strip().split()
            if len(parts) >= 2:
                try:
                    f, g = float(parts[0]), float(parts[1])
                    if f > 0.0 and math.isfinite(f) and math.isfinite(g):
                        freq_map[f] = g
                except ValueError:
                    pass
        if freq_map:
            return {"bands": _interp_graphic_eq(freq_map, target_freqs, db_min, db_max, integer_output), "preamp": round(preamp, 1), "parametric_bands": []}
    if "Filter" in stripped and ("Fc" in stripped or "Gain" in stripped):
        tmap = {"PK": "Bell", "LSC": "Low-shelf", "HSC": "High-shelf", "LP": "Low-pass", "LPQ": "Low-pass", "HP": "High-pass", "HPQ": "High-pass", "NO": "Notch"}
        rx = re.compile(r"(PK|LSC|HSC|LPQ?|HPQ?|NO)\s+Fc\s+(\d+(?:\.\d+)?)\s*Hz(?:\s+Gain\s+([+-]?\d+(?:\.\d+)?)\s*dB)?(?:\s+Q\s+(\d+(?:\.\d+)?))?", re.I)
        pb = [make_eq_band(float(m.group(2)), float(m.group(3) or 0.0), q=float(m.group(4) or 1.41), ftype=tmap.get(m.group(1).upper(), "Bell")) for line in stripped.splitlines() if (m := rx.search(line))]
        if pb:
            return {"bands": calc_10_bands_from_param(pb, target_freqs, db_min, db_max, integer_output), "preamp": round(preamp, 1), "parametric_bands": pb}
    return None


def _parse_table_eq(stripped, target_freqs):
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
            closest = min(target_freqs, key=lambda tf: abs(tf - f))
            if abs(closest - f) <= f * 0.15:
                for cand in reversed(parts[idx + 1 :]):
                    try:
                        table_map[closest] = float(cand)
                        break
                    except ValueError:
                        pass
    return table_map


def parse_eq_profile(text, target_freqs=TARGET_FREQS, db_min=-9.0, db_max=6.0, integer_output=True, allow_raw_fallback=True):
    """Unified AutoEQ/EasyEffects/GraphicEQ/ParametricEQ/CSV/JSON parser returning {bands, preamp, parametric_bands}."""
    stripped = text.strip()
    m_pre = re.search(r"Preamp:\s*([+-]?\d+(?:\.\d+)?)\s*dB", stripped, re.I)
    preamp = float(m_pre.group(1)) if m_pre else 0.0
    for parsed in (_parse_json_eq(stripped, target_freqs, db_min, db_max, integer_output), _parse_graphic_or_param_eq(stripped, preamp, target_freqs, db_min, db_max, integer_output)):
        if parsed is not None:
            return parsed
    table_map = _parse_table_eq(stripped, target_freqs)
    if table_map:
        return {"bands": _interp_graphic_eq(table_map, target_freqs, db_min, db_max, integer_output), "preamp": round(preamp, 1), "parametric_bands": []}
    if allow_raw_fallback and len(raw_nums := re.findall(r"[+-]?\d+(?:\.\d+)?", stripped)) >= len(target_freqs):
        return {"bands": _clamp_eq_list(raw_nums[: len(target_freqs)], db_min, db_max, integer_output), "preamp": round(preamp, 1), "parametric_bands": []}
    return {"bands": [0 if integer_output else 0.0] * len(target_freqs), "preamp": round(preamp, 1), "parametric_bands": []}


def parse_eq_content(text):
    return parse_eq_profile(text, TARGET_FREQS, -9.0, 6.0, integer_output=True)["bands"]


def parse_software_eq_content(text):
    return parse_eq_profile(text, TARGET_FREQS, -15.0, 15.0, integer_output=False)


def _build_sw_equalizer_block(eq_mode_info, vc, vc_gains):
    sw_profiles = load_software_profiles()
    sw_name = eq_mode_info.get("software_preset", "AutoEQ (Harman Studio)")
    prof_entry = sw_profiles.get(sw_name, DEFAULT_SW_PROFILES.get("AutoEQ (Harman Studio)", [0.0] * 10))
    preamp_val = round(get_software_profile_preamp(prof_entry), 1)
    vc_comp = round(vc_gains[6] * 0.5, 1) if vc.get("enabled", False) else 0.0
    param_bands = get_software_profile_parametric(prof_entry)
    if param_bands:
        left_ch = {}
        for pb in param_bands:
            if not pb.get("mute", False):
                left_ch[f"band{len(left_ch)}"] = make_eq_band(
                    pb.get("frequency", 1000.0), pb.get("gain", 0.0), q=pb.get("q", 1.41),
                    ftype=pb.get("type", "Bell"), mode=pb.get("mode", "RLC (BT)"), slope=pb.get("slope", "x1"), solo=pb.get("solo", False),
                )
        if vc.get("enabled", False):
            for f_hz, g_db in ((1000.0, vc_gains[5]), (2000.0, vc_gains[6]), (4000.0, vc_gains[7])):
                if g_db != 0.0:
                    left_ch[f"band{len(left_ch)}"] = make_eq_band(f_hz, g_db, q=1.0)
        return {"bypass": False, "input-gain": round(preamp_val - vc_comp, 1), "output-gain": 0.0, "mode": "IIR", "num-bands": len(left_ch), "left": left_ch, "right": {k: dict(v) for k, v in left_ch.items()}}
    eff = [round(get_software_profile_bands(prof_entry)[i] + vc_gains[i], 1) for i in range(10)]
    return {"bypass": False, "input-gain": round(preamp_val - vc_comp, 1), "output-gain": 0.0, "mode": "IIR", "num-bands": 10, "left": make_eq_channel_bands(eff), "right": make_eq_channel_bands(eff)}


def _append_enhancements(preset_data, plugins_order, bb, vc, vc_peak, sn):
    if bb.get("enabled", False):
        bb_lvl = round(max(1.0, min(15.0, float(bb.get("level", 4)))), 1)
        preset_data["bass_enhancer"] = {
            "amount": bb_lvl, "blend": 1.5, "bypass": False,
            "floor": 28.0, "floor-active": True, "harmonics": 6.5,
            "input-gain": 0.0, "output-gain": 0.0, "scope": 100.0, "listen": False,
        }
        plugins_order.append("bass_enhancer")
    air = load_air_clarity()
    if air.get("enabled", False):
        preset_data["exciter"] = make_exciter_preset(amount=round(max(1.0, min(15.0, float(air.get("level", 3)))), 1), harmonics=3.5, scope=5500.0, ceil_freq=16000.0, blend=2.0)
        plugins_order.append("exciter")
    elif vc.get("enabled", False):
        preset_data["exciter"] = make_exciter_preset(amount=min(4.0, max(0.5, vc_peak * 0.25)), harmonics=3.0, scope=5500.0, ceil_freq=16000.0, blend=2.0)
        plugins_order.append("exciter")
    if sn.get("enabled", False):
        sn_lvl = max(1.0, min(15.0, float(sn.get("level", 8))))
        # Autogain first keeps loudness consistent into the sidechain-HPF compressor
        preset_data["autogain"] = {
            "bypass": False, "input-gain": 0.0, "maximum-history": 8.0, "output-gain": 0.0,
            "reference": "Geometric Mean (MSI)", "silence-threshold": -50.0,
            "target": round(max(-22.0, min(-8.0, -23.0 + sn_lvl)), 1), "window": 3.0,
        }
        preset_data["compressor"] = make_compressor_preset(threshold=-18.0, ratio=2.2 + sn_lvl * 0.12, attack=4.0, release=140.0, knee=-6.0, makeup=0.0, hpf_mode="12 dB/oct", hpf_freq=100.0)
        plugins_order.extend(["autogain", "compressor"])
    if load_crossfeed().get("enabled", False) and not load_spatial_state().get("enabled", False):
        preset_data["crossfeed"] = make_crossfeed_preset(fcut=700.0, feed=4.5)
        plugins_order.append("crossfeed")


def _build_output_preset_data():
    bb, vc, sn = load_bass_boost(), load_voice_clarity(), load_sound_normalization()
    caps, eq_mode_info = detect_blackshark_device().get("capabilities", {}), load_eq_mode()
    eq_mode = eq_mode_info.get("mode", "hardware") if caps.get("hw_eq", False) else "software"
    plugins_order, preset_data = [], {"blocklist": []}
    vc_gains, vc_peak = [0.0] * 10, 0.0
    if vc.get("enabled", False):
        # 1:1 dB presence boost at 2 kHz; restrained 1 kHz avoids boxy tone, 4 kHz lifts articulation
        vc_peak = max(1.0, min(15.0, float(vc.get("level", 4))))
        vc_gains[5], vc_gains[6], vc_gains[7] = round(vc_peak * 0.35, 1), round(vc_peak, 1), round(vc_peak * 0.65, 1)
    # Apply EQ + preamp headroom before harmonic saturation and dynamics
    if eq_mode == "software":
        preset_data["equalizer"] = _build_sw_equalizer_block(eq_mode_info, vc, vc_gains)
        plugins_order.append("equalizer")
    elif vc.get("enabled", False):
        preset_data["equalizer"] = {"bypass": False, "input-gain": round(-vc_gains[6] * 0.5, 1), "output-gain": 0.0, "mode": "IIR", "num-bands": 10, "left": make_eq_channel_bands(vc_gains), "right": make_eq_channel_bands(vc_gains)}
        plugins_order.append("equalizer")
    _append_enhancements(preset_data, plugins_order, bb, vc, vc_peak, sn)
    pl_boost = float(load_pre_limiter_boost().get("level", 0))
    if plugins_order or pl_boost > 0.0:
        if load_dsp_quality() == "hifi":
            lim = make_limiter_preset(threshold=-0.3, attack=5.0, release=10.0, lookahead=5.0, oversampling="True Peak/24 bit", alr=False, mode="Herm Thin", alr_knee=-2.0)
        else:
            lim = make_limiter_preset(threshold=-0.8, attack=2.0, release=4.0, lookahead=2.0, oversampling="Half x2/24 bit", alr=False, mode="Herm Wide", alr_knee=-2.0)
        lim["input-gain"] = round(pl_boost, 1)
        preset_data["limiter"] = lim
        preset_data["plugins_order"] = plugins_order + ["limiter"]
    else:
        preset_data["plugins_order"] = []
    return preset_data


def apply_output_dsp():
    """Write EasyEffects output preset for active EQ mode and DSP enhancements and load it."""
    ee = get_ee_env()
    os.makedirs(ee["output_presets_dir"], exist_ok=True)
    out_file = ee["output_preset_file"]
    with file_lock(out_file):
        atomic_write_json(out_file, {"output": _build_output_preset_data()}, ensure_ascii=False)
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


def _parse_band_numbers(raw, lo, hi, as_int=False):
    try:
        vals = [float(v) for v in raw]
    except (ValueError, TypeError) as exc:
        print(f"Error: Invalid band value: {exc}", file=sys.stderr)
        sys.exit(1)
    if not all(math.isfinite(v) for v in vals):
        print("Error: Band values must be finite numbers.", file=sys.stderr)
        sys.exit(1)
    clamped = [max(lo, min(hi, v)) for v in vals]
    return [int(round(v)) for v in clamped] if as_int else [round(v, 1) for v in clamped]


def cmd_software_eq_custom(bands_args):
    raw = split_bands_args(bands_args)
    if len(raw) != 10:
        print("Error: Expected 10 band values.", file=sys.stderr)
        sys.exit(1)

    bands = _parse_band_numbers(raw, -15.0, 15.0, as_int=False)
    mode_info = load_eq_mode()
    cur_name = mode_info.get("software_preset", "Custom")
    user_p = load_user_software_profiles()
    existing = user_p.get(cur_name, DEFAULT_SW_PROFILES.get(cur_name))
    preamp = round(get_software_profile_preamp(existing), 1) if isinstance(existing, dict) else 0.0
    user_p[cur_name] = {"preamp": preamp, "bands": bands} if preamp != 0.0 else bands
    save_user_software_profiles(user_p)
    update_dms_preset_list("softwarePresetConfig", [{"name": cur_name, "bands": bands, "preamp": preamp}], is_factory_software_preset, include_preamp=True)
    if mode_info.get("mode") == "software":
        apply_output_dsp()
    print(f"OK: Software EQ custom bands applied to '{cur_name}': {bands} dB (preamp {preamp} dB)", file=sys.stderr)


def _commit_software_profile(clean_name, user_p, stored_value, dms_entry, log_msg):
    user_p[clean_name] = stored_value
    save_user_software_profiles(user_p)
    update_dms_preset_list("softwarePresetConfig", [dms_entry], is_factory_software_preset, include_preamp=True)
    mode_info = load_eq_mode()
    mode_info["software_preset"] = clean_name
    save_eq_mode(mode_info)
    if mode_info.get("mode") == "software":
        apply_output_dsp()
    print(log_msg, file=sys.stderr)


def _parse_sw_save_json(combined):
    payload = json.loads(combined.strip())
    if not isinstance(payload, dict):
        return None
    p_bands = payload.get("parametric_bands", payload.get("parametricBands", [])) or []
    g_bands = payload.get("bands")
    if not (isinstance(g_bands, list) and len(g_bands) == 10) and p_bands:
        g_bands = calc_10_bands_from_param(p_bands, TARGET_FREQS, -15.0, 15.0)
    if not isinstance(g_bands, list) or len(g_bands) != 10:
        g_bands = [0.0] * 10
    return {"preamp": round(float(payload.get("preamp", 0.0)), 1), "bands": _parse_band_numbers(g_bands, -15.0, 15.0, as_int=False), "parametric_bands": p_bands}


def cmd_software_eq_save(name, bands_args):
    """Save a graphic or parametric Software EQ profile from CLI args or JSON payload."""
    clean_name = str(name).strip()
    if not clean_name:
        print("Error: Profile name cannot be empty.", file=sys.stderr)
        sys.exit(1)
    combined = (" ".join(bands_args) if isinstance(bands_args, list) else str(bands_args)).strip()
    user_p = load_user_software_profiles()
    if combined.startswith("{"):
        try:
            clean_payload = _parse_sw_save_json(combined)
            if clean_payload is not None:
                return _commit_software_profile(clean_name, user_p, clean_payload, {"name": clean_name, **clean_payload}, f"OK: Saved Software EQ parametric profile '{clean_name}'")
        except Exception as exc:
            print(f"Notice: JSON parse failed, treating as numbers: {exc}", file=sys.stderr)
    raw = split_bands_args(bands_args)
    if len(raw) != 10:
        print("Error: Expected 10 band values or JSON payload.", file=sys.stderr)
        sys.exit(1)
    bands = _parse_band_numbers(raw, -15.0, 15.0, as_int=False)
    _commit_software_profile(clean_name, user_p, bands, {"name": clean_name, "bands": bands, "preamp": 0.0}, f"OK: Saved Software EQ profile '{clean_name}': {bands} dB")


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
    """Import active output EQ curves directly from EasyEffects into a Studio EQ profile."""
    parsed = get_freshest_ee_eq("output")
    if not parsed or not parsed.get("param_bands"):
        return print(json.dumps({"success": False, "error_code": "ee_output_eq_not_found", "error": "No output equalizer configuration found in EasyEffects"}))
    try:
        preamp, param_bands = float(parsed.get("preamp", 0.0)), parsed["param_bands"]
        ten_bands = calc_10_bands_from_param(param_bands, TARGET_FREQS, -15.0, 15.0)
        mode_info = load_eq_mode()
        clean_name = _EMOJI_STRIP_RE.sub("", str(target_name).strip() if target_name else mode_info.get("software_preset", "AutoEQ (Harman Studio)")).strip()
        user_p = load_user_software_profiles()
        payload = {"preamp": round(preamp, 1), "bands": ten_bands, "parametric_bands": param_bands}
        user_p[clean_name] = payload
        save_user_software_profiles(user_p)
        update_dms_preset_list("softwarePresetConfig", [{"name": clean_name, **payload}], is_factory_software_preset, include_preamp=True)
        mode_info["mode"], mode_info["software_preset"] = "software", clean_name
        save_eq_mode(mode_info)
        apply_output_dsp()
        print(json.dumps({"success": True, "preset": clean_name, "preamp": round(preamp, 1), "bands": ten_bands, "parametric_bands": param_bands, "num_filters": len(param_bands), "source": parsed.get("source", "EasyEffects")}, ensure_ascii=False))
    except Exception as exc:
        print(json.dumps({"success": False, "error": str(exc)}))


def cmd_software_eq_import(file_paths):
    """Import one or more AutoEQ/EasyEffects/JSON files as Studio EQ profiles."""
    user_p, imported_items = load_user_software_profiles(), []
    for raw_path in file_paths:
        path = os.path.expanduser(raw_path)
        if not os.path.exists(path):
            print(f"Warning: File not found: {path}", file=sys.stderr)
            continue
        prof_name = os.path.splitext(os.path.basename(path))[0].replace("_", " ").replace("-", " ").title()
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                parsed = parse_software_eq_content(f.read())
            bands, preamp, param = parsed["bands"], parsed["preamp"], parsed["parametric_bands"]
            user_p[prof_name] = {"bands": bands, "preamp": preamp, "parametric_bands": param} if param else bands
            imported_items.append({"name": prof_name, "bands": bands, "preamp": preamp, "parametric_bands": param, "file": os.path.basename(path)})
            print(f"OK: Imported Software EQ '{prof_name}': {len(param) if param else 10} bands, preamp: {preamp} dB", file=sys.stderr)
        except Exception as exc:
            print(f"Error reading {path}: {exc}", file=sys.stderr)
    if not imported_items:
        return print(json.dumps({"success": False, "error_code": "no_valid_profiles", "error": "No valid profiles parsed"}))
    save_user_software_profiles(user_p)
    update_dms_preset_list("softwarePresetConfig", imported_items, is_factory_software_preset, include_preamp=True)
    mode_info = load_eq_mode()
    mode_info["software_preset"] = imported_items[-1]["name"]
    save_eq_mode(mode_info)
    if mode_info.get("mode") == "software":
        apply_output_dsp()
    print(json.dumps({"success": True, "imported": imported_items}))


def run_import_dialog(title, filter_desc, importer_fn):
    file_paths, tool_ok = pick_files_dialog(title, filter_desc)
    if file_paths:
        importer_fn(file_paths)
    elif not tool_ok:
        print(json.dumps({
            "success": False,
            "error_code": "no_file_dialog_tool",
            "error": "No file picker found (install zenity, kdialog, or pyside6)",
        }))
    else:
        print(json.dumps({"success": False, "cancelled": True}))


def cmd_software_eq_import_dialog():
    run_import_dialog("Select AutoEQ profiles for Studio EQ", "EQ Profiles", cmd_software_eq_import)


def _find_hw_profile(p_lower, profiles):
    aliases = {"autoeq": "AutoEQ (Harman)", "autoeq (harman)": "AutoEQ (Harman)", "autoeq (harman) 🎯": "AutoEQ (Harman)", "fps": "FPS (Footsteps)", "fps (footsteps)": "FPS (Footsteps)", "fps (шаги)": "FPS (Footsteps)", "flat": "Flat (0 dB)", "flat (0 db)": "Flat (0 dB)", "flat (0db)": "Flat (0 dB)"}
    canonical = aliases.get(p_lower)
    for name, bands in profiles.items():
        if name.lower().strip() == p_lower or (canonical and name == canonical):
            return list(bands), name
    return None, None


def cmd_eq_preset(fd, preset):
    """Switch active EQ mode to hardware and activate the named ROM or custom profile."""
    dev_info = detect_blackshark_device()
    if not dev_info.get("capabilities", {}).get("hw_eq", False):
        return print(f"Notice: Hardware EQ is not supported by {dev_info.get('name', 'this headset')}; use Studio 64-bit EQ.")
    p = preset.strip()
    p_lower = p.lower()
    mode_info = load_eq_mode()
    switched = mode_info.get("mode") != "hardware"
    mode_info["mode"], mode_info["hardware_preset"] = "hardware", p
    save_eq_mode(mode_info)
    if switched:
        apply_output_dsp()
    rom_map = {"flat": 0x00, "flat (0 db)": 0x00, "flat (0db)": 0x00, "game": 0x07, "music": 0x08, "movie": 0x09}
    has_override = any(k.lower().strip() == p_lower for k in load_user_profiles())
    has_enhancements = load_bass_boost().get("enabled", False) or load_voice_clarity().get("enabled", False) or load_sound_normalization().get("enabled", False)
    if p_lower in rom_map and not has_override and not has_enhancements:
        from .hid import send_command
        pid = rom_map[p_lower]
        for reg, val in ((0x93, pid), (0x9E, 0x01), (0x9D, 0x00)):
            send_command(fd, reg, [val])
        set_active_preset_name(p)
        return print(f"OK: Switched hardware ROM EQ to {p.upper()} (ID: {hex(pid)})")
    profiles = load_profiles()
    target_profile, target_name = _find_hw_profile(p_lower, profiles)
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
    raw = split_bands_args(bands_args)
    if len(raw) != 10:
        print("Error: Expected 10 band values (in dB, -9 to +6).", file=sys.stderr)
        sys.exit(1)

    bands = _parse_band_numbers(raw, -9.0, 6.0, as_int=True)
    mode_info = load_eq_mode()
    if mode_info.get("mode") != "hardware":
        mode_info["mode"] = "hardware"
        save_eq_mode(mode_info)
        apply_output_dsp()

    raw_write_hardware_bands(fd, bands)
    print(f"OK: Hardware 10-band custom EQ written: {bands} dB", file=sys.stderr)


def cmd_eq_save(fd, name, bands_args):
    raw = split_bands_args(bands_args)
    if len(raw) != 10:
        print("Error: Expected 10 band values.", file=sys.stderr)
        sys.exit(1)

    bands = _parse_band_numbers(raw, -9.0, 6.0, as_int=True)
    name_clean = name.strip()
    user_p = load_user_profiles()
    match_key = next((k for k in user_p if k.lower().strip() == name_clean.lower()), None)
    canonical_name = match_key or name_clean
    user_p[canonical_name] = bands

    save_user_profiles(user_p)
    update_dms_preset_list("presetConfig", [{"name": canonical_name, "bands": bands}], is_factory_preset, include_preamp=False)
    set_active_preset_name(canonical_name)
    if fd:
        cmd_eq_custom(fd, bands)
    print(f"OK: Saved EQ profile '{canonical_name}': {bands} dB", file=sys.stderr)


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
    """Import hardware 10-band EQ profile files and apply the last imported preset."""
    user_p, imported = load_user_profiles(), []
    for path in file_paths:
        if not os.path.exists(path):
            print(f"Warning: File '{path}' does not exist", file=sys.stderr)
            continue
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                bands = parse_eq_content(f.read())
            base_name = os.path.splitext(os.path.basename(path))[0].strip() or os.path.basename(path).strip() or "Imported EQ"
            known = {k.lower().strip() for k in {**DEFAULT_PROFILES, **user_p}} | {imp["name"].lower().strip() for imp in imported}
            final_name, counter = base_name, 2
            while final_name.lower().strip() in known:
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
        set_active_preset_name(imported[-1]["name"])
        if fd:
            cmd_eq_custom(fd, imported[-1]["bands"])
    print(json.dumps({"success": True, "imported": imported, "profiles": list({**DEFAULT_PROFILES, **user_p}.keys())}))


def cmd_eq_import_dialog(fd):
    run_import_dialog("Select AutoEQ profiles", "EQ Profiles", lambda paths: cmd_eq_import(fd, paths))


def _cmd_enhancement(fd, loader, saver, label, action, level_str=None, normalizer=None, resync_hw=True):
    state = loader()
    toggled = parse_toggle_action(action)
    if toggled is not None:
        state["enabled"] = toggled
    if level_str is not None:
        if normalizer:
            state["level"] = normalizer(level_str)
        else:
            try:
                state["level"] = max(1, min(15, int(level_str)))
            except ValueError:
                pass
    saver(state)
    apply_output_dsp()

    if resync_hw and fd and load_eq_mode().get("mode", "hardware") == "hardware":
        active = get_active_preset_name() or "AutoEQ (Harman)"
        base_bands = list(load_profiles().get(active, [0] * 10))
        raw_write_hardware_bands(fd, [max(-9, min(6, int(round(float(v))))) for v in base_bands])
    print(f"OK: {label} {'enabled (+' + str(state['level']) + ' dB)' if state['enabled'] else 'disabled'}")


def cmd_bass_boost(fd, action, level_str=None):
    _cmd_enhancement(fd, load_bass_boost, save_bass_boost, "Bass Boost", action, level_str)


def cmd_voice_clarity(fd, action, level_str=None):
    _cmd_enhancement(fd, load_voice_clarity, save_voice_clarity, "Voice Clarity", action, level_str)


def cmd_sound_normalization(action, level_str=None):
    from .storage import normalize_sound_norm_level

    _cmd_enhancement(
        None,
        load_sound_normalization,
        save_sound_normalization,
        "Sound Normalization",
        action,
        level_str,
        normalizer=normalize_sound_norm_level,
        resync_hw=False,
    )


def cmd_air_clarity(action, level_str=None):
    _cmd_enhancement(None, load_air_clarity, save_air_clarity, "Air Clarity", action, level_str, resync_hw=False)


def cmd_crossfeed(action):
    state, toggled = load_crossfeed(), parse_toggle_action(action)
    if toggled is not None:
        state["enabled"] = toggled
    save_crossfeed(state)
    apply_output_dsp()
    print(f"OK: Crossfeed {'enabled' if state['enabled'] else 'disabled'}")


def cmd_dsp_quality(mode=None):
    if mode is None or not str(mode).strip():
        print(load_dsp_quality())
        return
    clean = save_dsp_quality(mode)
    apply_output_dsp()
    print(f"OK: DSP quality set to '{clean}'")


def cmd_pre_limiter_boost(val_str=None):
    if val_str is None or not str(val_str).strip():
        print(load_pre_limiter_boost()["level"])
        return
    try:
        lvl = max(0, min(12, int(round(float(str(val_str).strip())))))
    except (ValueError, TypeError):
        print(f"Error: Invalid pre-limiter boost '{val_str}' (expected integer 0-12)", file=sys.stderr)
        sys.exit(1)
    save_pre_limiter_boost({"level": lvl})
    apply_output_dsp()
    print(f"OK: Pre-Limiter Boost set to +{lvl} dB")
