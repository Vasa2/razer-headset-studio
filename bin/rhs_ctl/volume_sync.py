"""Bidirectional PipeWire volume/mute sync, hotplug routing, sync orchestration, and status query."""

import os
import subprocess
import sys
import time

from .constants import (
    AUDIO_TARGET_FILE,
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
    apply_default_sink,
    ensure_spatial_out_linked_to_easyeffects,
    get_current_default_sink,
    get_sink_volume_percent,
    get_spatial_status,
    is_sink_available,
    is_sink_muted,
    is_spatial_sink_available,
    is_spatial_service_running,
    list_spatial_profiles,
    set_sink_muted,
    set_sink_volume_percent,
    cmd_spatial,
    cmd_spatial_profile,
)
from .storage import (
    get_active_preset_name,
    get_dms_plugin_settings,
    load_audio_target,
    load_bass_boost,
    load_eq_mode,
    load_language,
    load_mic_profiles,
    load_mic_settings,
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

        out = subprocess.check_output(["pw-link", "-io"], stderr=subprocess.DEVNULL, text=True)
        if hw_sink and f"{hw_sink}:playback_FL" in out and "ee_soe_output_level:output_FL" in out:
            subprocess.run(["pw-link", "ee_soe_output_level:output_FL", f"{hw_sink}:playback_FL"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
            subprocess.run(["pw-link", "ee_soe_output_level:output_FR", f"{hw_sink}:playback_FR"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if is_spatial_service_running():
            ensure_spatial_out_linked_to_easyeffects()
        if hw_src:
            try:
                cur_src = subprocess.check_output(["pactl", "get-default-source"], stderr=subprocess.DEVNULL, text=True).strip()
                if any(k in cur_src.lower() for k in ("blackshark", "kraken", "razer")) and cur_src != hw_src:
                    subprocess.run(["pactl", "set-default-source", hw_src], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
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


def get_status(fd, dev_info=None):
    if dev_info is None:
        dev_info = detect_blackshark_device()
    caps = dict(dev_info.get("capabilities", {}))

    status = {
        "device": {
            "id": dev_info.get("id", "blackshark"),
            "series": dev_info.get("series", "blackshark"),
            "name": dev_info.get("name", "Razer BlackShark"),
            "vid": dev_info.get("vid", ""),
            "pid": dev_info.get("pid", ""),
            "transport": dev_info.get("transport", ""),
            "protocol": dev_info.get("protocol", "none"),
            "present": bool(dev_info.get("present", False)),
            "capabilities": caps,
        }
    }

    has_v2_hs_hid = bool(fd) and dev_info.get("protocol") == "v2_hs_hid"
    if has_v2_hs_hid:
        r = query_register(fd, 0x21, timeout=0.12)
        if r:
            status["connected"] = True
            status["battery"] = r[13]
        else:
            status["connected"] = False
            r_led = query_register(fd, 0x66, domain=0x00, timeout=0.08)
            if r_led:
                status["led_mode"] = r_led[13]
    else:
        if dev_info.get("present", False) and caps.get("battery", False):
            ps_ok, ps_cap, ps_chg = read_sys_power_supply_battery()
            status["connected"] = True
            if ps_ok:
                status["battery"] = ps_cap
                status["charging"] = ps_chg
        else:
            status["connected"] = bool(dev_info.get("present", False))

    if has_v2_hs_hid and status["connected"]:
        r = query_register(fd, 0x2A, timeout=0.08)
        if r:
            status["charging"] = bool(r[13])
        r = query_register(fd, 0x2C, timeout=0.08)
        if r:
            status["sleep_minutes"] = r[13]
        r = query_register(fd, 0x27, timeout=0.08)
        if r:
            status["dnd"] = bool(r[13])
        r = query_register(fd, 0x66, domain=0x00, timeout=0.08)
        if r:
            status["led_mode"] = r[13]

        r = query_register(fd, 0x13, timeout=0.08)
        if r:
            preset_id = r[13]
            name_map = {0x00: "flat", 0x07: "game", 0x08: "music", 0x09: "movie", 0xFF: "custom"}
            status["preset_id"] = preset_id
            base_name = name_map.get(preset_id, f"0x{preset_id:02x}")
            if preset_id == 0xFF:
                custom_name = get_active_preset_name()
                status["preset_name"] = custom_name if custom_name else "custom"
            else:
                status["preset_name"] = base_name

        r = query_register(fd, 0x15, timeout=0.08)
        if r:
            status["eq_bands"] = [r[13 + i] if r[13 + i] <= 127 else r[13 + i] - 256 for i in range(10)]

    profiles = load_profiles()
    status["profiles"] = list(profiles.keys())
    status["bass_boost"] = load_bass_boost()
    status["voice_clarity"] = load_voice_clarity()
    status["sound_normalization"] = load_sound_normalization()
    eq_mode_info = load_eq_mode()
    status["eq_mode"] = eq_mode_info.get("mode", "hardware") if caps.get("hw_eq", False) else "software"
    status["active_software_preset"] = eq_mode_info.get("software_preset", "AutoEQ (Harman Studio)")
    sw_profiles = load_software_profiles()
    status["software_profiles"] = list(sw_profiles.keys())
    sw_cur = sw_profiles.get(status["active_software_preset"], [0.0] * 10)
    status["software_eq_bands"] = get_software_profile_bands(sw_cur)
    status["software_eq_preamp"] = get_software_profile_preamp(sw_cur)
    status["software_eq_parametric"] = get_software_profile_parametric(sw_cur)

    custom_name = get_active_preset_name()
    if custom_name and "preset_name" not in status:
        status["preset_name"] = custom_name

    st_saved = load_sidetone()
    status["sidetone_enabled"] = is_sidetone_loopback_running() or st_saved["enabled"]
    status["sidetone_level"] = st_saved["level"]
    status["mic"] = load_mic_settings()
    status["mic_profiles"] = list(load_mic_profiles().keys())
    status["spatial"] = get_spatial_status()
    status["spatial_profiles"] = list_spatial_profiles()
    status["audio_target"] = load_audio_target()
    status["system_check"] = get_system_check(dev_info)
    return status


def cmd_sync(fd):
    """Restore and synchronize all saved hardware and DSP settings."""
    ensure_runtime_environment()
    try:
        apply_output_dsp()
    except Exception as exc:
        print(f"Warning: Failed to apply output DSP: {exc}", file=sys.stderr)

    dev_info = detect_blackshark_device()
    caps = dev_info.get("capabilities", {})
    mode_info = load_eq_mode()
    eq_mode = mode_info.get("mode", "hardware") if caps.get("hw_eq", False) else "software"
    active_preset = (
        mode_info.get("software_preset", "AutoEQ (Harman Studio)")
        if eq_mode == "software"
        else (get_active_preset_name() or "AutoEQ (Harman)")
    )
    if fd and caps.get("hw_eq", False):
        try:
            if eq_mode == "software":
                raw_write_hardware_bands(fd, [0] * 10)
            else:
                cmd_eq_preset(fd, active_preset)
        except Exception as exc:
            print(f"Warning: Failed to apply active EQ mode '{eq_mode}': {exc}", file=sys.stderr)

    try:
        st = load_sidetone()
        if st.get("enabled", False):
            cmd_sidetone(fd, "on", str(st.get("level", 10)))
        else:
            cmd_sidetone(fd, "off")
    except Exception as exc:
        print(f"Warning: Failed to sync sidetone: {exc}", file=sys.stderr)

    try:
        sp = load_spatial_state()
        if sp.get("profile"):
            cmd_spatial_profile(sp["profile"])
        cmd_spatial("on" if sp.get("enabled", False) else "off")
    except Exception as exc:
        print(f"Warning: Failed to sync spatial audio: {exc}", file=sys.stderr)

    try:
        from .constants import MIC_SETTINGS_FILE
        from .storage import load_json_safe, load_mic_settings, save_mic_settings

        raw_ms = load_json_safe(MIC_SETTINGS_FILE)
        norm_ms = load_mic_settings()
        if isinstance(raw_ms, dict) and raw_ms.get("eq_preset") != norm_ms.get("eq_preset"):
            save_mic_settings(norm_ms)
        apply_mic_settings()
    except Exception as exc:
        print(f"Warning: Failed to sync mic settings: {exc}", file=sys.stderr)

    if fd and dev_info.get("protocol") == "v2_hs_hid":
        try:
            bs_cfg = get_dms_plugin_settings()
            if bs_cfg:
                if caps.get("dongle_led", False):
                    led_val = bs_cfg.get("dongleLed")
                    if led_val is not None and str(led_val).strip() in ("0", "1", "2", "3"):
                        target_led = int(str(led_val).strip())
                        r_led = query_register(fd, 0x66, domain=0x00, timeout=0.08)
                        if r_led is None or r_led[13] != target_led:
                            cmd_led(fd, str(target_led))

                if query_register(fd, 0x21, timeout=0.08):
                    if caps.get("sleep_timer", False):
                        sleep_val = bs_cfg.get("sleepMinutes")
                        target_sleep = None
                        if sleep_val == "custom":
                            try:
                                target_sleep = max(1, min(255, int(bs_cfg.get("customSleepMinutes", 25))))
                            except Exception:
                                target_sleep = None
                        elif sleep_val is not None and str(sleep_val).strip().isdigit():
                            target_sleep = max(0, min(255, int(str(sleep_val).strip())))
                        if target_sleep is not None:
                            r_sleep = query_register(fd, 0x2C, timeout=0.08)
                            if r_sleep is None or r_sleep[13] != target_sleep:
                                cmd_sleep(fd, target_sleep)

                    if caps.get("dnd", False) and "dndMode" in bs_cfg:
                        target_dnd = 1 if bool(bs_cfg["dndMode"]) else 0
                        r_dnd = query_register(fd, 0x27, timeout=0.08)
                        if r_dnd is None or r_dnd[13] != target_dnd:
                            cmd_dnd(fd, "on" if target_dnd else "off")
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
    is_sink_evt = ("sink" in low) and any(op in low for op in ("change", "new", "remove"))
    is_source_evt = ("source" in low) and ("new" in low) and ("source-output" not in low)
    return is_sink_evt, is_source_evt


def cmd_volume_sync():
    """Bidirectional volume/mute sync and hotplug routing daemon between physical and virtual sinks."""
    hw_sink = get_blackshark_sink_name()
    sync_audio_routing_on_hotplug(hw_sink)

    def_sink = get_current_default_sink()
    last_hw_vol = get_sink_volume_percent(hw_sink)
    last_hw_mute = is_sink_muted(hw_sink)

    if def_sink in (SPATIAL_SINK_NAME, "easyeffects_sink") and last_hw_vol is not None:
        set_sink_volume_percent(def_sink, last_hw_vol)
        set_sink_muted(def_sink, last_hw_mute)

    last_virt_vol = get_sink_volume_percent(def_sink) if def_sink else last_hw_vol
    last_virt_mute = is_sink_muted(def_sink) if def_sink else last_hw_mute

    ignore_until = 0.0
    last_hotplug_sync = time.monotonic()
    last_target_mtime = os.path.getmtime(AUDIO_TARGET_FILE) if os.path.exists(AUDIO_TARGET_FILE) else 0.0

    while True:
        proc = None
        try:
            proc = subprocess.Popen(["pactl", "subscribe"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
            assert proc.stdout is not None
            for line in proc.stdout:
                is_sink_evt, is_src_evt = should_handle_subscribe_event(line)
                if not is_sink_evt and not is_src_evt:
                    continue

                now = time.monotonic()
                if now < ignore_until:
                    continue

                cur_target_mtime = os.path.getmtime(AUDIO_TARGET_FILE) if os.path.exists(AUDIO_TARGET_FILE) else 0.0
                target_changed = cur_target_mtime != last_target_mtime
                if target_changed:
                    last_target_mtime = cur_target_mtime
                    reset_device_cache()

                if is_src_evt and not target_changed:
                    if now - last_hotplug_sync >= HOTPLUG_DEBOUNCE_SECONDS:
                        last_hotplug_sync = now
                        reset_device_cache()
                        sync_audio_routing_on_hotplug(hw_sink)
                    if not is_sink_evt:
                        continue

                cur_hw_vol = get_sink_volume_percent(hw_sink)
                if cur_hw_vol is None or target_changed or "new" in line or "remove" in line:
                    if "new" in line or "remove" in line:
                        reset_device_cache()
                    new_hw = get_blackshark_sink_name()
                    if new_hw and new_hw != hw_sink:
                        hw_sink = new_hw
                        time.sleep(0.5)
                        last_hotplug_sync = time.monotonic()
                        sync_audio_routing_on_hotplug(hw_sink)
                        sp_state = load_spatial_state()
                        if sp_state.get("enabled", False) and is_spatial_sink_available():
                            apply_default_sink(SPATIAL_SINK_NAME)
                        elif is_sink_available("easyeffects_sink"):
                            apply_default_sink("easyeffects_sink")
                        def_sink = get_current_default_sink()
                        if def_sink in (SPATIAL_SINK_NAME, "easyeffects_sink"):
                            virt_vol = get_sink_volume_percent(def_sink)
                            virt_mute = is_sink_muted(def_sink)
                            if virt_vol is not None:
                                ignore_until = time.monotonic() + 0.15
                                set_sink_volume_percent(hw_sink, virt_vol)
                                set_sink_muted(hw_sink, virt_mute)
                                last_hw_vol = virt_vol
                                last_hw_mute = virt_mute
                                last_virt_vol = virt_vol
                                last_virt_mute = virt_mute
                        continue
                    cur_hw_vol = get_sink_volume_percent(hw_sink)

                def_sink = get_current_default_sink()
                if def_sink not in (SPATIAL_SINK_NAME, "easyeffects_sink"):
                    continue

                cur_hw_mute = is_sink_muted(hw_sink)
                cur_virt_vol = get_sink_volume_percent(def_sink)
                cur_virt_mute = is_sink_muted(def_sink)

                if cur_hw_vol is None or cur_virt_vol is None:
                    continue

                if (last_hw_vol is not None and abs(cur_hw_vol - last_hw_vol) >= 1) or (cur_hw_mute != last_hw_mute):
                    if cur_hw_vol != cur_virt_vol or cur_hw_mute != cur_virt_mute:
                        ignore_until = now + 0.08
                        set_sink_volume_percent(def_sink, cur_hw_vol)
                        if cur_hw_mute != cur_virt_mute:
                            set_sink_muted(def_sink, cur_hw_mute)
                        last_hw_vol = cur_hw_vol
                        last_hw_mute = cur_hw_mute
                        last_virt_vol = cur_hw_vol
                        last_virt_mute = cur_hw_mute
                        continue

                if (last_virt_vol is not None and abs(cur_virt_vol - last_virt_vol) >= 1) or (cur_virt_mute != last_virt_mute):
                    if cur_virt_vol != cur_hw_vol or cur_virt_mute != cur_hw_mute:
                        ignore_until = now + 0.08
                        set_sink_volume_percent(hw_sink, cur_virt_vol)
                        if cur_virt_mute != cur_hw_mute:
                            set_sink_muted(hw_sink, cur_virt_mute)
                        last_hw_vol = cur_virt_vol
                        last_hw_mute = cur_virt_mute
                        last_virt_vol = cur_virt_vol
                        last_virt_mute = cur_virt_mute
                        continue

                last_hw_vol = cur_hw_vol
                last_hw_mute = cur_hw_mute
                last_virt_vol = cur_virt_vol
                last_virt_mute = cur_virt_mute
        except Exception:
            time.sleep(1.0)
        finally:
            if proc is not None and proc.poll() is None:
                try:
                    proc.terminate()
                    proc.wait(timeout=1)
                except Exception:
                    pass
