"""CLI entrypoint and command dispatch for rhs-ctl / blackshark-ctl."""

from contextlib import contextmanager
import json
import os
import sys

from .devices import cmd_list_audio_devices, cmd_probe_hid, detect_blackshark_device, find_hidraw_device
from .distro import cmd_doctor
from .easyeffects import cmd_open_easyeffects
from .eq import (
    cmd_bass_boost,
    cmd_eq_custom,
    cmd_eq_delete,
    cmd_eq_import,
    cmd_eq_import_dialog,
    cmd_eq_mode,
    cmd_eq_preset,
    cmd_eq_reset,
    cmd_eq_save,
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
from .storage import load_audio_target, load_eq_mode, load_profiles
from .volume_sync import cmd_audio_target, cmd_language, cmd_sync, cmd_volume_sync, get_status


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


def print_help():
    print(
        """RHS — Razer Headset Studio Controller CLI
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
  spatial <on|off|toggle|status> Toggle or query 7.1 Virtual Surround (PipeWire HeSuVi)
  spatial-profile <profile>Set spatial HRIR profile (razer_thx, gsx, atmos, dtshx, sbx100, cmss, waves, sonic)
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
  sync                     Restore and sync all saved hardware & DSP settings
"""
    )


def main(argv=None):
    args = list(sys.argv if argv is None else argv)
    if len(args) < 2 or args[1] in ("-h", "--help", "help"):
        print_help()
        sys.exit(0)

    cmd = args[1].lower().strip()

    if cmd in ("eq-mode", "eqmode"):
        with _open_hid_fd() as fd:
            cmd_eq_mode(fd, args[2] if len(args) > 2 else None)
        return
    if cmd in ("software-eq-profiles", "sw-eq-profiles"):
        cmd_software_eq_profiles()
        return
    if cmd in ("software-eq-delete", "sw-eq-delete"):
        _require_arg(args, 3, "Error: profile name required")
        cmd_software_eq_delete(args[2])
        return
    if cmd in ("software-eq-reset", "sw-eq-reset"):
        _require_arg(args, 3, "Error: profile name required")
        cmd_software_eq_reset(args[2])
        return
    if cmd in ("software-eq-save", "sw-eq-save"):
        _require_arg(args, 4, "Error: profile name and 10 band values required")
        cmd_software_eq_save(args[2], args[3:])
        return
    if cmd in ("software-eq-custom", "sw-eq-custom"):
        _require_arg(args, 3, "Error: 10 band values required")
        cmd_software_eq_custom(args[2:])
        return
    if cmd in ("software-eq", "sw-eq", "software-eq-preset", "sw-eq-preset"):
        if len(args) < 3:
            print(load_eq_mode().get("software_preset", "AutoEQ (Harman Studio)"))
            return
        cmd_software_eq_preset(args[2])
        return
    if cmd in ("software-eq-import", "sw-eq-import"):
        _require_arg(args, 3, "Error: file path(s) required")
        cmd_software_eq_import(args[2:])
        return
    if cmd in ("software-eq-import-dialog", "sw-eq-import-dialog"):
        cmd_software_eq_import_dialog()
        return
    if cmd in ("software-eq-sync-ee", "sw-eq-sync-ee", "software-eq-sync", "sw-eq-sync"):
        cmd_software_eq_sync_from_ee(args[2] if len(args) > 2 else None)
        return
    if cmd == "eq-profiles":
        print(json.dumps(load_profiles(), indent=2, ensure_ascii=False))
        return
    if cmd == "eq-delete":
        _require_arg(args, 3, "Error: profile name required")
        cmd_eq_delete(args[2])
        return
    if cmd == "mic-eq-profiles":
        cmd_mic_eq_profiles()
        return
    if cmd == "mic-eq-delete":
        _require_arg(args, 3, "Error: profile name required")
        cmd_mic_eq_delete(args[2])
        return
    if cmd == "mic-eq-reset":
        _require_arg(args, 3, "Error: profile name required")
        cmd_mic_eq_reset(args[2])
        return
    if cmd == "mic-eq-save":
        _require_arg(args, 4, "Error: profile name and 10 band values required")
        cmd_mic_eq_save(args[2], args[3:])
        return
    if cmd == "mic-eq-import":
        _require_arg(args, 3, "Error: file path(s) required")
        cmd_mic_eq_import(args[2:])
        return
    if cmd == "mic-eq-import-dialog":
        cmd_mic_eq_import_dialog()
        return
    if cmd in ("mic-eq-sync-ee", "mic-eq-sync"):
        cmd_mic_eq_sync_from_ee(args[2] if len(args) > 2 else None)
        return
    if cmd in ("spatial", "spatial-audio", "surround", "7.1"):
        act = args[2] if len(args) > 2 else "status"
        p_arg = args[3] if len(args) > 3 else None
        cmd_spatial(act, profile_arg=p_arg)
        return
    if cmd in ("spatial-profile", "spatial-preset"):
        _require_arg(args, 3, "Error: profile name required (razer_thx, gsx, atmos, dtshx, sbx100, cmss, waves, sonic)")
        cmd_spatial_profile(args[2])
        return
    if cmd in ("spatial-test", "spatial-channel-test"):
        cmd_spatial_test()
        return
    if cmd in ("volume-sync", "sync-volume"):
        cmd_volume_sync()
        return
    if cmd in ("language", "lang"):
        cmd_language(args[2] if len(args) > 2 else None)
        return
    if cmd in ("list-audio-devices", "audio-devices"):
        cmd_list_audio_devices()
        return
    if cmd in ("audio-target", "set-audio-target"):
        if len(args) < 3:
            print(json.dumps(load_audio_target()))
            return
        cmd_audio_target(args[2], args[3] if len(args) > 3 else None)
        return
    if cmd in ("probe-hid", "probe"):
        cmd_probe_hid()
        return
    if cmd in ("doctor", "system-check", "deps"):
        cmd_doctor()
        return
    if cmd in ("open-easyeffects", "launch-easyeffects"):
        cmd_open_easyeffects()
        return
    if cmd in ("sync", "restore"):
        with _open_hid_fd() as fd:
            cmd_sync(fd)
        return
    if cmd in ("rgb", "chroma"):
        print("Error: Chroma RGB control is not supported in RHS.", file=sys.stderr)
        sys.exit(1)

    dev_info = detect_blackshark_device()
    caps = dev_info.get("capabilities", {})

    with _open_hid_fd() as fd:
        if cmd in ("sleep", "led", "dnd"):
            cap_map = {"sleep": "sleep_timer", "led": "dongle_led", "dnd": "dnd"}
            if not caps.get(cap_map[cmd], False):
                print(
                    f"Error: Command '{cmd}' is not supported on {dev_info.get('name')} ({dev_info.get('transport') or 'disconnected'})",
                    file=sys.stderr,
                )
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
        elif cmd == "sleep":
            _require_arg(args, 3, "Error: minutes required")
            cmd_sleep(fd, args[2])
        elif cmd == "led":
            _require_arg(args, 3, "Error: mode required")
            cmd_led(fd, args[2])
        elif cmd == "dnd":
            _require_arg(args, 3, "Error: state required")
            cmd_dnd(fd, args[2])
        elif cmd == "sidetone":
            _require_arg(args, 3, "Error: state required")
            cmd_sidetone(fd, args[2], args[3] if len(args) > 3 else None)
        elif cmd == "sidetone-vol":
            _require_arg(args, 3, "Error: volume required")
            cmd_sidetone_vol(fd, args[2])
        elif cmd == "mic-gate":
            _require_arg(args, 3, "Error: state required (on|off) [threshold]")
            cmd_mic_gate(args[2], args[3] if len(args) > 3 else None)
        elif cmd == "mic-gate-threshold":
            _require_arg(args, 3, "Error: threshold required (0-100)")
            cmd_mic_gate_thresh(args[2])
        elif cmd == "mic-clarity":
            _require_arg(args, 3, "Error: state required (on|off)")
            cmd_mic_clarity(args[2])
        elif cmd == "mic-norm":
            _require_arg(args, 3, "Error: state required (on|off)")
            cmd_mic_norm(args[2])
        elif cmd == "mic-eq":
            _require_arg(args, 3, "Error: preset required (default, boost, broadcast, conference)")
            cmd_mic_eq(args[2])
        elif cmd == "mic-sync":
            cmd_mic_sync()
        elif cmd == "eq":
            _require_arg(args, 3, "Error: preset or profile name required")
            cmd_eq_preset(fd, args[2])
        elif cmd in ("eq-custom", "eq-set"):
            _require_arg(args, 3, "Error: 10 band values required")
            cmd_eq_custom(fd, args[2:])
        elif cmd in ("bass-boost", "bass"):
            _require_arg(args, 3, "Error: action required (on, off, set)")
            cmd_bass_boost(fd, args[2], args[3] if len(args) > 3 else None)
        elif cmd in ("voice-clarity", "clarity"):
            _require_arg(args, 3, "Error: action required (on, off, set)")
            cmd_voice_clarity(fd, args[2], args[3] if len(args) > 3 else None)
        elif cmd in ("sound-normalization", "sound-norm"):
            _require_arg(args, 3, "Error: action required (on, off, set)")
            cmd_sound_normalization(args[2], args[3] if len(args) > 3 else None)
        elif cmd == "eq-save":
            _require_arg(args, 4, "Error: name and 10 band values required")
            cmd_eq_save(fd, args[2], args[3:])
        elif cmd == "eq-reset":
            _require_arg(args, 3, "Error: profile name required")
            cmd_eq_reset(fd, args[2])
        elif cmd == "eq-import":
            _require_arg(args, 3, "Error: file path(s) required")
            cmd_eq_import(fd, args[2:])
        elif cmd == "eq-import-dialog":
            cmd_eq_import_dialog(fd)
        else:
            print(f"Error: Unknown command '{cmd}'")
            print_help()
            sys.exit(1)
