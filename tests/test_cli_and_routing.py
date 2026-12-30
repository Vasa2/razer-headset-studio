"""Focused tests for CLI dispatch, volume-sync subscribe handling, and sidetone guards."""

import os
import sys
import unittest
from unittest import mock

PLUGIN_ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
sys.path.insert(0, os.path.join(PLUGIN_ROOT, "bin"))

from rhs_ctl import cli, mic, volume_sync  # noqa: E402


class CliAndRoutingTests(unittest.TestCase):
    def test_cli_dispatch_rgb_reject_and_audio_cmds(self):
        with self.assertRaises(SystemExit) as ctx:
            cli.main(["rhs-ctl", "rgb", "static"])
        self.assertEqual(ctx.exception.code, 1)

        with mock.patch.object(cli, "cmd_crossfeed") as m_cf:
            cli.main(["rhs-ctl", "crossfeed", "on"])
        m_cf.assert_called_once_with("on")

        with mock.patch.object(cli, "cmd_air_clarity") as m_air:
            cli.main(["rhs-ctl", "air-clarity", "set", "6"])
        m_air.assert_called_once_with("set", "6")

        with mock.patch.object(cli, "cmd_dsp_quality") as m_q:
            cli.main(["rhs-ctl", "dsp-quality", "hifi"])
        m_q.assert_called_once_with("hifi")

        with mock.patch.object(cli, "cmd_pre_limiter_boost") as m_plb:
            cli.main(["rhs-ctl", "pre-limiter-boost", "4"])
        m_plb.assert_called_once_with("4")

    def test_volume_sync_process_subscribe_line_mirrors_virtual_to_hw(self):
        snap = {
            "alsa_output.razer": (60, False),
            volume_sync.SPATIAL_SINK_NAME: (75, False),
        }
        with (
            mock.patch("os.path.exists", return_value=False),
            mock.patch.object(volume_sync, "get_sinks_volume_mute_map", return_value=snap),
            mock.patch.object(volume_sync, "get_current_default_sink", return_value=volume_sync.SPATIAL_SINK_NAME),
            mock.patch.object(volume_sync, "set_sink_volume_percent") as set_vol,
            mock.patch.object(volume_sync, "set_sink_muted") as set_mute,
        ):
            hw, st, _mt, _ht, ign = volume_sync._process_subscribe_line(
                "Event 'change' on sink #10",
                "alsa_output.razer",
                (60, False, 60, False),
                0.0,
                0.0,
                100.0,
            )
        self.assertEqual(hw, "alsa_output.razer")
        self.assertEqual(st, (75, False, 75, False))
        self.assertGreater(ign, 100.0)
        set_vol.assert_called_once_with("alsa_output.razer", 75)
        set_mute.assert_not_called()

    def test_sidetone_disable_and_missing_loopback_warning(self):
        with (
            mock.patch.object(mic, "load_sidetone", return_value={"enabled": True, "level": 8}),
            mock.patch.object(mic, "save_sidetone") as save_st,
            mock.patch.object(mic, "_stop_sidetone_loopback") as stop_lb,
        ):
            mic.cmd_sidetone(None, "off")
        save_st.assert_called_once_with({"enabled": False, "level": 8})
        stop_lb.assert_called_once()

        with (
            mock.patch.object(mic, "load_sidetone", return_value={"enabled": False, "level": 10}),
            mock.patch.object(mic, "save_sidetone"),
            mock.patch.object(mic, "_stop_sidetone_loopback"),
            mock.patch("shutil.which", return_value=None),
        ):
            mic.cmd_sidetone(None, "on")


if __name__ == "__main__":
    unittest.main()
