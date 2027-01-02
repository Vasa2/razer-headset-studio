"""CLI entrypoint and command dispatch for rhs-ctl / blackshark-ctl."""

from contextlib import contextmanager
import json
import os
import sys

from .devices import cmd_list_audio_devices, cmd_probe_hid, detect_blackshark_device, find_hidraw_device
from .distro import cmd_doctor
from .easyeffects import cmd_open_easyeffects
from .eq import (
    cmd_air_clarity,
    cmd_bass_boost,
    cmd_crossfeed,
    cmd_dsp_quality,
    cmd_eq_custom,
    cmd_eq_delete,
    cmd_eq_import,
    cmd_eq_import_dialog,
    cmd_eq_mode,
    cmd_eq_preset,
    cmd_eq_reset,
    cmd_eq_save,
    cmd_pre_limiter_boost,
    cmd_software_eq_custom,
    cmd_software_eq_delete,
    cmd_software_eq_import,
    cmd_software_eq_import_dialog,
    cmd_software_eq_preset,
    cmd_software_eq_profiles,
    cmd_software_eq_reset,
    cmd_software_eq_save,
    cmd_software_eq_sync_from_ee,
    cmd_sound_normalization,
    cmd_voice_clarity,
)
from .hid import cmd_dnd, cmd_led, cmd_sleep
from .mic import (
    cmd_mic_clarity,
    cmd_mic_eq,
    cmd_mic_eq_delete,
    cmd_mic_eq_import,
    cmd_mic_eq_import_dialog,
    cmd_mic_eq_profiles,
    cmd_mic_eq_reset,
    cmd_mic_eq_save,
    cmd_mic_eq_sync_from_ee,
    cmd_mic_gate,
    cmd_mic_gate_thresh,
    cmd_mic_norm,
    cmd_mic_sync,
    cmd_sidetone,
    cmd_sidetone_vol,
)
from .spatial import cmd_spatial, cmd_spatial_profile, cmd_spatial_test
from .storage import export_config_backup, import_config_backup, load_audio_target, load_eq_mode, load_profiles
from .volume_sync import cmd_audio_target, cmd_language, cmd_sync, cmd_volume_sync, get_status


def _cmd_export(dst_path):
    exported = export_config_backup(dst_path)
    print(json.dumps({"success": True, "path": dst_path, "files": exported}, ensure_ascii=False))


def _cmd_import(src_path):
    try:
        restored = import_config_backup(src_path)
    except Exception as exc:
        print(f"Error: {exc}", file=sys.stderr)
        sys.exit(1)
    with _open_hid_fd() as fd:
        cmd_sync(fd)
    print(json.dumps({"success": True, "path": src_path, "files": restored}, ensure_ascii=False))


@contextmanager
def _open_hid_fd():
    dev = find_hidraw_device()
    fd = None
    if dev:
        try:
            fd = os.open(dev, os.O_RDWR)
        except Exception:
            fd = None
    try:
        yield fd
    finally:
        if fd is not None:
            try:
                os.close(fd)
            except OSError:
                pass


def _require_arg(argv, min_len, msg):
    if len(argv) < min_len:
        print(msg)
        sys.exit(1)


_HELP_TEXT = """RHS — Razer Headset Studio Controller CLI
Usage: rhs-ctl <command> [args]  (alias: blackshark-ctl)

Commands:
  status [--json]          Read headset status, registers, bass boost & EQ profiles
  sleep <minutes>          Set sleep timeout (0=off, 5, 10, 15, 20, 30, 45, 60, 90, 120...)
  led <0|1|2|3|mode>       Set dongle LED (0=off, 1=link/white, 2=battery, 3=warning)
  dnd <on|off|1|0>         Set Bluetooth DND
  sidetone <on|off> [vol]  Toggle post-DSP sidetone & set level (0-15)
  sidetone-vol <0-15>      Set sidetone volume
  mic-gate <on|off> [thresh] Toggle microphone voice gate (0-100%)
  mic-gate-threshold <0-100> Set voice gate threshold %
  mic-clarity <on|off>     Toggle microphone AI noise reduction (RNNoise)
  mic-norm <on|off>        Toggle microphone speech normalization (Autogain)
  mic-eq <preset>          Set microphone active EQ profile
  mic-eq-profiles          List all microphone EQ profiles as JSON
  mic-eq-save <name> <10>  Save microphone EQ profile
  mic-eq-reset <name>      Reset microphone EQ profile to defaults
  mic-eq-delete <name>     Delete microphone EQ profile
  mic-eq-import <file...>  Import mic EQ profile(s) from files
  mic-eq-import-dialog     Open file chooser dialog to import mic EQ
  mic-eq-sync-ee [name]    Import active microphone EQ curve from EasyEffects
  mic-sync                 Sync and apply microphone settings to EasyEffects
  eq-mode [hardware|software] Query or switch active EQ mode (prevents dual-EQ distortion)
  software-eq <preset>     Set active Software / Studio EQ preset in EasyEffects
  software-eq-custom <10>  Set custom Software EQ bands (-15.0 to +15.0 dB)
  software-eq-save <name> <10> Save named Software EQ profile
  software-eq-reset <name> Reset Software EQ profile to defaults
  software-eq-delete <name> Delete Software EQ profile
  software-eq-profiles     List all Software EQ profiles as JSON
  software-eq-import <file...> Import AutoEQ curves into Software EQ
  software-eq-import-dialog Open file picker to import into Software EQ
  software-eq-sync-ee [name] Import active output EQ curve from EasyEffects
  eq <preset|profile>      Set EQ preset or custom profile
  eq-custom <10 bands>     Write 10-band custom EQ in dB (-9 to +6)
  bass-boost <on|off|set> [lvl] Toggle Bass Boost (+1 to +15 dB)
  voice-clarity <on|off|set> [lvl] Toggle Voice Clarity (+1 to +15 dB)
  sound-normalization <on|off|set> [lvl] Toggle Sound Normalization (+1 to +15 dB)
  air-clarity <on|off|set> [lvl] Toggle high-frequency Exciter clarity (1-15 dB)
  crossfeed <on|off>       Toggle BS2B stereo crossfeed (auto-bypassed in 7.1)
  dsp-quality [low-latency|hifi] Query or set limiter quality (Half x2 vs True Peak/24 bit)
  pre-limiter-boost [0-12] Set clean gain before limiter (0 to +12 dB)
  spatial <on|off|toggle|status> Toggle or query 7.1 Virtual Surround (PipeWire HeSuVi)
  spatial-profile <profile>Set spatial HRIR profile (razer_thx, gsx, atmos, dtshx, sbx100, sbx33, cmss, waves, sonic)
  spatial-test             Play 7.1 surround sound 8-channel directional test
  volume-sync              Run bidirectional volume & mute synchronization daemon
  language [code]          Get or set UI language (auto, en, ru, zh_CN, de, es, pt_BR, pl, fr, uk, ja, ko, tr)
  eq-profiles              List all EQ profiles as JSON
  eq-save <name> <10 bands>Save named profile
  eq-reset <name>          Reset profile to defaults (clears user override)
  eq-delete <name>         Delete named profile
  eq-import <file...>      Import AutoEQ GraphicEQ / ParametricEQ / FixedBand file(s)
  eq-import-dialog         Open system file picker dialog to import EQ profiles
  list-audio-devices       List available physical PipeWire sinks and sources (JSON)
  audio-target <sink> [src] Select target PipeWire output/input device ("auto" or node name)
  probe-hid                Inspect connected Razer HID / Bluetooth / USB / PipeWire hardware
  doctor                   Inspect host Linux distro, missing dependencies, and udev permissions
  open-easyeffects         Launch EasyEffects GUI (auto-detects native or Flatpak installation)
  export <file>            Export RHS settings and EQ profiles to a JSON backup
  import <file>            Validate and restore RHS settings from a JSON backup, then sync
  sync                     Restore and sync all saved hardware & DSP settings
"""


def print_help():
    """Print CLI usage summary."""
    print(_HELP_TEXT)


def _dispatch_table(cmd, args, dispatch_map):
    for aliases, (min_len, err_msg, handler) in dispatch_map.items():
        if cmd in aliases:
            if min_len:
                _require_arg(args, min_len, err_msg)
            handler()
            return True
    return False


def _build_no_hid_dispatch(args, opt1, opt2):
    return {
        ("software-eq-profiles", "sw-eq-profiles"): (0, None, lambda: cmd_software_eq_profiles()),
        ("software-eq-delete", "sw-eq-delete"): (3, "Error: profile name required", lambda: cmd_software_eq_delete(args[2])),
        ("software-eq-reset", "sw-eq-reset"): (3, "Error: profile name required", lambda: cmd_software_eq_reset(args[2])),
        ("software-eq-save", "sw-eq-save"): (4, "Error: profile name and 10 band values required", lambda: cmd_software_eq_save(args[2], args[3:])),
        ("software-eq-custom", "sw-eq-custom"): (3, "Error: 10 band values required", lambda: cmd_software_eq_custom(args[2:])),
        ("software-eq", "sw-eq", "software-eq-preset", "sw-eq-preset"): (0, None, lambda: cmd_software_eq_preset(opt1) if opt1 is not None else print(load_eq_mode().get("software_preset", "AutoEQ (Harman Studio)"))),
        ("software-eq-import", "sw-eq-import"): (3, "Error: file path(s) required", lambda: cmd_software_eq_import(args[2:])),
        ("software-eq-import-dialog", "sw-eq-import-dialog"): (0, None, cmd_software_eq_import_dialog),
        ("software-eq-sync-ee", "sw-eq-sync-ee", "software-eq-sync", "sw-eq-sync"): (0, None, lambda: cmd_software_eq_sync_from_ee(opt1)),
        ("eq-profiles",): (0, None, lambda: print(json.dumps(load_profiles(), indent=2, ensure_ascii=False))),
        ("eq-delete",): (3, "Error: profile name required", lambda: cmd_eq_delete(args[2])),
        ("mic-eq-profiles",): (0, None, cmd_mic_eq_profiles),
        ("mic-eq-delete",): (3, "Error: profile name required", lambda: cmd_mic_eq_delete(args[2])),
        ("mic-eq-reset",): (3, "Error: profile name required", lambda: cmd_mic_eq_reset(args[2])),
        ("mic-eq-save",): (4, "Error: profile name and 10 band values required", lambda: cmd_mic_eq_save(args[2], args[3:])),
        ("mic-eq-import",): (3, "Error: file path(s) required", lambda: cmd_mic_eq_import(args[2:])),
        ("mic-eq-import-dialog",): (0, None, cmd_mic_eq_import_dialog),
        ("mic-eq-sync-ee", "mic-eq-sync"): (0, None, lambda: cmd_mic_eq_sync_from_ee(opt1)),
        ("spatial", "spatial-audio", "surround", "7.1"): (0, None, lambda: cmd_spatial(opt1 or "status", profile_arg=opt2)),
        ("spatial-profile", "spatial-preset"): (3, "Error: profile name required (razer_thx, gsx, atmos, dtshx, sbx100, sbx33, cmss, waves, sonic)", lambda: cmd_spatial_profile(args[2])),
        ("air-clarity", "exciter", "air"): (3, "Error: action required (on, off, set)", lambda: cmd_air_clarity(args[2], opt2)),
        ("crossfeed", "bs2b"): (3, "Error: state required (on|off)", lambda: cmd_crossfeed(args[2])),
        ("dsp-quality", "quality", "limiter-mode"): (0, None, lambda: cmd_dsp_quality(opt1)),
        ("pre-limiter-boost", "pre-boost", "makeup-gain"): (0, None, lambda: cmd_pre_limiter_boost(opt1)),
        ("spatial-test", "spatial-channel-test"): (0, None, cmd_spatial_test),
        ("volume-sync", "sync-volume"): (0, None, cmd_volume_sync),
        ("language", "lang"): (0, None, lambda: cmd_language(opt1)),
        ("list-audio-devices", "audio-devices"): (0, None, cmd_list_audio_devices),
        ("audio-target", "set-audio-target"): (0, None, lambda: cmd_audio_target(opt1, opt2) if opt1 is not None else print(json.dumps(load_audio_target()))),
        ("probe-hid", "probe"): (0, None, cmd_probe_hid),
        ("doctor", "system-check", "deps"): (0, None, cmd_doctor),
        ("open-easyeffects", "launch-easyeffects"): (0, None, cmd_open_easyeffects),
        ("export", "backup"): (3, "Error: export file path required", lambda: _cmd_export(args[2])),
        ("import", "restore-backup"): (3, "Error: import file path required", lambda: _cmd_import(args[2])),
    }


def _build_hid_dispatch(fd, args, opt2):
    return {
        ("sleep",): (3, "Error: minutes required", lambda: cmd_sleep(fd, args[2])),
        ("led",): (3, "Error: mode required", lambda: cmd_led(fd, args[2])),
        ("dnd",): (3, "Error: state required", lambda: cmd_dnd(fd, args[2])),
        ("sidetone",): (3, "Error: state required", lambda: cmd_sidetone(fd, args[2], opt2)),
        ("sidetone-vol",): (3, "Error: volume required", lambda: cmd_sidetone_vol(fd, args[2])),
        ("mic-gate",): (3, "Error: state required (on|off) [threshold]", lambda: cmd_mic_gate(args[2], opt2)),
        ("mic-gate-threshold",): (3, "Error: threshold required (0-100)", lambda: cmd_mic_gate_thresh(args[2])),
        ("mic-clarity",): (3, "Error: state required (on|off)", lambda: cmd_mic_clarity(args[2])),
        ("mic-norm",): (3, "Error: state required (on|off)", lambda: cmd_mic_norm(args[2])),
        ("mic-eq",): (3, "Error: preset required (default, boost, broadcast, conference)", lambda: cmd_mic_eq(args[2])),
        ("mic-sync",): (0, None, cmd_mic_sync),
        ("eq",): (3, "Error: preset or profile name required", lambda: cmd_eq_preset(fd, args[2])),
        ("eq-custom", "eq-set"): (3, "Error: 10 band values required", lambda: cmd_eq_custom(fd, args[2:])),
        ("bass-boost", "bass"): (3, "Error: action required (on, off, set)", lambda: cmd_bass_boost(fd, args[2], opt2)),
        ("voice-clarity", "clarity"): (3, "Error: action required (on, off, set)", lambda: cmd_voice_clarity(fd, args[2], opt2)),
        ("sound-normalization", "sound-norm"): (3, "Error: action required (on, off, set)", lambda: cmd_sound_normalization(args[2], opt2)),
        ("eq-save",): (4, "Error: name and 10 band values required", lambda: cmd_eq_save(fd, args[2], args[3:])),
        ("eq-reset",): (3, "Error: profile name required", lambda: cmd_eq_reset(fd, args[2])),
        ("eq-import",): (3, "Error: file path(s) required", lambda: cmd_eq_import(fd, args[2:])),
        ("eq-import-dialog",): (0, None, lambda: cmd_eq_import_dialog(fd)),
    }


def _run_hid_command(cmd, args, opt2):
    dev_info = detect_blackshark_device()
    caps = dev_info.get("capabilities", {})
    with _open_hid_fd() as fd:
        if cmd in ("sleep", "led", "dnd"):
            cap_map = {"sleep": "sleep_timer", "led": "dongle_led", "dnd": "dnd"}
            if not caps.get(cap_map[cmd], False):
                print(f"Error: Command '{cmd}' is not supported on {dev_info.get('name')} ({dev_info.get('transport') or 'disconnected'})", file=sys.stderr)
                sys.exit(1)
            if fd is None:
                print(f"Error: Razer HID device not writable for '{cmd}'", file=sys.stderr)
                sys.exit(1)
        if cmd == "status":
            st = get_status(fd, dev_info)
            if "--json" in args or "-j" in args:
                print(json.dumps(st))
            else:
                print(f"=== {dev_info.get('name', 'Razer Headset')} ({dev_info.get('transport') or 'offline'}) ===")
                for k, v in st.items():
                    print(f"  {k}: {v}")
            return
        if not _dispatch_table(cmd, args, _build_hid_dispatch(fd, args, opt2)):
            print(f"Error: Unknown command '{cmd}'")
            print_help()
            sys.exit(1)


def main(argv=None):
    """Parse CLI arguments and dispatch the requested subcommand."""
    args = list(sys.argv if argv is None else argv)
    if len(args) < 2 or args[1] in ("-h", "--help", "help"):
        print_help()
        sys.exit(0)
    cmd = args[1].lower().strip()
    opt1 = args[2] if len(args) > 2 else None
    opt2 = args[3] if len(args) > 3 else None
    if cmd in ("eq-mode", "eqmode"):
        with _open_hid_fd() as fd:
            cmd_eq_mode(fd, opt1)
        return
    if cmd in ("sync", "restore"):
        with _open_hid_fd() as fd:
            cmd_sync(fd)
        return
    if cmd in ("rgb", "chroma"):
        print("Error: Chroma RGB control is not supported in RHS.", file=sys.stderr)
        sys.exit(1)
    if _dispatch_table(cmd, args, _build_no_hid_dispatch(args, opt1, opt2)):
        return
    _run_hid_command(cmd, args, opt2)
