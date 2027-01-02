"""Bidirectional PipeWire volume/mute sync, hotplug routing, sync orchestration, and status query."""

import os
import re
import shutil
import subprocess
import sys
import time

from .constants import (
    ACTIVE_HRIR,
    AUDIO_TARGET_FILE,
    CONFIG_DIR,
    HRIR_DIR,
    SPATIAL_PROFILES,
    SPATIAL_SINK_NAME,
    VALID_LANGUAGES,
    get_software_profile_bands,
    get_software_profile_parametric,
    get_software_profile_preamp,
)
from .devices import (
    detect_blackshark_device,
    get_blackshark_sink_name,
    get_blackshark_source_name,
    read_sys_power_supply_battery,
    reset_device_cache,
)
from .distro import get_system_check
from .easyeffects import ensure_easyeffects_device_binding
from .eq import apply_output_dsp, cmd_eq_preset
from .hid import cmd_dnd, cmd_led, cmd_sleep, query_register, raw_write_hardware_bands
from .mic import apply_mic_settings, cmd_sidetone, is_sidetone_loopback_running
from .runtime import ensure_runtime_environment, ensure_volume_sync_service_running
from .spatial import (
    _spatial_disable,
    _spatial_enable,
    apply_default_sink,
    ensure_spatial_out_linked_to_easyeffects,
    get_current_default_sink,
    get_sink_volume_percent,
    get_sinks_volume_mute_map,
    get_spatial_status,
    is_sink_available,
    is_sink_muted,
    is_spatial_sink_available,
    is_spatial_service_running,
    list_spatial_profiles,
    set_sink_muted,
    set_sink_volume_percent,
    spatial_conf_needs_gain_update,
    cmd_spatial_profile,
)
from .storage import (
    get_active_preset_name,
    get_dms_plugin_settings,
    load_air_clarity,
    load_audio_target,
    load_bass_boost,
    load_crossfeed,
    load_dsp_quality,
    load_eq_mode,
    load_language,
    load_mic_profiles,
    load_mic_settings,
    load_pre_limiter_boost,
    load_profiles,
    load_sidetone,
    load_software_profiles,
    load_sound_normalization,
    load_spatial_state,
    load_voice_clarity,
    save_audio_target,
    save_language,
)

# Minimum interval (seconds) between redundant source-new routing checks.
HOTPLUG_DEBOUNCE_SECONDS = 1.5


def sync_audio_routing_on_hotplug(hw_sink):
    """Keep EasyEffects, Spatial 7.1, and default mic source bound across 2.4GHz <-> USB swaps."""
    try:
        hw_src = get_blackshark_source_name()

        def _reapply():
            apply_output_dsp()
            apply_mic_settings()

        ensure_easyeffects_device_binding(hw_sink, hw_src, on_restarted=_reapply)

        out = subprocess.check_output(["pw-link", "-io"], stderr=subprocess.DEVNULL, text=True, timeout=3)
        if hw_sink and f"{hw_sink}:playback_FL" in out and "ee_soe_output_level:output_FL" in out:
            subprocess.run(["pw-link", "ee_soe_output_level:output_FL", f"{hw_sink}:playback_FL"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
            subprocess.run(["pw-link", "ee_soe_output_level:output_FR", f"{hw_sink}:playback_FR"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
        if is_spatial_service_running():
            ensure_spatial_out_linked_to_easyeffects()
        if hw_src:
            try:
                cur_src = subprocess.check_output(["pactl", "get-default-source"], stderr=subprocess.DEVNULL, text=True, timeout=3).strip()
                if any(k in cur_src.lower() for k in ("blackshark", "kraken", "razer")) and cur_src != hw_src:
                    subprocess.run(["pactl", "set-default-source", hw_src], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
            except Exception:
                pass
    except Exception:
        pass


def cmd_audio_target(sink_arg, source_arg=None):
    import json

    saved = save_audio_target(sink_arg, source_arg)
    hw_sink = get_blackshark_sink_name()
    sync_audio_routing_on_hotplug(hw_sink)
    print(json.dumps({"success": True, "current": saved, "resolved_sink": hw_sink}, ensure_ascii=False))


def cmd_language(lang_code=None):
    if lang_code is None or not str(lang_code).strip():
        print(load_language())
        return
    clean = str(lang_code).strip()
    if clean not in VALID_LANGUAGES:
        clean = "auto"
    save_language(clean)
    print(clean)


def _populate_hid_status(fd, status):
    r_bat = query_register(fd, 0x21, timeout=0.12)
    if not r_bat:
        status["connected"] = False
        r_led = query_register(fd, 0x66, domain=0x00, timeout=0.08)
        if r_led:
            status["led_mode"] = r_led[13]
        return
    status["connected"], status["battery"] = True, r_bat[13]
    for reg, key, conv in ((0x2A, "charging", bool), (0x2C, "sleep_minutes", int), (0x27, "dnd", bool)):
        if (r := query_register(fd, reg, timeout=0.08)):
            status[key] = conv(r[13])
    if (r := query_register(fd, 0x66, domain=0x00, timeout=0.08)):
        status["led_mode"] = r[13]
    if (r := query_register(fd, 0x13, timeout=0.08)):
        pid = r[13]
        status["preset_id"] = pid
        base = {0x00: "flat", 0x07: "game", 0x08: "music", 0x09: "movie", 0xFF: "custom"}.get(pid, f"0x{pid:02x}")
        status["preset_name"] = (get_active_preset_name() or "custom") if pid == 0xFF else base
    if (r := query_register(fd, 0x15, timeout=0.08)):
        status["eq_bands"] = [r[13 + i] if r[13 + i] <= 127 else r[13 + i] - 256 for i in range(10)]


def _populate_software_and_eq_status(status, caps):
    status["profiles"] = list(load_profiles().keys())
    status["bass_boost"], status["voice_clarity"], status["sound_normalization"] = (
        load_bass_boost(), load_voice_clarity(), load_sound_normalization(),
    )
    status["air_clarity"], status["crossfeed"], status["dsp_quality"], status["pre_limiter_boost"] = (
        load_air_clarity(), load_crossfeed(), load_dsp_quality(), load_pre_limiter_boost(),
    )
    eq_mode_info = load_eq_mode()
    status["eq_mode"] = eq_mode_info.get("mode", "hardware") if caps.get("hw_eq", False) else "software"
    status["active_software_preset"] = eq_mode_info.get("software_preset", "AutoEQ (Harman Studio)")
    sw_profiles = load_software_profiles()
    status["software_profiles"] = list(sw_profiles.keys())
    sw_cur = sw_profiles.get(status["active_software_preset"], [0.0] * 10)
    status["software_eq_bands"] = get_software_profile_bands(sw_cur)
    status["software_eq_preamp"] = get_software_profile_preamp(sw_cur)
    status["software_eq_parametric"] = get_software_profile_parametric(sw_cur)


def get_status(fd, dev_info=None):
    """Gather complete device, HID, EQ, mic, spatial, and system-check status."""
    dev_info = dev_info or detect_blackshark_device()
    caps = dict(dev_info.get("capabilities", {}))
    status = {
        "device": {
            "id": dev_info.get("id", "blackshark"), "series": dev_info.get("series", "blackshark"),
            "name": dev_info.get("name", "Razer BlackShark"), "vid": dev_info.get("vid", ""),
            "pid": dev_info.get("pid", ""), "transport": dev_info.get("transport", ""),
            "protocol": dev_info.get("protocol", "none"), "present": bool(dev_info.get("present", False)),
            "capabilities": caps,
        }
    }
    if bool(fd) and dev_info.get("protocol") == "v2_hs_hid":
        _populate_hid_status(fd, status)
    elif dev_info.get("present", False) and caps.get("battery", False):
        ps_ok, ps_cap, ps_chg = read_sys_power_supply_battery()
        status["connected"] = True
        if ps_ok:
            status["battery"], status["charging"] = ps_cap, ps_chg
    else:
        status["connected"] = bool(dev_info.get("present", False))
    _populate_software_and_eq_status(status, caps)
    custom_name = get_active_preset_name()
    if custom_name and "preset_name" not in status:
        status["preset_name"] = custom_name
    st_saved = load_sidetone()
    status["sidetone_enabled"] = is_sidetone_loopback_running() or st_saved["enabled"]
    status["sidetone_level"] = st_saved["level"]
    status["mic"], status["mic_profiles"] = load_mic_settings(), list(load_mic_profiles().keys())
    status["spatial"], status["spatial_profiles"] = get_spatial_status(), list_spatial_profiles()
    status["audio_target"], status["system_check"] = load_audio_target(), get_system_check(dev_info)
    status["audio_warnings"] = {
        "sinks_over_100": sorted(
            name for name, (vol, _muted) in get_sinks_volume_mute_map().items() if vol is not None and vol > 100
        )
    }
    return status


def _sync_hid_preferences(fd, caps):
    bs_cfg = get_dms_plugin_settings()
    if not bs_cfg:
        return
    if caps.get("dongle_led", False) and str(bs_cfg.get("dongleLed", "")).strip() in ("0", "1", "2", "3"):
        target_led = int(str(bs_cfg["dongleLed"]).strip())
        r_led = query_register(fd, 0x66, domain=0x00, timeout=0.08)
        if r_led is None or r_led[13] != target_led:
            cmd_led(fd, str(target_led))
    if not query_register(fd, 0x21, timeout=0.08):
        return
    if caps.get("sleep_timer", False):
        sleep_val, target_sleep = bs_cfg.get("sleepMinutes"), None
        if sleep_val == "custom":
            try:
                target_sleep = max(1, min(255, int(bs_cfg.get("customSleepMinutes", 25))))
            except Exception:
                pass
        elif sleep_val is not None and str(sleep_val).strip().isdigit():
            target_sleep = max(0, min(255, int(str(sleep_val).strip())))
        if target_sleep is not None and ((r_s := query_register(fd, 0x2C, timeout=0.08)) is None or r_s[13] != target_sleep):
            cmd_sleep(fd, target_sleep)
    if caps.get("dnd", False) and "dndMode" in bs_cfg:
        target_dnd = 1 if bool(bs_cfg["dndMode"]) else 0
        if (r_d := query_register(fd, 0x27, timeout=0.08)) is None or r_d[13] != target_dnd:
            cmd_dnd(fd, "on" if target_dnd else "off")


def _sync_spatial_on_restore(sp):
    """Reconcile spatial profile, gain, and service state without redundant restarts."""
    prof = str(sp.get("profile") or "").lower().strip()
    want_on = bool(sp.get("enabled", False))
    target_wav, expected_gain = None, 1.0
    if prof in SPATIAL_PROFILES:
        target_wav = os.path.join(HRIR_DIR, SPATIAL_PROFILES[prof]["file"])
        expected_gain = SPATIAL_PROFILES[prof].get("gain", 1.0)
    elif prof and re.fullmatch(r"[A-Za-z0-9._-]+", prof) and ".." not in prof:
        hrir_root = os.path.realpath(HRIR_DIR)
        cand = os.path.realpath(os.path.join(hrir_root, f"{prof}.wav"))
        target_wav = cand if cand.startswith(hrir_root + os.sep) else None
    wav_ok = bool(
        target_wav and os.path.exists(target_wav) and os.path.exists(ACTIVE_HRIR)
        and os.path.realpath(ACTIVE_HRIR) == os.path.realpath(target_wav)
    )
    gain_ok = not spatial_conf_needs_gain_update(os.path.join(CONFIG_DIR, "spatial-7.1.conf"), expected_gain)
    if target_wav and os.path.exists(target_wav) and (not wav_ok or not gain_ok):
        cmd_spatial_profile(prof)
    cur_on = get_current_default_sink() == SPATIAL_SINK_NAME
    if want_on and (not cur_on or not is_spatial_service_running()):
        _spatial_enable(sp, reload_dsp=False)
    elif not want_on and cur_on:
        _spatial_disable(sp, reload_dsp=False)
    elif want_on:
        ensure_spatial_out_linked_to_easyeffects()


def cmd_sync(fd):
    """Restore and synchronize all saved hardware and DSP settings."""
    ensure_runtime_environment()
    dev_info = detect_blackshark_device()
    caps, mode_info = dev_info.get("capabilities", {}), load_eq_mode()
    eq_mode = mode_info.get("mode", "hardware") if caps.get("hw_eq", False) else "software"
    active_preset = mode_info.get("software_preset", "AutoEQ (Harman Studio)") if eq_mode == "software" else (get_active_preset_name() or "AutoEQ (Harman)")
    for label, fn in [
        ("spatial audio", lambda: _sync_spatial_on_restore(load_spatial_state())),
        ("output DSP", apply_output_dsp),
        ("active EQ", lambda: (raw_write_hardware_bands(fd, [0] * 10) if eq_mode == "software" else cmd_eq_preset(fd, active_preset)) if (fd and caps.get("hw_eq", False)) else None),
        ("sidetone", lambda: (lambda st: cmd_sidetone(fd, "on", str(st.get("level", 10))) if st.get("enabled") else cmd_sidetone(fd, "off"))(load_sidetone())),
    ]:
        try:
            fn()
        except Exception as exc:
            print(f"Warning: Failed to sync {label}: {exc}", file=sys.stderr)
    try:
        from .constants import MIC_SETTINGS_FILE
        from .storage import load_json_safe, load_mic_settings, save_mic_settings
        raw_ms, norm_ms = load_json_safe(MIC_SETTINGS_FILE), load_mic_settings()
        if isinstance(raw_ms, dict) and raw_ms.get("eq_preset") != norm_ms.get("eq_preset"):
            save_mic_settings(norm_ms)
        apply_mic_settings()
    except Exception as exc:
        print(f"Warning: Failed to sync mic settings: {exc}", file=sys.stderr)
    if fd and dev_info.get("protocol") == "v2_hs_hid":
        try:
            _sync_hid_preferences(fd, caps)
        except Exception as exc:
            print(f"Warning: Failed to sync dongle/headset hardware settings: {exc}", file=sys.stderr)
    try:
        ensure_volume_sync_service_running()
    except Exception:
        pass
    print(f"OK: Hardware & DSP settings synchronized (Active EQ: {active_preset})")


def should_handle_subscribe_event(line):
    """Classify relevant PipeWire pactl subscribe lines into (is_sink_evt, is_source_new_evt)."""
    low = line.lower()
    is_sink_evt = ("on sink " in low or low.endswith("on sink")) and ("sink-input" not in low) and any(op in low for op in ("change", "new", "remove"))
    is_source_evt = ("on source " in low or low.endswith("on source")) and ("new" in low) and ("source-output" not in low)
    return is_sink_evt, is_source_evt


def _handle_hw_hotplug(hw_sink):
    reset_device_cache()
    new_hw = get_blackshark_sink_name()
    if not new_hw or new_hw == hw_sink:
        return hw_sink, None
    time.sleep(0.5)
    sync_audio_routing_on_hotplug(new_hw)
    sp_state = load_spatial_state()
    if sp_state.get("enabled", False) and is_spatial_sink_available():
        apply_default_sink(SPATIAL_SINK_NAME)
    elif is_sink_available("easyeffects_sink"):
        apply_default_sink("easyeffects_sink")
    def_sink = get_current_default_sink()
    if def_sink not in (SPATIAL_SINK_NAME, "easyeffects_sink"):
        return new_hw, None
    virt_vol, virt_mute = get_sink_volume_percent(def_sink), is_sink_muted(def_sink)
    if virt_vol is None:
        return new_hw, None
    set_sink_volume_percent(new_hw, virt_vol)
    set_sink_muted(new_hw, virt_mute)
    return new_hw, (virt_vol, virt_mute, time.monotonic() + 0.15)


def _sync_step_state(hw_sink, def_sink, state, now, snap=None):
    if snap is not None and hw_sink in snap and def_sink in snap:
        cur_hw_vol, cur_hw_mute = snap[hw_sink]
        cur_v_vol, cur_v_mute = snap[def_sink]
    else:
        cur_hw_vol, cur_hw_mute = get_sink_volume_percent(hw_sink), is_sink_muted(hw_sink)
        cur_v_vol, cur_v_mute = get_sink_volume_percent(def_sink), is_sink_muted(def_sink)
    if cur_hw_vol is None or cur_v_vol is None:
        return state, 0.0
    if (state[0] is not None and abs(cur_hw_vol - state[0]) >= 1) or (cur_hw_mute != state[1]):
        if cur_hw_vol != cur_v_vol or cur_hw_mute != cur_v_mute:
            set_sink_volume_percent(def_sink, cur_hw_vol)
            if cur_hw_mute != cur_v_mute:
                set_sink_muted(def_sink, cur_hw_mute)
            return (cur_hw_vol, cur_hw_mute, cur_hw_vol, cur_hw_mute), now + 0.08
    if (state[2] is not None and abs(cur_v_vol - state[2]) >= 1) or (cur_v_mute != state[3]):
        if cur_v_vol != cur_hw_vol or cur_v_mute != cur_hw_mute:
            set_sink_volume_percent(hw_sink, cur_v_vol)
            if cur_v_mute != cur_hw_mute:
                set_sink_muted(hw_sink, cur_v_mute)
            return (cur_v_vol, cur_v_mute, cur_v_vol, cur_v_mute), now + 0.08
    return (cur_hw_vol, cur_hw_mute, cur_v_vol, cur_v_mute), 0.0


def _process_subscribe_line(line, hw_sink, state, mtime, hotplug_ts, now):
    is_sink_evt, is_src_evt = should_handle_subscribe_event(line)
    cur_mtime = os.path.getmtime(AUDIO_TARGET_FILE) if os.path.exists(AUDIO_TARGET_FILE) else 0.0
    target_changed = cur_mtime != mtime
    if target_changed:
        mtime = cur_mtime
        reset_device_cache()
    if is_src_evt and not target_changed:
        if now - hotplug_ts >= HOTPLUG_DEBOUNCE_SECONDS:
            hotplug_ts = now
            reset_device_cache()
            sync_audio_routing_on_hotplug(hw_sink)
        if not is_sink_evt:
            return hw_sink, state, mtime, hotplug_ts, 0.0
    snap = get_sinks_volume_mute_map()
    if hw_sink not in snap or snap[hw_sink][0] is None or target_changed or "new" in line or "remove" in line:
        hw_sink, mirrored = _handle_hw_hotplug(hw_sink)
        if mirrored is not None:
            v, m, ign = mirrored
            return hw_sink, (v, m, v, m), mtime, time.monotonic(), ign
        snap = get_sinks_volume_mute_map()
    def_sink = get_current_default_sink()
    if def_sink in (SPATIAL_SINK_NAME, "easyeffects_sink"):
        state, next_ignore = _sync_step_state(hw_sink, def_sink, state, now, snap=snap)
        return hw_sink, state, mtime, hotplug_ts, next_ignore
    return hw_sink, state, mtime, hotplug_ts, 0.0


def _run_subscribe_loop(hw_sink, state, mtime, hotplug_ts):
    proc = subprocess.Popen(["pactl", "subscribe"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
    ignore_until = 0.0
    try:
        assert proc.stdout is not None
        for line in proc.stdout:
            is_sink_evt, is_src_evt = should_handle_subscribe_event(line)
            if (not is_sink_evt and not is_src_evt) or (now := time.monotonic()) < ignore_until:
                continue
            hw_sink, state, mtime, hotplug_ts, next_ignore = _process_subscribe_line(line, hw_sink, state, mtime, hotplug_ts, now)
            if next_ignore:
                ignore_until = next_ignore
        return hw_sink, state
    finally:
        if proc.poll() is None:
            try:
                proc.terminate()
                proc.wait(timeout=1)
            except Exception:
                pass


def _sync_initial_volume_state():
    hw_sink = get_blackshark_sink_name()
    sync_audio_routing_on_hotplug(hw_sink)
    def_sink, l_hw_v, l_hw_m = get_current_default_sink(), get_sink_volume_percent(hw_sink), is_sink_muted(hw_sink)
    if def_sink in (SPATIAL_SINK_NAME, "easyeffects_sink") and l_hw_v is not None:
        set_sink_volume_percent(def_sink, l_hw_v)
        set_sink_muted(def_sink, l_hw_m)
    l_v_v = get_sink_volume_percent(def_sink) if def_sink else l_hw_v
    l_v_m = is_sink_muted(def_sink) if def_sink else l_hw_m
    return hw_sink, (l_hw_v, l_hw_m, l_v_v, l_v_m)


def cmd_volume_sync():
    """Bidirectional volume/mute sync and hotplug routing daemon between physical and virtual sinks."""
    hw_sink, state = _sync_initial_volume_state()
    while True:
        if not shutil.which("pactl"):
            time.sleep(5.0)
            continue
        try:
            mtime = os.path.getmtime(AUDIO_TARGET_FILE) if os.path.exists(AUDIO_TARGET_FILE) else 0.0
            hw_sink, state = _run_subscribe_loop(hw_sink, state, mtime, time.monotonic())
        except Exception:
            hw_sink, state = _sync_initial_volume_state()
        time.sleep(1.5)
