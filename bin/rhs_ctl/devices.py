"""Razer HID/USB/Bluetooth/PipeWire hardware discovery and audio node resolution."""

import glob
import json
import os
import re
import subprocess

from .constants import (
    DEVICE_REGISTRY,
    SPATIAL_OUT_NAME,
    SPATIAL_SINK_NAME,
    VID_RAZER,
    _caps,
)
from .hid import set_default_domain
from .storage import load_audio_target, read_text_safe

_ACTIVE_DEVICE_INFO = None


def reset_device_cache():
    global _ACTIVE_DEVICE_INFO
    _ACTIVE_DEVICE_INFO = None


def parse_hidraw_uevent(content):
    vid = pid = bus = hid_name = ""
    for line in content.splitlines():
        if line.startswith("HID_ID="):
            parts = line.split("=", 1)[1].strip().split(":")
            if len(parts) == 3:
                bus, vid, pid = parts[0].upper(), parts[1].upper(), parts[2].upper()
        elif line.startswith("HID_NAME="):
            hid_name = line.split("=", 1)[1].strip()
    return bus, vid, pid, hid_name


def read_sys_power_supply_battery():
    """Read battery/charging from UPower/kernel power_supply for HID or Bluetooth Razer headsets."""
    for p in sorted(glob.glob("/sys/class/power_supply/*")):
        bn = os.path.basename(p).lower()
        model_name = read_text_safe(os.path.join(p, "model_name"), "").strip().lower()
        if (
            "blackshark" in bn
            or "blackshark" in model_name
            or "kraken" in bn
            or "kraken" in model_name
            or ("razer" in bn and "headset" in bn)
        ):
            try:
                cap = int(read_text_safe(os.path.join(p, "capacity"), "-1").strip())
                st = read_text_safe(os.path.join(p, "status"), "").strip()
                if cap >= 0 and st not in ("", "Unknown", "Disconnected"):
                    return True, cap, (st == "Charging")
            except Exception:
                pass
    return False, None, False


def list_pactl_nodes(kind="sinks"):
    """Return non-virtual physical/Bluetooth PipeWire sinks or sources."""
    items = []
    try:
        out = subprocess.check_output(["pactl", "-f", "json", "list", kind], stderr=subprocess.DEVNULL, text=True)
        raw = json.loads(out)
        for entry in raw:
            name = entry.get("name", "")
            desc = entry.get("description") or (entry.get("properties") or {}).get("node.description") or name
            if not name or name.endswith(".monitor"):
                continue
            if name in ("easyeffects_sink", "easyeffects_source", SPATIAL_SINK_NAME, SPATIAL_OUT_NAME, "BlackShark_Sidetone"):
                continue
            if name.startswith("ee_"):
                continue
            items.append({"name": name, "desc": desc})
    except Exception:
        pass
    return items


def _infer_razer_usb_fallback(vid, pid, name, hidraw_path=None, transport="USB HID"):
    low = (name or "").lower()
    is_kraken = "kraken" in low
    series = "kraken" if is_kraken else "blackshark"
    has_haptics = any(k in low for k in ("hypersense", "v3 pro", "v4 pro"))
    has_mix = "tournament" in low
    has_bat = any(k in low for k in ("v3 pro", "v4 pro", "hyperspeed", "2.4", "wireless"))
    default_name = "Razer Kraken (USB)" if is_kraken else "Razer BlackShark (USB)"
    return {
        "id": f"{series}_usb_{pid[-4:].lower()}",
        "series": series,
        "name": name or default_name,
        "vid": vid[-4:] if vid else "1532",
        "pid": pid[-4:] if pid else "",
        "transport": transport,
        "protocol": "audio_only",
        "domain": 0x00,
        "hidraw": hidraw_path,
        "present": True,
        "capabilities": _caps(
            battery=has_bat,
            charging=has_bat,
            hw_eq=False,
            haptics=has_haptics,
            game_chat_mix=has_mix,
        ),
    }


def _match_device_to_target(candidates, target_sink, sinks):
    """Select the connected Razer device that best matches an explicit audio_target sink."""
    if not candidates or not target_sink or target_sink == "auto":
        return None
    desc = ""
    for s in sinks:
        if s["name"] == target_sink:
            desc = s.get("desc", "")
            break
    target_tokens = set(re.findall(r"[a-z0-9]+", f"{target_sink} {desc}".lower()))
    want_series = "kraken" if "kraken" in target_tokens else ("blackshark" if "blackshark" in target_tokens else "")

    best = None
    best_score = 0
    for cand in candidates:
        if want_series and cand.get("series") != want_series:
            continue
        name_tokens = [t for t in re.findall(r"[a-z0-9]+", (cand.get("name") or "").lower()) if t != "razer"]
        score = sum(10 for t in name_tokens if t in target_tokens)
        if cand.get("series") == want_series and want_series:
            score += 20
        if "hs" in name_tokens and "hyperspeed" in target_tokens:
            score += 5
        if score > best_score:
            best_score = score
            best = cand
    return best


def detect_blackshark_device(force_refresh=False):
    """Detect connected Razer BlackShark or Kraken hardware across HID, USB, Bluetooth, and PipeWire."""
    global _ACTIVE_DEVICE_INFO
    if _ACTIVE_DEVICE_INFO is not None and not force_refresh:
        return _ACTIVE_DEVICE_INFO

    candidates = []
    seen_vid_pid = set()

    for p in sorted(glob.glob("/sys/class/hidraw/hidraw*")):
        content = read_text_safe(os.path.join(p, "device/uevent"), "")
        if not content:
            continue
        bus, vid, pid, hid_name = parse_hidraw_uevent(content)
        if bus == "0003" and vid == VID_RAZER:
            dev_path = f"/dev/{os.path.basename(p)}"
            rw_path = dev_path if (os.path.exists(dev_path) and os.access(dev_path, os.W_OK)) else None
            reg = DEVICE_REGISTRY.get((vid, pid))
            if reg:
                info = dict(reg)
                info["capabilities"] = dict(reg["capabilities"])
                info["vid"] = vid[-4:]
                info["pid"] = pid[-4:]
                info["hidraw"] = rw_path
                info["present"] = True
                info["_tier"] = 1
                candidates.append(info)
                seen_vid_pid.add((vid, pid))
            else:
                low_hid = hid_name.lower()
                if "blackshark" in low_hid or "kraken" in low_hid:
                    info = _infer_razer_usb_fallback(vid, pid, hid_name, hidraw_path=rw_path, transport="USB HID")
                    info["_tier"] = 2
                    candidates.append(info)
                    seen_vid_pid.add((vid, pid))

    for udir in sorted(glob.glob("/sys/bus/usb/devices/*")):
        v_raw = read_text_safe(os.path.join(udir, "idVendor"), "").strip().upper()
        p_raw = read_text_safe(os.path.join(udir, "idProduct"), "").strip().upper()
        if not v_raw or not p_raw:
            continue
        v_hex = "0000" + v_raw
        p_hex = "0000" + p_raw
        if (v_hex, p_hex) in seen_vid_pid:
            continue
        reg = DEVICE_REGISTRY.get((v_hex, p_hex))
        if reg:
            info = dict(reg)
            info["capabilities"] = dict(reg["capabilities"])
            info["vid"] = v_hex[-4:]
            info["pid"] = p_hex[-4:]
            info["hidraw"] = None
            info["present"] = True
            info["_tier"] = 3
            candidates.append(info)
            seen_vid_pid.add((v_hex, p_hex))
        elif v_hex == VID_RAZER:
            prod_name = read_text_safe(os.path.join(udir, "product"), "").strip()
            low_prod = prod_name.lower()
            if "blackshark" in low_prod or "kraken" in low_prod:
                info = _infer_razer_usb_fallback(v_hex, p_hex, prod_name, hidraw_path=None, transport="USB Audio")
                info["_tier"] = 4
                candidates.append(info)
                seen_vid_pid.add((v_hex, p_hex))

    for p in sorted(glob.glob("/sys/class/hidraw/hidraw*")):
        content = read_text_safe(os.path.join(p, "device/uevent"), "")
        if not content:
            continue
        bus, vid, pid, hid_name = parse_hidraw_uevent(content)
        low_hid = hid_name.lower()
        if bus == "0005" and ("blackshark" in low_hid or "kraken" in low_hid or vid == VID_RAZER):
            is_kraken = "kraken" in low_hid
            series = "kraken" if is_kraken else "blackshark"
            candidates.append({
                "id": f"{series}_bt",
                "series": series,
                "name": hid_name or ("Razer Kraken (Bluetooth)" if is_kraken else "Razer BlackShark (Bluetooth)"),
                "vid": vid[-4:] if vid else "",
                "pid": pid[-4:] if pid else "",
                "transport": "Bluetooth",
                "protocol": "audio_only",
                "domain": 0x00,
                "hidraw": None,
                "present": True,
                "capabilities": _caps(battery=True, charging=False, hw_eq=False),
                "_tier": 5,
            })

    target = load_audio_target()
    target_sink = target.get("sink", "auto")
    sinks = list_pactl_nodes("sinks") if (candidates and target_sink != "auto") or not candidates else []

    if candidates:
        chosen = _match_device_to_target(candidates, target_sink, sinks)
        if chosen is None:
            candidates.sort(key=lambda c: (c.get("_tier", 99), 0 if c.get("hidraw") else 1))
            chosen = candidates[0]
        chosen.pop("_tier", None)
        for c in candidates:
            c.pop("_tier", None)
        set_default_domain(chosen.get("domain", 0x80))
        _ACTIVE_DEVICE_INFO = chosen
        return chosen

    razer_sinks = []
    for s in sinks:
        low_n = s["name"].lower()
        low_d = s["desc"].lower()
        if any(k in low_n or k in low_d for k in ("blackshark", "kraken", "razer")):
            razer_sinks.append(s)
    if razer_sinks:
        s = sorted(razer_sinks, key=lambda x: (1 if "chat" in (x["name"] + x["desc"]).lower() else 0))[0]
        low_n = s["name"].lower()
        low_d = s["desc"].lower()
        is_bt = low_n.startswith("bluez_")
        is_kraken = ("kraken" in low_n or "kraken" in low_d)
        series = "kraken" if is_kraken else "blackshark"
        default_title = "Razer Kraken" if is_kraken else "Razer BlackShark"
        info = {
            "id": f"{series}_bt" if is_bt else f"{series}_pipewire",
            "series": series,
            "name": s["desc"] if ("blackshark" in low_d or "kraken" in low_d) else default_title,
            "vid": "1532",
            "pid": "",
            "transport": "Bluetooth" if is_bt else "USB / Audio",
            "protocol": "audio_only",
            "domain": 0x00,
            "hidraw": None,
            "present": True,
            "capabilities": _caps(
                battery=is_bt,
                charging=False,
                hw_eq=False,
                haptics=any(k in low_d for k in ("hypersense", "v3 pro", "v4 pro")),
                game_chat_mix=("tournament" in low_d),
            ),
        }
        _ACTIVE_DEVICE_INFO = info
        return info

    if target_sink != "auto":
        matched_sink = next((s for s in sinks if s["name"] == target["sink"]), None)
        if matched_sink is not None:
            low_d = matched_sink.get("desc", "").lower()
            is_kraken = "kraken" in low_d or "kraken" in matched_sink.get("name", "").lower()
            series = "kraken" if is_kraken else "blackshark"
            info = {
                "id": f"{series}_analog",
                "series": series,
                "name": "Razer Kraken (3.5mm / Analog)" if is_kraken else "Razer BlackShark (3.5mm / Analog)",
                "vid": "",
                "pid": "",
                "transport": "3.5mm / Analog",
                "protocol": "audio_only",
                "domain": 0x00,
                "hidraw": None,
                "present": True,
                "capabilities": _caps(),
            }
            _ACTIVE_DEVICE_INFO = info
            return info

    info = {
        "id": "blackshark_unplugged",
        "series": "blackshark",
        "name": "Razer Headset",
        "vid": "1532",
        "pid": "",
        "transport": "",
        "protocol": "none",
        "domain": 0x80,
        "hidraw": None,
        "present": False,
        "capabilities": _caps(battery=True, charging=True, hw_eq=False),
    }
    _ACTIVE_DEVICE_INFO = info
    return info


def find_hidraw_device(force_refresh=False):
    info = detect_blackshark_device(force_refresh=force_refresh)
    if info.get("protocol") == "v2_hs_hid":
        return info.get("hidraw")
    return None


def _extract_alsa_card_key(node_name):
    if not node_name:
        return ""
    m = re.match(r"^(?:alsa_output|alsa_input)\.(.+?)\.(?:analog|mono|iec958|pro)", node_name)
    return m.group(1).lower() if m else ""


def _pick_razer_audio_node(nodes, is_source=False, preferred_sink=None):
    best = None
    best_score = -1
    pref_card = _extract_alsa_card_key(preferred_sink)
    pref_low = (preferred_sink or "").lower()
    pref_series = "kraken" if "kraken" in pref_low else ("blackshark" if "blackshark" in pref_low else "")

    for n in nodes:
        low_n = n["name"].lower()
        low_d = n["desc"].lower()
        combined = f"{low_n} {low_d}"
        is_family = ("blackshark" in combined) or ("kraken" in combined)
        is_razer = "razer" in combined
        if not (is_family or is_razer):
            continue
        score = 100 if is_family else 50
        if pref_card and pref_card in low_n:
            score += 200
        elif pref_series and pref_series in combined:
            score += 50
        if not is_source:
            if "game" in combined:
                score += 20
            elif "chat" in combined:
                score -= 20
        if low_n.startswith("alsa_"):
            score += 5
        if score > best_score:
            best_score = score
            best = n["name"]
    return best


def get_blackshark_sink_name():
    nodes = list_pactl_nodes("sinks")
    target = load_audio_target()
    t_sink = target.get("sink", "auto")
    if t_sink and t_sink != "auto":
        for n in nodes:
            if n["name"] == t_sink:
                return t_sink

    picked = _pick_razer_audio_node(nodes, is_source=False)
    if picked:
        return picked

    try:
        out = subprocess.check_output(["wpctl", "status"], text=True, stderr=subprocess.DEVNULL)
        in_sinks = False
        for line in out.splitlines():
            if "Sinks:" in line:
                in_sinks = True
                continue
            if in_sinks:
                if line.strip().startswith("├─") or line.strip().startswith("└─") or "Sources:" in line:
                    break
                if any(k in line for k in ("BlackShark", "Kraken", "Razer")):
                    parts = line.split(".")
                    if parts:
                        num = parts[0].replace("*", "").replace("│", "").strip()
                        if num.isdigit():
                            insp = subprocess.check_output(["wpctl", "inspect", num], text=True, stderr=subprocess.DEVNULL)
                            for insp_line in insp.splitlines():
                                if "node.name =" in insp_line:
                                    return insp_line.split("=")[1].strip().strip('"')
    except Exception:
        pass
    if nodes:
        return nodes[0]["name"]
    return None


def get_blackshark_source_name():
    nodes = list_pactl_nodes("sources")
    target = load_audio_target()
    t_src = target.get("source", "auto")
    if t_src and t_src != "auto":
        for n in nodes:
            if n["name"] == t_src:
                return t_src

    pref_sink = target.get("sink", "auto")
    if not pref_sink or pref_sink == "auto":
        pref_sink = get_blackshark_sink_name()
    return _pick_razer_audio_node(nodes, is_source=True, preferred_sink=pref_sink)


def cmd_list_audio_devices():
    print(json.dumps({
        "sinks": list_pactl_nodes("sinks"),
        "sources": list_pactl_nodes("sources"),
        "current": load_audio_target(),
    }, ensure_ascii=False))


def cmd_probe_hid():
    dev_info = detect_blackshark_device()
    hid_nodes = []
    for p in sorted(glob.glob("/sys/class/hidraw/hidraw*")):
        content = read_text_safe(os.path.join(p, "device/uevent"), "")
        if not content:
            continue
        bus, vid, pid, hid_name = parse_hidraw_uevent(content)
        low_name = hid_name.lower()
        if vid == VID_RAZER or "blackshark" in low_name or "kraken" in low_name:
            dev_path = f"/dev/{os.path.basename(p)}"
            rdesc_path = os.path.join(p, "device/report_descriptor")
            rdesc_len = 0
            rdesc_head = ""
            if os.path.exists(rdesc_path):
                try:
                    with open(rdesc_path, "rb") as rf:
                        raw = rf.read()
                    rdesc_len = len(raw)
                    rdesc_head = raw[:16].hex()
                except Exception:
                    pass
            hid_nodes.append({
                "node": dev_path,
                "bus": bus,
                "vid": vid,
                "pid": pid,
                "name": hid_name,
                "writable": os.access(dev_path, os.W_OK),
                "report_desc_bytes": rdesc_len,
                "report_desc_head": rdesc_head,
                "registry_match": (vid, pid) in DEVICE_REGISTRY,
            })

    usb_devices = []
    for udir in sorted(glob.glob("/sys/bus/usb/devices/*")):
        vid_raw = read_text_safe(os.path.join(udir, "idVendor"), "").strip().upper()
        pid_raw = read_text_safe(os.path.join(udir, "idProduct"), "").strip().upper()
        if not vid_raw or not pid_raw or vid_raw != "1532":
            continue
        usb_devices.append({
            "sysfs": os.path.basename(udir),
            "vid": vid_raw,
            "pid": pid_raw,
            "product": read_text_safe(os.path.join(udir, "product"), "").strip(),
            "manufacturer": read_text_safe(os.path.join(udir, "manufacturer"), "").strip(),
            "registry_match": ("0000" + vid_raw, "0000" + pid_raw) in DEVICE_REGISTRY,
        })

    power_nodes = []
    for p in sorted(glob.glob("/sys/class/power_supply/*")):
        bn = os.path.basename(p)
        mname = read_text_safe(os.path.join(p, "model_name"), "").strip()
        if any(k in (bn + " " + mname).lower() for k in ("razer", "blackshark", "kraken")):
            cap_txt = read_text_safe(os.path.join(p, "capacity"), "").strip()
            cap_val = int(cap_txt) if cap_txt.isdigit() else None
            power_nodes.append({
                "node": bn,
                "model_name": mname,
                "capacity": cap_val,
                "status": read_text_safe(os.path.join(p, "status"), "").strip(),
            })

    report = {
        "detected": dev_info,
        "hidraw_nodes": hid_nodes,
        "usb_devices": usb_devices,
        "power_supply_nodes": power_nodes,
        "audio_sinks": list_pactl_nodes("sinks"),
        "audio_sources": list_pactl_nodes("sources"),
    }
    print(json.dumps(report, indent=2, ensure_ascii=False))
