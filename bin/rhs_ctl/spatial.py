"""PipeWire 7.1 Virtual Surround convolver, WirePlumber routing, and sink volume helpers."""

import json
import os
import re
import shutil
import subprocess
import sys
import time

from .constants import (
    ACTIVE_HRIR,
    CHANNEL_TEST_WAV,
    CONFIG_DIR,
    HRIR_DIR,
    SPATIAL_OUT_NAME,
    SPATIAL_PROFILES,
    SPATIAL_SERVICE,
    SPATIAL_SINK_NAME,
)
from .devices import get_blackshark_sink_name
from .easyeffects import ensure_easyeffects_running, get_ee_env, has_user_systemd
from .runtime import (
    ensure_runtime_environment,
    ensure_volume_sync_service_running,
    generate_default_channel_test_wav,
    patch_spatial_conf_home,
)
from .storage import atomic_write_text, load_crossfeed, load_spatial_state, read_text_safe, save_spatial_state


def get_current_default_sink():
    try:
        return subprocess.check_output(["pactl", "get-default-sink"], stderr=subprocess.DEVNULL, text=True, timeout=3).strip()
    except Exception:
        return ""


def is_sink_available(sink_name):
    try:
        out = subprocess.check_output(["pactl", "list", "sinks", "short"], stderr=subprocess.DEVNULL, text=True, timeout=3)
        return any(len(line.split()) >= 2 and line.split()[1] == sink_name for line in out.splitlines())
    except Exception:
        return False


def is_spatial_sink_available():
    return is_sink_available(SPATIAL_SINK_NAME)


def is_spatial_service_running():
    if has_user_systemd():
        try:
            res = subprocess.run(["systemctl", "--user", "is-active", "--quiet", SPATIAL_SERVICE], timeout=3)
            if res.returncode == 0:
                return True
        except Exception:
            pass
    return is_spatial_sink_available()


def _start_spatial_service():
    if has_user_systemd():
        subprocess.run(["systemctl", "--user", "start", SPATIAL_SERVICE], check=False, timeout=5)
    else:
        pipewire_bin = shutil.which("pipewire")
        sp_conf = os.path.join(CONFIG_DIR, "spatial-7.1.conf")
        if pipewire_bin and os.path.exists(sp_conf):
            subprocess.Popen([pipewire_bin, "-c", sp_conf], start_new_session=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def _restart_spatial_service():
    if has_user_systemd():
        subprocess.run(["systemctl", "--user", "restart", SPATIAL_SERVICE], check=False, timeout=5)
    else:
        if shutil.which("pkill"):
            subprocess.run(["pkill", "-u", str(os.getuid()), "-f", r"pipewire.*spatial-7\.1\.conf"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=2)
        time.sleep(0.15)
        _start_spatial_service()


def _atomic_symlink(target_path, link_path):
    """Replace a symlink atomically without leaving an absent window."""
    parent = os.path.dirname(link_path) or "."
    os.makedirs(parent, exist_ok=True)
    tmp_link = os.path.join(parent, f".{os.path.basename(link_path)}.{os.getpid()}.tmp")
    try:
        if os.path.lexists(tmp_link):
            os.unlink(tmp_link)
        os.symlink(target_path, tmp_link)
        os.replace(tmp_link, link_path)
    finally:
        if os.path.lexists(tmp_link):
            try:
                os.unlink(tmp_link)
            except OSError:
                pass


def find_fallback_sink():
    if is_sink_available("easyeffects_sink"):
        return "easyeffects_sink"
    hw = get_blackshark_sink_name()
    if hw and is_sink_available(hw):
        return hw
    try:
        out = subprocess.check_output(["pactl", "list", "sinks", "short"], stderr=subprocess.DEVNULL, text=True, timeout=3)
        for line in out.splitlines():
            parts = line.split()
            if len(parts) >= 2:
                name = parts[1]
                if name != SPATIAL_SINK_NAME and "spatial" not in name.lower() and "easyeffects" not in name.lower():
                    return name
    except Exception:
        pass
    return None


def get_node_id_by_name(node_name):
    try:
        out = subprocess.check_output(["pw-dump", "Node"], stderr=subprocess.DEVNULL, text=True, timeout=3)
        for n in json.loads(out):
            props = n.get("info", {}).get("props", {})
            if props.get("node.name") == node_name:
                return n.get("id")
    except Exception:
        pass
    return None


def clear_stream_target_overrides():
    """Clear forced target.node / target.object from PipeWire metadata for playback streams."""
    try:
        out = subprocess.check_output(["pw-dump", "Node"], stderr=subprocess.DEVNULL, text=True, timeout=3)
        for n in json.loads(out):
            props = n.get("info", {}).get("props", {})
            media_class = props.get("media.class", "")
            node_name = props.get("node.name", "")
            node_id = n.get("id")
            if media_class == "Stream/Output/Audio" and node_name not in (SPATIAL_OUT_NAME, "BlackShark_Sidetone"):
                subprocess.run(["pw-metadata", "-d", "-n", "default", str(node_id), "target.node"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
                subprocess.run(["pw-metadata", "-d", "-n", "default", str(node_id), "target.object"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
    except Exception:
        pass


def ensure_wireplumber_routing_clean():
    """Ensure WirePlumber does not pin streams and EasyEffects respects the default sink."""
    try:
        subprocess.run(["wpctl", "settings", "node.stream.restore-target", "false"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
    except Exception:
        pass
    try:
        ee_cfg = get_ee_env()["db_rc"]
        content = read_text_safe(ee_cfg, "")
        if content and "processAllOutputs=false" not in content:
            content = re.sub(r"\[(StreamOutputs|EffectsPipelines)\]\n", r"[\1]\nprocessAllOutputs=false\n", content)
            if "processAllOutputs=false" not in content:
                content += "\n[EffectsPipelines]\nprocessAllOutputs=false\n"
            atomic_write_text(ee_cfg, content)
    except Exception:
        pass
    try:
        wp_state = os.path.expanduser("~/.local/state/wireplumber/stream-properties")
        if os.path.exists(wp_state):
            with open(wp_state, "r", encoding="utf-8") as f:
                lines = f.readlines()
            new_lines = [
                line if ("BlackShark_Sidetone" in line or SPATIAL_OUT_NAME in line or '"target":"easyeffects_sink"' not in line)
                else re.sub(r"\{\s*,", "{", re.sub(r',?\s*"target"\s*:\s*"easyeffects_sink"', "", line))
                for line in lines
            ]
            if new_lines != lines:
                atomic_write_text(wp_state, "".join(new_lines))
    except Exception:
        pass


def ensure_spatial_out_linked_to_easyeffects():
    try:
        out = subprocess.check_output(["pw-link", "-io"], stderr=subprocess.DEVNULL, text=True, timeout=3)
        if "easyeffects_sink:playback_FL" in out and "blackshark_spatial_out:output_FL" in out:
            subprocess.run(["pw-link", "blackshark_spatial_out:output_FL", "easyeffects_sink:playback_FL"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
            subprocess.run(["pw-link", "blackshark_spatial_out:output_FR", "easyeffects_sink:playback_FR"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
            hw_sink = get_blackshark_sink_name()
            if hw_sink:
                subprocess.run(["pw-link", "-d", "blackshark_spatial_out:output_FL", f"{hw_sink}:playback_FL"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
                subprocess.run(["pw-link", "-d", "blackshark_spatial_out:output_FR", f"{hw_sink}:playback_FR"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
    except Exception:
        pass


def get_sinks_volume_mute_map():
    """Read volume percent and mute state for all sinks in a single pactl JSON call."""
    result = {}
    try:
        out = subprocess.check_output(["pactl", "-f", "json", "list", "sinks"], stderr=subprocess.DEVNULL, text=True, timeout=3)
        for entry in json.loads(out):
            name = entry.get("name", "")
            if not name:
                continue
            vol_pct = None
            vol_map = entry.get("volume") or {}
            if isinstance(vol_map, dict) and vol_map:
                first = next(iter(vol_map.values()), {})
                m = re.search(r"(\d+)%", str(first.get("value_percent", "") if isinstance(first, dict) else ""))
                vol_pct = int(m.group(1)) if m else None
            result[name] = (vol_pct, bool(entry.get("mute", False)))
    except Exception:
        pass
    return result


def get_sink_volume_percent(sink_name):
    if not sink_name:
        return None
    try:
        out = subprocess.check_output(["pactl", "get-sink-volume", sink_name], stderr=subprocess.DEVNULL, text=True, timeout=3)
        m = re.search(r"(\d+)%", out)
        if m:
            return int(m.group(1))
    except Exception:
        pass
    return None


def is_sink_muted(sink_name):
    if not sink_name:
        return False
    try:
        out = subprocess.check_output(["pactl", "get-sink-mute", sink_name], stderr=subprocess.DEVNULL, text=True, timeout=3)
        return "yes" in out.lower()
    except Exception:
        return False


def set_sink_volume_percent(sink_name, percent):
    if not sink_name:
        return
    try:
        subprocess.run(["pactl", "set-sink-volume", sink_name, f"{int(percent)}%"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
    except Exception:
        pass


def set_sink_muted(sink_name, muted):
    if not sink_name:
        return
    try:
        subprocess.run(["pactl", "set-sink-mute", sink_name, "1" if muted else "0"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
    except Exception:
        pass


def move_sink_inputs_to(target_sink):
    if not target_sink:
        return
    try:
        out = subprocess.check_output(["pactl", "list", "sink-inputs"], stderr=subprocess.DEVNULL, text=True, timeout=3)
        current_input = None
        is_ignored_stream = False
        inputs_to_move = []

        for line in out.splitlines():
            line_str = line.strip()
            if line_str.startswith("Sink Input #"):
                if current_input is not None and not is_ignored_stream:
                    inputs_to_move.append(current_input)
                try:
                    current_input = int(line_str.split("#")[1])
                except Exception:
                    current_input = None
                is_ignored_stream = False
            elif (
                f'node.name = "{SPATIAL_OUT_NAME}"' in line_str
                or 'node.name = "BlackShark_Sidetone"' in line_str
                or 'application.id = "com.github.wwmm.easyeffects"' in line_str
                or 'media.role = "DSP"' in line_str
                or 'media.name = "Razer Spatial Audio (7.1 Surround)"' in line_str
            ):
                is_ignored_stream = True

        if current_input is not None and not is_ignored_stream:
            inputs_to_move.append(current_input)

        for inp in inputs_to_move:
            try:
                subprocess.run(["pactl", "move-sink-input", str(inp), target_sink], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL, timeout=3)
            except Exception:
                pass
    except Exception:
        pass


def apply_default_sink(sink_name):
    """Set default sink across pactl, wpctl, metadata, and move playback streams."""
    if not sink_name:
        return
    subprocess.run(["pactl", "set-default-sink", sink_name], check=False, timeout=3)
    wp_id = get_node_id_by_name(sink_name)
    if wp_id:
        subprocess.run(["wpctl", "set-default", str(wp_id)], check=False, timeout=3)
    clear_stream_target_overrides()
    move_sink_inputs_to(sink_name)


def get_spatial_status():
    st = load_spatial_state()
    cur_sink = get_current_default_sink()
    is_active = cur_sink == SPATIAL_SINK_NAME
    prof_id = st.get("profile", "razer_thx")
    prof_meta = SPATIAL_PROFILES.get(prof_id, {"id": prof_id, "name": prof_id, "desc": ""})
    srv_running = is_spatial_service_running()
    sink_avail = is_active or (srv_running and is_spatial_sink_available())
    return {
        "enabled": is_active,
        "configured_enabled": st.get("enabled", False),
        "service_running": srv_running,
        "sink_available": sink_avail,
        "default_sink": cur_sink,
        "profile": prof_id,
        "profile_name": prof_meta["name"],
        "profile_desc": prof_meta.get("desc", ""),
    }


def list_spatial_profiles():
    return list(SPATIAL_PROFILES.values())


def spatial_conf_needs_gain_update(sp_conf_path, gain_val):
    """Return True if spatial-7.1.conf exists and its convolver gain differs from gain_val."""
    if not os.path.exists(sp_conf_path):
        return False
    content = read_text_safe(sp_conf_path, "")
    updated = re.sub(r"(label = convolver[^\n]*\bgain = )\d+(?:\.\d+)?", lambda m: f"{m.group(1)}{float(gain_val):.3f}", content)
    return bool(updated and updated != content)


def apply_spatial_conf_gain(sp_conf_path, gain_val):
    """Update scalar convolver gain in spatial-7.1.conf without altering any other directives."""
    if not os.path.exists(sp_conf_path):
        return False
    content = read_text_safe(sp_conf_path, "")
    updated = re.sub(r"(label = convolver[^\n]*\bgain = )\d+(?:\.\d+)?", lambda m: f"{m.group(1)}{float(gain_val):.3f}", content)
    if updated and updated != content:
        atomic_write_text(sp_conf_path, updated)
        return True
    return False


def _finalize_spatial_activation():
    for _ in range(15):
        if is_spatial_sink_available():
            break
        time.sleep(0.1)
    ensure_spatial_out_linked_to_easyeffects()
    apply_default_sink(SPATIAL_SINK_NAME)
    hw_sink = get_blackshark_sink_name()
    if hw_sink:
        hw_vol = get_sink_volume_percent(hw_sink)
        if hw_vol is not None:
            set_sink_volume_percent(SPATIAL_SINK_NAME, hw_vol)
        set_sink_muted(SPATIAL_SINK_NAME, is_sink_muted(hw_sink))


def _spatial_enable(state, reload_dsp=True):
    ensure_runtime_environment()
    ensure_wireplumber_routing_clean()
    ensure_easyeffects_running()
    sp_conf = os.path.join(CONFIG_DIR, "spatial-7.1.conf")
    patch_spatial_conf_home(sp_conf)
    prof_id = state.get("profile", "razer_thx")
    target_wav = os.path.join(HRIR_DIR, SPATIAL_PROFILES.get(prof_id, {}).get("file", f"{prof_id}.wav"))
    if not os.path.exists(target_wav) and not os.path.exists(ACTIVE_HRIR):
        target_wav = os.path.join(HRIR_DIR, "atmos.wav")
    if os.path.exists(target_wav):
        _atomic_symlink(target_wav, ACTIVE_HRIR)
    gain_changed = apply_spatial_conf_gain(sp_conf, SPATIAL_PROFILES.get(prof_id, {}).get("gain", 1.0))
    if not is_spatial_service_running():
        _start_spatial_service()
        time.sleep(0.3)
    elif gain_changed:
        _restart_spatial_service()
    _finalize_spatial_activation()
    ensure_volume_sync_service_running()
    state["enabled"] = True
    save_spatial_state(state)
    if reload_dsp and load_crossfeed().get("enabled", False):
        from .eq import apply_output_dsp
        apply_output_dsp()
    print(f"OK: Razer Spatial Audio (7.1 Surround) enabled [Profile: {SPATIAL_PROFILES.get(prof_id, {}).get('name', prof_id)}]")


def _spatial_disable(state, reload_dsp=True):
    ensure_easyeffects_running()
    fallback = find_fallback_sink()
    if fallback:
        apply_default_sink(fallback)
        hw_sink = get_blackshark_sink_name()
        if hw_sink and fallback != hw_sink:
            hw_vol = get_sink_volume_percent(hw_sink)
            if hw_vol is not None:
                set_sink_volume_percent(fallback, hw_vol)
            set_sink_muted(fallback, is_sink_muted(hw_sink))
    ensure_volume_sync_service_running()
    state["enabled"] = False
    save_spatial_state(state)
    if reload_dsp and load_crossfeed().get("enabled", False):
        from .eq import apply_output_dsp
        apply_output_dsp()
    print(f"OK: Razer Spatial Audio (7.1 Surround) disabled [Default sink restored to: {fallback}]")


def cmd_spatial(action, profile_arg=None):
    """Handle spatial audio subcommands (on, off, toggle, status, profile, test)."""
    act, state = action.lower().strip(), load_spatial_state()
    if act in ("profile", "preset"):
        if profile_arg:
            return cmd_spatial_profile(profile_arg)
        print("Error: profile name required (razer_thx, gsx, atmos, dtshx, sbx100, sbx33, cmss, waves, sonic)", file=sys.stderr)
        sys.exit(1)
    if act == "test":
        return cmd_spatial_test()
    if act in ("on", "enable", "1", "true"):
        return _spatial_enable(state)
    if act in ("off", "disable", "0", "false"):
        return _spatial_disable(state)
    if act == "toggle":
        return cmd_spatial("off" if get_current_default_sink() == SPATIAL_SINK_NAME else "on")
    if act == "status":
        print(json.dumps(get_spatial_status(), indent=2, ensure_ascii=False))
        return
    print(f"Error: Unknown spatial action '{action}'. Use: on, off, toggle, status, profile <name>, test", file=sys.stderr)
    sys.exit(1)


def cmd_spatial_profile(profile_key):
    """Switch active HRIR spatial profile safely within HRIR_DIR."""
    norm_key = str(profile_key).lower().strip()
    if norm_key not in SPATIAL_PROFILES:
        if not re.fullmatch(r"[A-Za-z0-9._-]+", norm_key) or ".." in norm_key:
            print(f"Error: Invalid spatial profile name '{profile_key}'", file=sys.stderr)
            sys.exit(1)
        hrir_root = os.path.realpath(HRIR_DIR)
        custom_file = os.path.realpath(os.path.join(hrir_root, f"{norm_key}.wav"))
        if not custom_file.startswith(hrir_root + os.sep) or not os.path.exists(custom_file):
            print(f"Error: Profile '{profile_key}' not found. Available: {', '.join(SPATIAL_PROFILES.keys())}", file=sys.stderr)
            sys.exit(1)
        wav_file, prof_name = custom_file, profile_key
    else:
        wav_file = os.path.join(HRIR_DIR, SPATIAL_PROFILES[norm_key]["file"])
        prof_name = SPATIAL_PROFILES[norm_key]["name"]

    if not os.path.exists(wav_file):
        print(f"Error: HRIR profile file '{wav_file}' does not exist on disk", file=sys.stderr)
        sys.exit(1)

    _atomic_symlink(wav_file, ACTIVE_HRIR)
    apply_spatial_conf_gain(os.path.join(CONFIG_DIR, "spatial-7.1.conf"), SPATIAL_PROFILES.get(norm_key, {}).get("gain", 1.0))

    state = load_spatial_state()
    state["profile"] = norm_key
    save_spatial_state(state)

    if is_spatial_service_running():
        _restart_spatial_service()
        if state.get("enabled", False):
            _finalize_spatial_activation()
        else:
            for _ in range(15):
                if is_spatial_sink_available():
                    break
                time.sleep(0.1)
            ensure_spatial_out_linked_to_easyeffects()

    print(f"OK: Razer Spatial Audio profile switched to: {prof_name}")


def cmd_spatial_test():
    """Play or stop the 8-channel 7.1 surround directional test WAV."""
    try:
        if shutil.which("pgrep"):
            out = subprocess.check_output(["pgrep", "-u", str(os.getuid()), "-f", "channel_test_71.wav"], text=True, timeout=2).strip()
            pids = [int(p.strip()) for p in out.splitlines() if p.strip().isdigit()]
            killed = False
            for p in pids:
                if p != os.getpid():
                    try:
                        os.kill(p, 15)
                        killed = True
                    except Exception:
                        pass
            if killed:
                return print("Stopped existing channel test.")
    except Exception:
        pass
    if not shutil.which("pw-play"):
        print("Error: pw-play is not installed (PipeWire tools missing).", file=sys.stderr)
        sys.exit(1)

    if not os.path.exists(CHANNEL_TEST_WAV):
        try:
            generate_default_channel_test_wav(CHANNEL_TEST_WAV)
        except Exception as exc:
            print(f"Error: Test wav not found at {CHANNEL_TEST_WAV} ({exc})", file=sys.stderr)
            sys.exit(1)

    if not is_spatial_sink_available() and not is_spatial_service_running():
        _start_spatial_service()
        time.sleep(0.4)

    print("Playing 7.1 Virtual Surround Channel Test (FL -> FC -> FR -> SR -> RR -> RL -> SL -> LFE)...")
    subprocess.Popen(["pw-play", "--target", SPATIAL_SINK_NAME, CHANNEL_TEST_WAV], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
