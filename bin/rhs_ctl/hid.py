"""Locked USB HID protocol client for Razer BlackShark wireless/wired headsets."""

from contextlib import contextmanager
import fcntl
import os
import select
import time

from .constants import HID_LOCK_FILE, parse_toggle_action

_seq_counter = 1
_default_domain = 0x80


def set_default_domain(domain):
    global _default_domain
    _default_domain = domain & 0xFF


def get_default_domain():
    return _default_domain


def next_seq():
    global _seq_counter
    seq = 0x60 | (_seq_counter & 0x1F)
    _seq_counter += 1
    return seq


def build_packet(cmd, val_bytes=None, domain=None, seq=None):
    """Build a 64-byte Razer HID feature report packet with XOR checksum."""
    if domain is None:
        domain = _default_domain
    if val_bytes is None:
        val_bytes = []
    count = len(val_bytes)
    length = 4 + count if count > 0 else 4
    p = bytearray(63)
    p[0] = 0x00
    p[1] = seq if seq is not None else next_seq()
    p[5] = min(max(4, length), 60)
    p[7] = 0x00
    p[8] = domain & 0xFF
    p[9] = cmd & 0xFF
    p[10] = 0x00
    p[11] = count & 0xFF
    for i, b in enumerate(val_bytes[:48]):
        p[12 + i] = b & 0xFF
    xor = 0x02
    for i in range(61):
        xor ^= p[i]
    p[61] = xor
    p[62] = 0x00
    return bytes([0x02]) + bytes(p)


@contextmanager
def hid_device_lock():
    """Serialize hidraw access across concurrent CLI invocations and timers."""
    os.makedirs(os.path.dirname(HID_LOCK_FILE), exist_ok=True)
    lock_fd = os.open(HID_LOCK_FILE, os.O_CREAT | os.O_RDWR, 0o600)
    try:
        fcntl.flock(lock_fd, fcntl.LOCK_EX)
        yield
    finally:
        try:
            fcntl.flock(lock_fd, fcntl.LOCK_UN)
        finally:
            os.close(lock_fd)


def send_command(fd, cmd, val_bytes=None, domain=None):
    if fd is None:
        return False
    pkt = build_packet(cmd, val_bytes, domain)
    with hid_device_lock():
        try:
            os.write(fd, pkt)
        except OSError:
            return False
    time.sleep(0.03)
    return True


def query_register(fd, cmd, domain=None, timeout=0.12):
    if fd is None:
        return None
    pkt = build_packet(cmd, [], domain)
    with hid_device_lock():
        try:
            os.write(fd, pkt)
        except OSError:
            return None
        deadline = time.monotonic() + timeout
        while True:
            remaining = deadline - time.monotonic()
            if remaining <= 0:
                return None
            try:
                r, _, _ = select.select([fd], [], [], min(0.03, remaining))
                if r:
                    raw = os.read(fd, 64)
                    if len(raw) == 64 and raw[0] == 0x02 and raw[10] == cmd:
                        return raw
            except OSError:
                return None


def raw_write_hardware_bands(fd, bands):
    if fd is None:
        return False
    wire_values = [max(0, min(15, int(b) + 5)) for b in bands]
    ok = True
    ok &= send_command(fd, 0x9E, [0x01])
    ok &= send_command(fd, 0x9D, [0x00])
    ok &= send_command(fd, 0x93, [0xFF])
    ok &= send_command(fd, 0x95, wire_values)
    ok &= send_command(fd, 0x93, [0xFF])
    return ok


def cmd_sleep(fd, mins):
    try:
        val = max(0, min(255, int(str(mins).strip())))
    except (ValueError, TypeError):
        print(f"Error: Invalid sleep timeout '{mins}' (expected integer 0-255)")
        raise SystemExit(1)
    send_command(fd, 0xAC, [val])
    print(f"OK: Sleep timer set to {val} minutes")


def cmd_led(fd, mode_str):
    m = str(mode_str).lower().strip()
    if m in ("off", "0", "disable", "disabled"):
        mode = 0
    elif m in ("on", "1", "enable", "enabled", "status", "link", "white"):
        mode = 1
    elif m in ("2", "battery"):
        mode = 2
    elif m in ("3", "warning", "warn", "blink"):
        mode = 3
    else:
        try:
            mode = max(0, min(3, int(m)))
        except ValueError:
            mode = 1
    send_command(fd, 0xE6, [mode], domain=0x00)
    print(f"OK: Dongle LED set to mode {mode}")


def cmd_dnd(fd, val_str):
    val = 1 if parse_toggle_action(val_str) else 0
    send_command(fd, 0xA7, [val])
    print(f"OK: Bluetooth DND {'enabled' if val else 'disabled'}")
