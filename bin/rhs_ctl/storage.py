"""Locked atomic JSON/text persistence and dual-store synchronization with DMS."""

from contextlib import contextmanager
import fcntl
import json
import os
import sys
import tempfile

from .constants import (
    ACTIVE_PRESET_FILE,
    AIR_CLARITY_FILE,
    AUDIO_TARGET_FILE,
    BASS_BOOST_FILE,
    CONFIG_DIR,
    CROSSFEED_FILE,
    DEFAULT_MIC_PROFILES,
    DEFAULT_MIC_SETTINGS,
    DEFAULT_PROFILES,
    DEFAULT_SIDETONE,
    DEFAULT_SW_PROFILES,
    DSP_QUALITY_FILE,
    EQ_MODE_FILE,
    LANGUAGE_FILE,
    MIC_PROFILES_FILE,
    MIC_SETTINGS_FILE,
    PLUGIN_ID,
    PRE_LIMITER_BOOST_FILE,
    PROFILES_FILE,
    SIDETONE_FILE,
    SOUND_NORM_FILE,
    SPATIAL_FILE,
    SW_PROFILES_FILE,
    VOICE_CLARITY_FILE,
    get_canonical_mic_preset,
    is_factory_preset,
)

DMS_SETTINGS_CANDIDATES = (
    os.path.expanduser("~/.config/dms/plugin_settings.json"),
    os.path.expanduser("~/.config/DankMaterialShell/plugin_settings.json"),
)


def resolve_dms_settings_path():
    """Return active DMS plugin_settings.json path across modern and legacy DMS layouts."""
    override = os.environ.get("RHS_DMS_SETTINGS_FILE")
    if override:
        return override
    for candidate in DMS_SETTINGS_CANDIDATES:
        if os.path.exists(candidate):
            return candidate
    return DMS_SETTINGS_CANDIDATES[0]


@contextmanager
def file_lock(path):
    """Acquire an exclusive advisory lock around config or DMS state updates."""
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    lock_path = f"{path}.lock"
    fd = os.open(lock_path, os.O_CREAT | os.O_RDWR, 0o600)
    try:
        fcntl.flock(fd, fcntl.LOCK_EX)
        yield
    finally:
        try:
            fcntl.flock(fd, fcntl.LOCK_UN)
        finally:
            os.close(fd)


def atomic_write_text(path, content):
    """Write UTF-8 text atomically via a same-directory temp file and os.replace."""
    parent = os.path.dirname(path) or "."
    os.makedirs(parent, exist_ok=True)
    tmp_path = None
    try:
        with tempfile.NamedTemporaryFile(
            mode="w",
            encoding="utf-8",
            dir=parent,
            prefix=f".{os.path.basename(path)}.",
            suffix=".tmp",
            delete=False,
        ) as tmp:
            tmp.write(content)
            tmp.flush()
            os.fsync(tmp.fileno())
            tmp_path = tmp.name
        os.replace(tmp_path, path)
    except Exception:
        if tmp_path and os.path.exists(tmp_path):
            try:
                os.unlink(tmp_path)
            except OSError:
                pass
        raise


def atomic_write_json(path, data, ensure_ascii=False):
    payload = json.dumps(data, indent=2, ensure_ascii=ensure_ascii)
    atomic_write_text(path, payload)


def locked_write_json(path, data, ensure_ascii=False):
    with file_lock(path):
        atomic_write_json(path, data, ensure_ascii=ensure_ascii)


def load_json_safe(path, default=None):
    if not path or not os.path.exists(path):
        return default
    try:
        with open(path, "r", encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return default


def read_text_safe(path, default=""):
    if not path or not os.path.exists(path):
        return default
    try:
        with open(path, "r", encoding="utf-8") as f:
            return f.read()
    except Exception:
        return default


def _modify_dms_plugin_data(mutator):
    """Safely mutate the plugin entry inside plugin_settings.json under an advisory lock."""
    dms_path = resolve_dms_settings_path()
    if not os.path.exists(dms_path):
        return False
    try:
        with file_lock(dms_path):
            data = load_json_safe(dms_path)
            if not isinstance(data, dict):
                return False
            plugin_cfg = data.get(PLUGIN_ID)
            if not isinstance(plugin_cfg, dict):
                return False
            if mutator(plugin_cfg):
                atomic_write_json(dms_path, data, ensure_ascii=False)
                return True
    except Exception as exc:
        print(f"Notice: Could not update DMS settings: {exc}", file=sys.stderr)
    return False


def get_dms_plugin_settings():
    dms_path = resolve_dms_settings_path()
    data = load_json_safe(dms_path)
    if isinstance(data, dict) and isinstance(data.get(PLUGIN_ID), dict):
        return data[PLUGIN_ID]
    return {}


def update_dms_plugin_fields(updates):
    def _apply(plugin_cfg):
        changed = False
        for k, v in updates.items():
            if plugin_cfg.get(k) != v:
                plugin_cfg[k] = v
                changed = True
        return changed

    return _modify_dms_plugin_data(_apply)


def _upsert_preset_entry(cfg, imp, is_factory_fn, include_preamp):
    imp_name, bands = imp["name"].strip(), list(imp["bands"])
    preamp, parametric = imp.get("preamp", 0.0), (imp.get("parametric_bands") or imp.get("parametricBands") or [])
    for item in cfg:
        if isinstance(item, dict) and str(item.get("id", "")).lower().strip() == imp_name.lower():
            changed = False
            for k, v in [("bands", bands), *([("preamp", preamp)] if include_preamp else [])]:
                if item.get(k) != v:
                    item[k] = v
                    changed = True
            if include_preamp and parametric and item.get("parametricBands") != parametric:
                item["parametricBands"] = parametric
                changed = True
            if not item.get("builtin", False) and item.get("defaultBands") != bands:
                item["defaultBands"] = list(bands)
                changed = True
            return changed
    if is_factory_fn(imp_name):
        return False
    entry = {"id": imp_name, "label": imp_name, "visible": True, "builtin": False, "bands": bands, "defaultBands": list(bands)}
    if include_preamp:
        entry["preamp"] = preamp
        if parametric:
            entry["parametricBands"] = parametric
    cfg.append(entry)
    return True


def update_dms_preset_list(cfg_key, imported_items, is_factory_fn, include_preamp=False):
    """Upsert imported or synced EQ presets into a DMS settings list property."""
    def _apply(plugin_cfg):
        cfg = list(plugin_cfg.get(cfg_key, []) or [])
        changed = any(_upsert_preset_entry(cfg, imp, is_factory_fn, include_preamp) for imp in imported_items)
        if changed:
            plugin_cfg[cfg_key] = cfg
        return changed

    return _modify_dms_plugin_data(_apply)


def remove_from_dms_preset_list(cfg_key, name, is_factory_fn=None):
    """Remove a non-builtin preset entry by ID/label from a DMS settings list property."""
    target_lower = str(name).lower().strip()

    def _apply(plugin_cfg):
        cfg = plugin_cfg.get(cfg_key, []) or []
        new_cfg = []
        for item in cfg:
            if not isinstance(item, dict):
                continue
            item_id = str(item.get("id", "")).lower().strip()
            item_label = str(item.get("label", "")).lower().strip()
            if (
                is_factory_fn
                and item.get("builtin", False)
                and (is_factory_fn(item_id) or is_factory_fn(item_label))
            ):
                new_cfg.append(item)
                continue
            if item_id == target_lower or item_label == target_lower:
                continue
            new_cfg.append(item)

        if len(new_cfg) != len(cfg):
            plugin_cfg[cfg_key] = new_cfg
            return True
        return False

    return _modify_dms_plugin_data(_apply)


def load_audio_target():
    d = load_json_safe(AUDIO_TARGET_FILE)
    if isinstance(d, dict):
        return {
            "sink": str(d.get("sink", "auto") or "auto").strip(),
            "source": str(d.get("source", "auto") or "auto").strip(),
        }
    return {"sink": "auto", "source": "auto"}


def save_audio_target(sink_name, source_name=None):
    cur = load_audio_target()
    cur["sink"] = str(sink_name or "auto").strip()
    if source_name is not None:
        cur["source"] = str(source_name or "auto").strip()
    locked_write_json(AUDIO_TARGET_FILE, cur, ensure_ascii=False)
    return cur


def _clean_hw_profiles(data):
    if not isinstance(data, dict):
        return {}
    return {
        k: v
        for k, v in data.items()
        if isinstance(v, list)
        and len(v) == 10
        and str(k).lower().strip() != "voice clarity"
        and not (is_factory_preset(k) and DEFAULT_PROFILES.get(k) == v)
    }


def load_user_profiles():
    return _clean_hw_profiles(load_json_safe(PROFILES_FILE))


def load_profiles():
    os.makedirs(CONFIG_DIR, exist_ok=True)
    return {**DEFAULT_PROFILES, **load_user_profiles()}


def save_user_profiles(user_profiles):
    locked_write_json(PROFILES_FILE, _clean_hw_profiles(user_profiles), ensure_ascii=False)


def get_active_preset_name():
    name = read_text_safe(ACTIVE_PRESET_FILE).strip()
    if name:
        return name
    p = get_dms_plugin_settings().get("hardwareEqPreset")
    if p and str(p).strip():
        return str(p).strip()
    return None


def set_active_preset_name(name):
    clean_name = str(name).strip()
    try:
        with file_lock(ACTIVE_PRESET_FILE):
            atomic_write_text(ACTIVE_PRESET_FILE, clean_name)
    except Exception:
        pass
    update_dms_plugin_fields({"hardwareEqPreset": clean_name})


def load_eq_mode():
    default_mode = {
        "mode": "hardware",
        "hardware_preset": "AutoEQ (Harman)",
        "software_preset": "AutoEQ (Harman Studio)",
    }
    data = load_json_safe(EQ_MODE_FILE)
    if isinstance(data, dict):
        m = data.get("mode", "hardware")
        if m in ("hardware", "software"):
            default_mode["mode"] = m
        hw_p = data.get("hardware_preset") or get_active_preset_name()
        if hw_p:
            default_mode["hardware_preset"] = hw_p
        sw_p = data.get("software_preset")
        if sw_p:
            default_mode["software_preset"] = sw_p
        return default_mode

    dms_cfg = get_dms_plugin_settings()
    if dms_cfg:
        m = dms_cfg.get("eqMode")
        if m in ("hardware", "software"):
            default_mode["mode"] = m
        sw_p = dms_cfg.get("softwareEqPreset")
        if sw_p:
            default_mode["software_preset"] = str(sw_p).strip()

    hw_cur = get_active_preset_name()
    if hw_cur:
        default_mode["hardware_preset"] = hw_cur
    return default_mode


def save_eq_mode(mode_data):
    try:
        locked_write_json(EQ_MODE_FILE, mode_data, ensure_ascii=False)
    except Exception as exc:
        print(f"Warning: Failed to save eq_mode: {exc}", file=sys.stderr)

    updates = {"eqMode": mode_data.get("mode", "hardware")}
    if "software_preset" in mode_data:
        updates["softwareEqPreset"] = mode_data["software_preset"]
    if "hardware_preset" in mode_data:
        updates["hardwareEqPreset"] = mode_data["hardware_preset"]
    update_dms_plugin_fields(updates)


def _clean_sw_profiles(data):
    if not isinstance(data, dict):
        return {}
    clean = {}
    for k, v in data.items():
        if isinstance(v, list) and len(v) == 10:
            clean[k] = [round(max(-15.0, min(15.0, float(x))), 1) for x in v]
        elif isinstance(v, dict):
            clean[k] = v
    return clean


def load_user_software_profiles():
    return _clean_sw_profiles(load_json_safe(SW_PROFILES_FILE))


def save_user_software_profiles(profiles):
    try:
        locked_write_json(SW_PROFILES_FILE, _clean_sw_profiles(profiles), ensure_ascii=False)
    except Exception as exc:
        print(f"Warning: Failed to save software EQ profiles: {exc}", file=sys.stderr)


def load_software_profiles():
    return {**DEFAULT_SW_PROFILES, **load_user_software_profiles()}


def _load_json_dict(path, default):
    d = load_json_safe(path)
    return d if isinstance(d, dict) else dict(default)


def _save_json_dict(path, state, warn_label=None, ensure_ascii=False):
    try:
        locked_write_json(path, state, ensure_ascii=ensure_ascii)
    except Exception as exc:
        if warn_label:
            print(f"Warning: Failed to save {warn_label}: {exc}", file=sys.stderr)


def load_bass_boost():
    return _load_json_dict(BASS_BOOST_FILE, {"enabled": False, "level": 4})


def save_bass_boost(state):
    _save_json_dict(BASS_BOOST_FILE, state)


def load_voice_clarity():
    return _load_json_dict(VOICE_CLARITY_FILE, {"enabled": False, "level": 4})


def save_voice_clarity(state):
    _save_json_dict(VOICE_CLARITY_FILE, state)


def normalize_sound_norm_level(val):
    """Map legacy percentage (16..100%) to 1..15 dB and clamp to [1, 15]."""
    try:
        num = int(round(float(val)))
    except Exception:
        return 8
    if num > 15:
        return max(1, min(15, int(round((num / 100.0) * 15.0))))
    return max(1, min(15, num))


def load_sound_normalization():
    d = _load_json_dict(SOUND_NORM_FILE, {"enabled": False, "level": 8})
    return {
        "enabled": bool(d.get("enabled", False)),
        "level": normalize_sound_norm_level(d.get("level", 8)),
    }


def save_sound_normalization(state):
    _save_json_dict(SOUND_NORM_FILE, state)


def load_air_clarity():
    d = _load_json_dict(AIR_CLARITY_FILE, {"enabled": False, "level": 3})
    return {"enabled": bool(d.get("enabled", False)), "level": _safe_clamped_int(d.get("level", 3), 3, 1, 15)}


def save_air_clarity(state):
    _save_json_dict(AIR_CLARITY_FILE, state)


def load_crossfeed():
    d = _load_json_dict(CROSSFEED_FILE, {"enabled": False})
    return {"enabled": bool(d.get("enabled", False))}


def save_crossfeed(state):
    _save_json_dict(CROSSFEED_FILE, state)


def load_dsp_quality():
    val = read_text_safe(DSP_QUALITY_FILE, "").strip().lower()
    return "hifi" if val == "hifi" else "low-latency"


def save_dsp_quality(mode):
    clean = "hifi" if str(mode).strip().lower() in ("hifi", "hi-fi", "quality", "true-peak") else "low-latency"
    with file_lock(DSP_QUALITY_FILE):
        atomic_write_text(DSP_QUALITY_FILE, clean)
    return clean


def load_pre_limiter_boost():
    d = _load_json_dict(PRE_LIMITER_BOOST_FILE, {"level": 0})
    return {"level": _safe_clamped_int(d.get("level", 0), 0, 0, 12)}


def save_pre_limiter_boost(state):
    _save_json_dict(PRE_LIMITER_BOOST_FILE, {"level": _safe_clamped_int(state.get("level", 0), 0, 0, 12)})


def _safe_clamped_int(val, default, lo, hi):
    try:
        return max(lo, min(hi, int(round(float(val)))))
    except (ValueError, TypeError):
        return default


def load_sidetone():
    d = _load_json_dict(SIDETONE_FILE, DEFAULT_SIDETONE)
    return {
        "enabled": bool(d.get("enabled", False)),
        "level": _safe_clamped_int(d.get("level", 10), 10, 0, 15),
    }


def save_sidetone(state):
    _save_json_dict(SIDETONE_FILE, state, warn_label="sidetone state")


def load_user_mic_profiles():
    data = load_json_safe(MIC_PROFILES_FILE)
    if not isinstance(data, dict):
        return {}
    return {
        k: [round(max(-12.0, min(12.0, float(x))), 1) for x in v]
        for k, v in data.items()
        if isinstance(v, list) and len(v) == 10
    }


def save_user_mic_profiles(profiles):
    _save_json_dict(MIC_PROFILES_FILE, profiles, warn_label="mic EQ profiles")


def load_mic_profiles():
    profiles = dict(DEFAULT_MIC_PROFILES)
    for k, v in load_user_mic_profiles().items():
        profiles[get_canonical_mic_preset(k)] = v
    return profiles


def load_mic_settings():
    d = _load_json_dict(MIC_SETTINGS_FILE, DEFAULT_MIC_SETTINGS)
    raw_preset = str(d.get("eq_preset", DEFAULT_MIC_SETTINGS["eq_preset"])).strip()
    return {
        "gate_enabled": bool(d.get("gate_enabled", False)),
        "gate_threshold": _safe_clamped_int(d.get("gate_threshold", 50), 50, 0, 100),
        "clarity_enabled": bool(d.get("clarity_enabled", False)),
        "norm_enabled": bool(d.get("norm_enabled", False)),
        "eq_preset": get_canonical_mic_preset(raw_preset),
    }


def save_mic_settings(settings):
    _save_json_dict(MIC_SETTINGS_FILE, settings, warn_label="mic settings")


def load_spatial_state():
    d = _load_json_dict(SPATIAL_FILE, {"enabled": False, "profile": "razer_thx"})
    return {
        "enabled": bool(d.get("enabled", False)),
        "profile": d.get("profile", "razer_thx"),
    }


def save_spatial_state(state):
    locked_write_json(SPATIAL_FILE, state, ensure_ascii=False)


def load_language():
    val = read_text_safe(LANGUAGE_FILE, "").strip()
    return val or "auto"


def save_language(lang_code):
    with file_lock(LANGUAGE_FILE):
        atomic_write_text(LANGUAGE_FILE, lang_code)
    update_dms_plugin_fields({"language": lang_code})


def _get_export_entries():
    return {
        "active_preset.txt": (ACTIVE_PRESET_FILE, "text"),
        "air_clarity.json": (AIR_CLARITY_FILE, "json"),
        "audio_target.json": (AUDIO_TARGET_FILE, "json"),
        "bass_boost.json": (BASS_BOOST_FILE, "json"),
        "crossfeed.json": (CROSSFEED_FILE, "json"),
        "dsp_quality.json": (DSP_QUALITY_FILE, "text"),
        "eq_mode.json": (EQ_MODE_FILE, "json"),
        "eq_profiles.json": (PROFILES_FILE, "json"),
        "language.txt": (LANGUAGE_FILE, "text"),
        "mic_eq_profiles.json": (MIC_PROFILES_FILE, "json"),
        "mic_settings.json": (MIC_SETTINGS_FILE, "json"),
        "pre_limiter_boost.json": (PRE_LIMITER_BOOST_FILE, "json"),
        "sidetone.json": (SIDETONE_FILE, "json"),
        "software_eq_profiles.json": (SW_PROFILES_FILE, "json"),
        "sound_normalization.json": (SOUND_NORM_FILE, "json"),
        "spatial.json": (SPATIAL_FILE, "json"),
        "voice_clarity.json": (VOICE_CLARITY_FILE, "json"),
    }


def export_config_backup(dst_path):
    """Export allowlisted RHS config files into a single versioned JSON backup."""
    files = {}
    for key, (path, kind) in _get_export_entries().items():
        if not os.path.exists(path):
            continue
        if kind == "json":
            val = load_json_safe(path)
            if isinstance(val, dict):
                files[key] = val
        else:
            files[key] = read_text_safe(path, "").strip()
    payload = {"schema": "rhs-config-backup", "version": 1, "files": files}
    atomic_write_json(dst_path, payload, ensure_ascii=False)
    return sorted(files.keys())


def _validate_backup_files(payload):
    if not isinstance(payload, dict) or not isinstance(payload.get("files"), dict):
        raise ValueError("Invalid backup format: expected JSON object with 'files' map")
    if payload.get("schema") not in (None, "rhs-config-backup"):
        raise ValueError(f"Unsupported backup schema: {payload.get('schema')}")
    entries = _get_export_entries()
    config_root = os.path.realpath(CONFIG_DIR)
    staged = []
    for key, val in payload["files"].items():
        if key not in entries or "/" in key or "\\" in key or ".." in key:
            raise ValueError(f"Disallowed config key in backup: {key}")
        path, kind = entries[key]
        real_dst = os.path.realpath(path)
        if not real_dst.startswith(config_root + os.sep):
            raise ValueError(f"Refusing to write outside CONFIG_DIR for key: {key}")
        if kind == "json" and not isinstance(val, dict):
            raise ValueError(f"Expected JSON object for key: {key}")
        if kind == "text" and (not isinstance(val, str) or "\x00" in val):
            raise ValueError(f"Expected clean string for key: {key}")
        staged.append((key, path, kind, val))
    return staged


def import_config_backup(src_path):
    """Validate and atomically restore allowlisted RHS config files from a JSON backup."""
    if not os.path.exists(src_path):
        raise FileNotFoundError(f"Backup file not found: {src_path}")
    with open(src_path, "r", encoding="utf-8") as f:
        payload = json.load(f)
    staged = _validate_backup_files(payload)
    restored = []
    for key, path, kind, val in staged:
        with file_lock(path):
            if kind == "json":
                atomic_write_json(path, val, ensure_ascii=False)
            else:
                atomic_write_text(path, val.strip())
        restored.append(key)
    return sorted(restored)
