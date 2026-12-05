"""Locked atomic JSON/text persistence and dual-store synchronization with DMS."""

from contextlib import contextmanager
import fcntl
import json
import os
import sys
import tempfile

from .constants import (
    ACTIVE_PRESET_FILE,
    AUDIO_TARGET_FILE,
    BASS_BOOST_FILE,
    CONFIG_DIR,
    DEFAULT_MIC_PROFILES,
    DEFAULT_MIC_SETTINGS,
    DEFAULT_PROFILES,
    DEFAULT_SIDETONE,
    DEFAULT_SW_PROFILES,
    EQ_MODE_FILE,
    LANGUAGE_FILE,
    MIC_PROFILES_FILE,
    MIC_SETTINGS_FILE,
    PLUGIN_ID,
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


def update_dms_preset_list(cfg_key, imported_items, is_factory_fn, include_preamp=False):
    """Upsert imported or synced EQ presets into a DMS settings list property."""
    def _apply(plugin_cfg):
        cfg = list(plugin_cfg.get(cfg_key, []) or [])
        changed = False
        for imp in imported_items:
            imp_name = imp["name"].strip()
            bands = list(imp["bands"])
            preamp = imp.get("preamp", 0.0)
            parametric = imp.get("parametric_bands") or imp.get("parametricBands") or []

            matched = False
            for item in cfg:
                if not isinstance(item, dict):
                    continue
                if str(item.get("id", "")).lower().strip() == imp_name.lower():
                    if item.get("bands") != bands:
                        item["bands"] = bands
                        changed = True
                    if include_preamp:
                        if item.get("preamp") != preamp:
                            item["preamp"] = preamp
                            changed = True
                        if parametric and item.get("parametricBands") != parametric:
                            item["parametricBands"] = parametric
                            changed = True
                    if not item.get("builtin", False) and item.get("defaultBands") != bands:
                        item["defaultBands"] = list(bands)
                        changed = True
                    matched = True
                    break

            if not matched and not is_factory_fn(imp_name):
                entry = {
                    "id": imp_name,
                    "label": imp_name,
                    "visible": True,
                    "builtin": False,
                    "bands": bands,
                    "defaultBands": list(bands),
                }
                if include_preamp:
                    entry["preamp"] = preamp
                    if parametric:
                        entry["parametricBands"] = parametric
                cfg.append(entry)
                changed = True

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


def load_user_profiles():
    user_p = load_json_safe(PROFILES_FILE)
    if not isinstance(user_p, dict):
        return {}
    clean = {}
    for k, v in user_p.items():
        if is_factory_preset(k) and (k in DEFAULT_PROFILES and DEFAULT_PROFILES[k] == v):
            continue
        if str(k).lower().strip() == "voice clarity":
            continue
        if isinstance(v, list) and len(v) == 10:
            clean[k] = v
    return clean


def load_profiles():
    os.makedirs(CONFIG_DIR, exist_ok=True)
    profiles = dict(DEFAULT_PROFILES)
    profiles.update(load_user_profiles())
    return profiles


def save_user_profiles(user_profiles):
    clean = {}
    for k, v in user_profiles.items():
        if is_factory_preset(k) and (k in DEFAULT_PROFILES and DEFAULT_PROFILES[k] == v):
            continue
        if str(k).lower().strip() == "voice clarity":
            continue
        if isinstance(v, list) and len(v) == 10:
            clean[k] = v
    locked_write_json(PROFILES_FILE, clean, ensure_ascii=False)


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


def load_user_software_profiles():
    data = load_json_safe(SW_PROFILES_FILE)
    if not isinstance(data, dict):
        return {}
    clean = {}
    for k, v in data.items():
        if isinstance(v, list) and len(v) == 10:
            clean[k] = [round(max(-15.0, min(15.0, float(x))), 1) for x in v]
        elif isinstance(v, dict):
            clean[k] = v
    return clean


def save_user_software_profiles(profiles):
    try:
        clean = {}
        for k, v in profiles.items():
            if isinstance(v, list) and len(v) == 10:
                clean[k] = [round(max(-15.0, min(15.0, float(x))), 1) for x in v]
            elif isinstance(v, dict):
                clean[k] = v
        locked_write_json(SW_PROFILES_FILE, clean, ensure_ascii=False)
    except Exception as exc:
        print(f"Warning: Failed to save software EQ profiles: {exc}", file=sys.stderr)


def load_software_profiles():
    profiles = dict(DEFAULT_SW_PROFILES)
    profiles.update(load_user_software_profiles())
    return profiles


def load_bass_boost():
    d = load_json_safe(BASS_BOOST_FILE)
    if isinstance(d, dict):
        return d
    return {"enabled": False, "level": 4}


def save_bass_boost(state):
    try:
        locked_write_json(BASS_BOOST_FILE, state)
    except Exception:
        pass


def load_voice_clarity():
    d = load_json_safe(VOICE_CLARITY_FILE)
    if isinstance(d, dict):
        return d
    return {"enabled": False, "level": 4}


def save_voice_clarity(state):
    try:
        locked_write_json(VOICE_CLARITY_FILE, state)
    except Exception:
        pass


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
    d = load_json_safe(SOUND_NORM_FILE)
    if isinstance(d, dict):
        return {
            "enabled": bool(d.get("enabled", False)),
            "level": normalize_sound_norm_level(d.get("level", 8)),
        }
    return {"enabled": False, "level": 8}


def save_sound_normalization(state):
    try:
        locked_write_json(SOUND_NORM_FILE, state)
    except Exception:
        pass


def load_sidetone():
    d = load_json_safe(SIDETONE_FILE)
    if isinstance(d, dict):
        return {
            "enabled": bool(d.get("enabled", False)),
            "level": max(0, min(15, int(d.get("level", 10)))),
        }
    return dict(DEFAULT_SIDETONE)


def save_sidetone(state):
    try:
        locked_write_json(SIDETONE_FILE, state)
    except Exception as exc:
        print(f"Warning: Failed to save sidetone state: {exc}", file=sys.stderr)


def load_user_mic_profiles():
    data = load_json_safe(MIC_PROFILES_FILE)
    if not isinstance(data, dict):
        return {}
    clean = {}
    for k, v in data.items():
        if isinstance(v, list) and len(v) == 10:
            clean[k] = [round(max(-12.0, min(12.0, float(x))), 1) for x in v]
    return clean


def save_user_mic_profiles(profiles):
    try:
        locked_write_json(MIC_PROFILES_FILE, profiles, ensure_ascii=False)
    except Exception as exc:
        print(f"Warning: Failed to save mic EQ profiles: {exc}", file=sys.stderr)


def load_mic_profiles():
    profiles = dict(DEFAULT_MIC_PROFILES)
    for k, v in load_user_mic_profiles().items():
        profiles[get_canonical_mic_preset(k)] = v
    return profiles


def load_mic_settings():
    d = load_json_safe(MIC_SETTINGS_FILE)
    if isinstance(d, dict):
        raw_preset = str(d.get("eq_preset", DEFAULT_MIC_SETTINGS["eq_preset"])).strip()
        return {
            "gate_enabled": bool(d.get("gate_enabled", False)),
            "gate_threshold": max(0, min(100, int(d.get("gate_threshold", 50)))),
            "clarity_enabled": bool(d.get("clarity_enabled", False)),
            "norm_enabled": bool(d.get("norm_enabled", False)),
            "eq_preset": get_canonical_mic_preset(raw_preset),
        }
    return dict(DEFAULT_MIC_SETTINGS)


def save_mic_settings(settings):
    try:
        locked_write_json(MIC_SETTINGS_FILE, settings, ensure_ascii=False)
    except Exception as exc:
        print(f"Warning: Failed to save mic settings: {exc}", file=sys.stderr)


def load_spatial_state():
    d = load_json_safe(SPATIAL_FILE)
    if isinstance(d, dict):
        return {
            "enabled": bool(d.get("enabled", False)),
            "profile": d.get("profile", "razer_thx"),
        }
    return {"enabled": False, "profile": "razer_thx"}


def save_spatial_state(state):
    locked_write_json(SPATIAL_FILE, state, ensure_ascii=False)


def load_language():
    val = read_text_safe(LANGUAGE_FILE, "").strip()
    return val or "auto"


def save_language(lang_code):
    with file_lock(LANGUAGE_FILE):
        atomic_write_text(LANGUAGE_FILE, lang_code)
    update_dms_plugin_fields({"language": lang_code})
