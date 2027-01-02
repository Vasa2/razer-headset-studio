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

    def test_cmd_sync_skips_redundant_spatial_restart_when_state_matches(self):
        import tempfile

        with tempfile.TemporaryDirectory() as tmp:
            hrir_dir = os.path.join(tmp, "hrir")
            os.makedirs(hrir_dir, exist_ok=True)
            wav = os.path.join(hrir_dir, "razer_thx.wav")
            with open(wav, "wb") as f:
                f.write(b"RIFF")
            active = os.path.join(hrir_dir, "active.wav")
            os.symlink(wav, active)
            sp_conf = os.path.join(tmp, "spatial-7.1.conf")
            with open(sp_conf, "w", encoding="utf-8") as f:
                f.write('{ type = builtin label = convolver name = c config = { filename = "a.wav" gain = 1.080 } }\n')
            with (
                mock.patch.object(volume_sync, "CONFIG_DIR", tmp),
                mock.patch.object(volume_sync, "HRIR_DIR", hrir_dir),
                mock.patch.object(volume_sync, "ACTIVE_HRIR", active),
                mock.patch.object(volume_sync, "ensure_runtime_environment"),
                mock.patch.object(volume_sync, "detect_blackshark_device", return_value={"capabilities": {}}),
                mock.patch.object(volume_sync, "load_eq_mode", return_value={"mode": "software", "software_preset": "Main"}),
                mock.patch.object(volume_sync, "load_spatial_state", return_value={"enabled": True, "profile": "razer_thx"}),
                mock.patch.object(volume_sync, "load_sidetone", return_value={"enabled": False, "level": 10}),
                mock.patch.object(volume_sync, "cmd_sidetone"),
                mock.patch.object(volume_sync, "apply_mic_settings"),
                mock.patch.object(volume_sync, "ensure_volume_sync_service_running"),
                mock.patch.object(volume_sync, "get_current_default_sink", return_value=volume_sync.SPATIAL_SINK_NAME),
                mock.patch.object(volume_sync, "is_spatial_service_running", return_value=True),
                mock.patch.object(volume_sync, "cmd_spatial_profile") as m_prof,
                mock.patch.object(volume_sync, "_spatial_enable") as m_en,
                mock.patch.object(volume_sync, "_spatial_disable") as m_dis,
                mock.patch.object(volume_sync, "ensure_spatial_out_linked_to_easyeffects") as m_link,
                mock.patch.object(volume_sync, "apply_output_dsp") as m_dsp,
            ):
                volume_sync.cmd_sync(None)
            m_prof.assert_not_called()
            m_en.assert_not_called()
            m_dis.assert_not_called()
            m_link.assert_called_once()
            m_dsp.assert_called_once()

    def test_cli_dispatch_export_and_import(self):
        with mock.patch.object(cli, "export_config_backup", return_value=["bass_boost.json"]) as m_exp:
            cli.main(["rhs-ctl", "export", "/tmp/rhs_test.json"])
        m_exp.assert_called_once_with("/tmp/rhs_test.json")

        with (
            mock.patch.object(cli, "import_config_backup", return_value=["bass_boost.json"]) as m_imp,
            mock.patch.object(cli, "cmd_sync") as m_sync,
        ):
            cli.main(["rhs-ctl", "import", "/tmp/rhs_test.json"])
        m_imp.assert_called_once_with("/tmp/rhs_test.json")
        m_sync.assert_called_once()

        with mock.patch.object(cli, "import_config_backup", side_effect=ValueError("bad backup")):
            with self.assertRaises(SystemExit) as ctx:
                cli.main(["rhs-ctl", "import", "/tmp/bad.json"])
            self.assertEqual(ctx.exception.code, 1)

    def test_get_status_reports_sinks_over_100_warning(self):
        snap = {
            "alsa_output.razer": (100, False),
            "easyeffects_sink": (135, False),
            "bluez_output.test": (110, True),
        }
        with (
            mock.patch.object(volume_sync, "get_sinks_volume_mute_map", return_value=snap),
            mock.patch.object(volume_sync, "get_system_check", return_value={}),
            mock.patch.object(volume_sync, "get_spatial_status", return_value={}),
            mock.patch.object(volume_sync, "is_sidetone_loopback_running", return_value=False),
        ):
            st = volume_sync.get_status(None, {"present": False, "capabilities": {}})
        self.assertEqual(st["audio_warnings"], {"sinks_over_100": ["bluez_output.test", "easyeffects_sink"]})


if __name__ == "__main__":
    unittest.main()
