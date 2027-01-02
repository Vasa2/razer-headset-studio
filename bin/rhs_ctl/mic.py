"""Microphone post-DSP pipeline (RNNoise, Gate, EQ, Autogain) and studio sidetone monitoring."""

import json
import os
import re
import shutil
import subprocess
import sys
import time

from .constants import (
    DEFAULT_MIC_PROFILES,
    TARGET_MIC_FREQS,
    get_canonical_mic_preset,
    is_factory_mic_preset,
    parse_toggle_action,
    split_bands_args,
)
from .devices import get_blackshark_sink_name
from .easyeffects import (
    ee_load_preset,
    ensure_easyeffects_running,
    get_ee_env,
    get_freshest_ee_eq,
    has_user_systemd,
    make_eq_channel_bands,
    make_limiter_preset,
)
from .eq import calc_10_bands_from_param, eval_parametric_filter_db, parse_eq_profile, run_import_dialog
from .hid import send_command
from .storage import (
    atomic_write_json,
    file_lock,
    load_mic_profiles,
    load_mic_settings,
    load_sidetone,
    load_user_mic_profiles,
    remove_from_dms_preset_list,
    save_mic_settings,
    save_sidetone,
    save_user_mic_profiles,
    update_dms_preset_list,
)

_EMOJI_STRIP_RE = re.compile(r"[\U00010000-\U0010ffff]|[\u2600-\u27bf]")


def is_sidetone_loopback_running():
    if has_user_systemd():
        try:
            out = subprocess.check_output(
                ["systemctl", "--user", "is-active", "blackshark-sidetone"],
                text=True,
                stderr=subprocess.DEVNULL,
                timeout=3,
            ).strip()
            if out == "active":
                return True
        except Exception:
            pass
    try:
        p = subprocess.run(["pgrep", "-f", "BlackShark_Sidetone"], capture_output=True, timeout=2)
        return p.returncode == 0
    except Exception:
        return False


def get_sidetone_stream_node_id():
    try:
        out = subprocess.check_output(["wpctl", "status"], text=True, stderr=subprocess.DEVNULL, timeout=3)
        for line in out.splitlines():
            if "output.BlackShark_Sidetone" in line:
                parts = line.strip().split(".")
                if parts:
                    clean = parts[0].replace("│", "").replace("*", "").strip()
                    if clean.isdigit():
                        return int(clean)
    except Exception:
        pass
    return None


def set_sidetone_stream_volume(level):
    norm_vol = max(0.0, min(1.0, float(level) / 15.0))
    node_id = get_sidetone_stream_node_id()
    if node_id:
        subprocess.run(["wpctl", "set-volume", str(node_id), f"{norm_vol:.2f}"], capture_output=True, timeout=3)
        return True
    return False


def parse_mic_eq_content(text):
    return parse_eq_profile(text, TARGET_MIC_FREQS, -12.0, 12.0, integer_output=False, allow_raw_fallback=False)["bands"]


def _compute_mic_eq_preamp(eq_gains):
    peak = max(
        (
            sum(
                eval_parametric_filter_db(
                    {"frequency": TARGET_MIC_FREQS[j], "gain": float(eq_gains[j]), "q": 1.4, "type": "Bell"},
                    20.0 * (1000.0 ** (i / 119.0)),
                )
                for j in range(len(eq_gains))
            )
            for i in range(120)
        ),
        default=0.0,
    )
    return round(-peak - 0.5, 1) if peak > 0.0 else 0.0


def _build_mic_preset_data(st):
    plugins_order, preset_data = [], {"blocklist": []}
    if st["clarity_enabled"]:
        preset_data["rnnoise"] = {"bypass": False, "enable-vad": False, "input-gain": 0.0, "model-name": "", "output-gain": 0.0, "release": 50.0, "vad-thres": 50.0}
        plugins_order.append("rnnoise")
    if st["gate_enabled"]:
        thresh_db = round(-60.0 + (float(st["gate_threshold"]) / 100.0) * 45.0, 1)
        preset_data["gate"] = {
            "attack": 5.0, "bypass": False, "curve-threshold": thresh_db, "curve-zone": -6.0,
            "hysteresis": True, "hysteresis-threshold": -3.0, "hysteresis-zone": -1.0,
            "input-gain": 0.0, "output-gain": 0.0, "reduction": -16.0, "release": 200.0,
        }
        plugins_order.append("gate")
    all_profiles = load_mic_profiles()
    active_name = get_canonical_mic_preset(st.get("eq_preset", "По умолчанию (Чистый голос)"))
    eq_gains = all_profiles.get(active_name) or next(
        (v for k, v in all_profiles.items() if k.lower().strip() == str(active_name).lower().strip()),
        DEFAULT_MIC_PROFILES["По умолчанию (Чистый голос)"],
    )
    mic_preamp = _compute_mic_eq_preamp(eq_gains)
    preset_data["equalizer"] = {"bypass": False, "input-gain": mic_preamp, "output-gain": 0.0, "mode": "IIR", "num-bands": 10, "left": make_eq_channel_bands(eq_gains), "right": make_eq_channel_bands(eq_gains)}
    plugins_order.append("equalizer")
    if st["norm_enabled"]:
        preset_data["autogain"] = {"bypass": False, "input-gain": 0.0, "maximum-history": 8.0, "output-gain": 0.0, "reference": "Geometric Mean (MSI)", "silence-threshold": -48.0, "target": -18.0, "window": 3.0}
        preset_data["limiter"] = make_limiter_preset(threshold=-1.0, attack=1.0, release=2.0, lookahead=1.0, oversampling="None", alr=False, mode="Herm Wide")
        plugins_order.extend(["autogain", "limiter"])
    preset_data["plugins_order"] = plugins_order
    return preset_data


def apply_mic_settings():
    """Write EasyEffects input preset for the current microphone settings and load it."""
    ee = get_ee_env()
    os.makedirs(ee["input_presets_dir"], exist_ok=True)
    mic_file = ee["mic_preset_file"]
    with file_lock(mic_file):
        atomic_write_json(mic_file, {"input": _build_mic_preset_data(load_mic_settings())}, ensure_ascii=False)
    ensure_easyeffects_running()
    ee_load_preset("input", "BlackSharkMic")


def _stop_sidetone_loopback():
    if has_user_systemd():
        subprocess.run(["systemctl", "--user", "stop", "blackshark-sidetone"], capture_output=True, timeout=5)
    if shutil.which("pkill"):
        subprocess.run(["pkill", "-u", str(os.getuid()), "-f", "pw-loopback.*BlackShark_Sidetone"], capture_output=True, timeout=3)


def cmd_sidetone(fd, on_str, vol_str=None):
    """Toggle post-DSP mic sidetone monitoring and optionally adjust its level."""
    on, state = bool(parse_toggle_action(on_str)), load_sidetone()
    state["enabled"] = on
    if vol_str is not None:
        try:
            state["level"] = max(0, min(15, int(vol_str)))
        except ValueError:
            pass
    save_sidetone(state)
    if fd:
        send_command(fd, 0x98, [0x00])
    _stop_sidetone_loopback()
    if not on:
        return print("OK: Sidetone disabled")
    if not shutil.which("pw-loopback"):
        return print("Warning: pw-loopback is not installed (PipeWire tools missing)", file=sys.stderr)
    ensure_easyeffects_running()
    sink_target = get_blackshark_sink_name()
    if not sink_target:
        return print("Warning: No output sink found for sidetone monitoring", file=sys.stderr)
    loop_cmd = ["pw-loopback", "-n", "BlackShark_Sidetone", "-l", "1", "-C", "easyeffects_source", "-P", sink_target]
    if has_user_systemd() and shutil.which("systemd-run"):
        subprocess.run(["systemd-run", "--user", "--unit=blackshark-sidetone"] + loop_cmd, capture_output=True, timeout=5)
    else:
        subprocess.Popen(loop_cmd, start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    for _ in range(15):
        time.sleep(0.1)
        if set_sidetone_stream_volume(state["level"]):
            break
    print(f"OK: Sidetone enabled (Post-DSP studio monitoring at {state['level']}/15)")


def cmd_sidetone_vol(fd, vol_str):
    try:
        vol = max(0, min(15, int(str(vol_str).strip())))
    except (ValueError, TypeError):
        print(f"Error: Invalid sidetone volume '{vol_str}' (expected integer 0-15)")
        raise SystemExit(1)
    state = load_sidetone()
    state["level"] = vol
    save_sidetone(state)
    if fd:
        send_command(fd, 0x98, [0x00])
    if is_sidetone_loopback_running():
        set_sidetone_stream_volume(vol)
    print(f"OK: Sidetone volume set to {vol}/15")


def cmd_mic_gate(action, thresh_str=None):
    st = load_mic_settings()
    toggled = parse_toggle_action(action)
    if toggled is not None:
        st["gate_enabled"] = toggled
    if thresh_str is not None:
        try:
            st["gate_threshold"] = max(0, min(100, int(thresh_str)))
        except ValueError:
            pass
    save_mic_settings(st)
    apply_mic_settings()
    print(f"OK: Voice Gate {'enabled (' + str(st['gate_threshold']) + '%)' if st['gate_enabled'] else 'disabled'}")


def cmd_mic_gate_thresh(thresh_str):
    st = load_mic_settings()
    try:
        st["gate_threshold"] = max(0, min(100, int(thresh_str)))
    except ValueError:
        pass
    save_mic_settings(st)
    apply_mic_settings()
    print(f"OK: Voice Gate threshold set to {st['gate_threshold']}%")


def _cmd_mic_flag(field, label, action):
    st = load_mic_settings()
    toggled = parse_toggle_action(action)
    if toggled is not None:
        st[field] = toggled
    save_mic_settings(st)
    apply_mic_settings()
    print(f"OK: {label} {'enabled' if st[field] else 'disabled'}")


def cmd_mic_clarity(action):
    _cmd_mic_flag("clarity_enabled", "Mic Clear Voice", action)


def cmd_mic_norm(action):
    _cmd_mic_flag("norm_enabled", "Mic Normalization", action)


def cmd_mic_eq(preset_name):
    st = load_mic_settings()
    canonical = get_canonical_mic_preset(preset_name)
    st["eq_preset"] = canonical
    save_mic_settings(st)
    apply_mic_settings()
    print(f"OK: Mic EQ set to profile '{canonical}'")


def cmd_mic_sync():
    apply_mic_settings()
    print("OK: Mic settings synchronized with EasyEffects")


def cmd_mic_eq_profiles():
    print(json.dumps(load_mic_profiles(), indent=2, ensure_ascii=False))


def cmd_mic_eq_save(name, bands_args):
    raw = split_bands_args(bands_args)

    if len(raw) != 10:
        print(f"Error: Exactly 10 band values required (got {len(raw)})", file=sys.stderr)
        sys.exit(1)

    try:
        bands = [round(max(-12.0, min(12.0, float(b))), 1) for b in raw]
    except ValueError as exc:
        print(f"Error: Invalid band value: {exc}", file=sys.stderr)
        sys.exit(1)

    canonical = get_canonical_mic_preset(name.strip())
    user_p = load_user_mic_profiles()
    user_p[canonical] = bands
    save_user_mic_profiles(user_p)
    update_dms_preset_list("micPresetConfig", [{"name": canonical, "bands": bands}], is_factory_mic_preset)

    st = load_mic_settings()
    active_canonical = get_canonical_mic_preset(st.get("eq_preset", "По умолчанию (Чистый голос)"))
    if active_canonical.lower().strip() == canonical.lower().strip():
        apply_mic_settings()
    print(f"OK: Saved mic profile '{canonical}': {bands}")


def cmd_mic_eq_delete(name):
    clean_name = name.strip()
    if is_factory_mic_preset(clean_name):
        print(f"Error: Cannot delete factory mic preset '{clean_name}'", file=sys.stderr)
        sys.exit(1)

    user_p = load_user_mic_profiles()
    key_to_del = next((k for k in user_p if k.lower().strip() == clean_name.lower()), None)
    if key_to_del:
        del user_p[key_to_del]
        save_user_mic_profiles(user_p)
        remove_from_dms_preset_list("micPresetConfig", key_to_del, is_factory_mic_preset)
        print(f"OK: Deleted mic profile '{key_to_del}'")
    else:
        remove_from_dms_preset_list("micPresetConfig", clean_name, is_factory_mic_preset)
        print(f"OK: Mic profile '{clean_name}' removed")


def cmd_mic_eq_reset(name):
    canonical = get_canonical_mic_preset(name.strip())
    user_p = load_user_mic_profiles()
    key_to_del = next((k for k in user_p if k.lower().strip() == canonical.lower().strip()), None)
    if key_to_del:
        del user_p[key_to_del]
        save_user_mic_profiles(user_p)

    st = load_mic_settings()
    active_canonical = get_canonical_mic_preset(st.get("eq_preset", "По умолчанию (Чистый голос)"))
    if active_canonical.lower().strip() == canonical.lower().strip():
        apply_mic_settings()
    print(f"OK: Reset mic profile '{canonical}' to default")


def cmd_mic_eq_import(file_paths):
    user_p = load_user_mic_profiles()
    imported = []

    for path in file_paths:
        if not os.path.exists(path):
            print(f"Warning: File '{path}' does not exist", file=sys.stderr)
            continue
        try:
            with open(path, "r", encoding="utf-8", errors="ignore") as f:
                content = f.read()
            bands = parse_mic_eq_content(content)
            base_name = os.path.splitext(os.path.basename(path))[0].strip() or "Imported Mic EQ"

            all_known = {k.lower().strip(): k for k in {**DEFAULT_MIC_PROFILES, **user_p}}
            for imp in imported:
                all_known[imp["name"].lower().strip()] = imp["name"]

            final_name = base_name
            counter = 2
            while final_name.lower().strip() in all_known:
                final_name = f"{base_name} ({counter})"
                counter += 1

            user_p[final_name] = bands
            imported.append({"name": final_name, "bands": bands, "file": path})
            print(f"OK: Imported mic profile '{final_name}': {bands} dB", file=sys.stderr)
        except Exception as exc:
            print(f"Error importing mic profile '{path}': {exc}", file=sys.stderr)

    if imported:
        save_user_mic_profiles(user_p)
        update_dms_preset_list("micPresetConfig", imported, is_factory_mic_preset)
        cmd_mic_eq(imported[-1]["name"])

    print(json.dumps({"success": True, "imported": imported, "profiles": list(load_mic_profiles().keys())}, ensure_ascii=False))


def cmd_mic_eq_import_dialog():
    run_import_dialog("Select microphone EQ profiles", "Mic EQ Profiles", cmd_mic_eq_import)


def cmd_mic_eq_sync_from_ee(target_name=None):
    parsed = get_freshest_ee_eq("input")
    if not parsed or not parsed.get("param_bands"):
        print(json.dumps({
            "success": False,
            "error_code": "ee_mic_eq_not_found",
            "error": "No microphone equalizer configuration found in EasyEffects",
        }))
        return
    try:
        param_bands = parsed["param_bands"]
        src = parsed.get("source", "EasyEffects")
        ten_bands = calc_10_bands_from_param(param_bands, TARGET_MIC_FREQS, -12.0, 12.0)

        st = load_mic_settings()
        clean_name = str(target_name).strip() if target_name else st.get("eq_preset", "По умолчанию (Чистый голос)")
        clean_name = _EMOJI_STRIP_RE.sub("", clean_name).strip()
        canonical = get_canonical_mic_preset(clean_name)

        user_p = load_user_mic_profiles()
        user_p[canonical] = ten_bands
        save_user_mic_profiles(user_p)
        update_dms_preset_list("micPresetConfig", [{"name": canonical, "bands": ten_bands}], is_factory_mic_preset)

        st["eq_preset"] = canonical
        save_mic_settings(st)
        apply_mic_settings()

        print(json.dumps({
            "success": True,
            "preset": canonical,
            "bands": ten_bands,
            "num_filters": len(param_bands),
            "source": src,
        }, ensure_ascii=False))
    except Exception as exc:
        print(json.dumps({"success": False, "error": str(exc)}))
