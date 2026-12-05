"""Tests for Razer USB HID protocol packet encoding and error-resilient I/O."""

import errno
import os
import sys
import unittest
from unittest import mock

PLUGIN_ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
sys.path.insert(0, os.path.join(PLUGIN_ROOT, "bin"))

from rhs_ctl import hid  # noqa: E402


class HidProtocolTests(unittest.TestCase):
    def test_build_packet_checksum_and_fields(self):
        pkt = hid.build_packet(0x95, [0, 5, 11], domain=0x80, seq=0x65)
        self.assertEqual(len(pkt), 64)
        self.assertEqual(pkt[0], 0x02)
        self.assertEqual(pkt[2], 0x65)
        self.assertEqual(pkt[6], 7)
        self.assertEqual(pkt[9], 0x80)
        self.assertEqual(pkt[10], 0x95)
        self.assertEqual(pkt[12], 3)
        self.assertEqual(list(pkt[13:16]), [0, 5, 11])

        expected_xor = 0x02
        for b in pkt[1:62]:
            expected_xor ^= b
        self.assertEqual(pkt[62], expected_xor)
        self.assertEqual(pkt[63], 0x00)

    def test_raw_write_hardware_bands_applies_offset_and_sequence(self):
        written_cmds = []

        def fake_send(fd, cmd, val_bytes=None, domain=None):
            written_cmds.append((cmd, list(val_bytes or [])))
            return True

        with mock.patch.object(hid, "send_command", side_effect=fake_send):
            ok = hid.raw_write_hardware_bands(42, [-9, 0, 6, -20, 99, 1, -1, 2, 3, -5])

        self.assertTrue(ok)
        self.assertEqual([c for c, _ in written_cmds], [0x9E, 0x9D, 0x93, 0x95, 0x93])
        self.assertEqual(written_cmds[3][1], [0, 5, 11, 0, 15, 6, 4, 7, 8, 0])

    def test_send_and_query_handle_oserror_cleanly(self):
        with mock.patch("os.write", side_effect=OSError(errno.ENODEV, "No such device")):
            self.assertFalse(hid.send_command(99, 0x21))
            self.assertIsNone(hid.query_register(99, 0x21, timeout=0.05))

    def test_query_register_ignores_unrelated_and_returns_match(self):
        wrong_pkt = bytearray(64)
        wrong_pkt[0] = 0x02
        wrong_pkt[10] = 0x99

        good_pkt = bytearray(64)
        good_pkt[0] = 0x02
        good_pkt[10] = 0x21
        good_pkt[13] = 87

        with (
            mock.patch("os.write", return_value=64),
            mock.patch("select.select", return_value=([99], [], [])),
            mock.patch("os.read", side_effect=[bytes(wrong_pkt), bytes(good_pkt)]),
        ):
            res = hid.query_register(99, 0x21, timeout=0.2)

        self.assertIsNotNone(res)
        self.assertEqual(res[13], 87)


if __name__ == "__main__":
    unittest.main()
