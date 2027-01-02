"""Tests for unified EQ parsing, parametric biquad evaluation, and file picker output."""

import json
import math
import os
import sys
import unittest
from unittest import mock

PLUGIN_ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
sys.path.insert(0, os.path.join(PLUGIN_ROOT, "bin"))

from rhs_ctl import constants, eq, hid, mic  # noqa: E402


class EqParserAndMathTests(unittest.TestCase):
    def test_biquad_eval_bell_shelf_and_mute(self):
        bell = {"frequency": 1000.0, "gain": 6.0, "q": 2.0, "type": "Bell", "mute": False}
        self.assertAlmostEqual(eq.eval_parametric_filter_db(bell, 1000.0), 6.0, places=2)
        self.assertLess(abs(eq.eval_parametric_filter_db(bell, 100.0)), 0.2)

        muted = dict(bell, mute=True)
        self.assertEqual(eq.eval_parametric_filter_db(muted, 1000.0), 0.0)

        low_shelf = {"frequency": 105.0, "gain": 8.0, "q": 0.70, "type": "Low-shelf", "mute": False}
        self.assertAlmostEqual(eq.eval_parametric_filter_db(low_shelf, 20.0), 8.0, places=1)
        self.assertAlmostEqual(eq.eval_parametric_filter_db(low_shelf, 16000.0), 0.0, places=1)

        high_shelf = {"frequency": 8000.0, "gain": -5.0, "q": 0.70, "type": "High-shelf", "mute": False}
        self.assertAlmostEqual(eq.eval_parametric_filter_db(high_shelf, 50.0), 0.0, places=1)
        self.assertAlmostEqual(eq.eval_parametric_filter_db(high_shelf, 20000.0), -4.3, delta=0.8)

    def test_parse_autoeq_parametric_preserves_preamp_and_filters(self):
        apo = (
            "Preamp: -8.4 dB\n"
            "Filter 1: ON LSC Fc 105.0 Hz Gain 7.9 dB Q 0.70\n"
            "Filter 2: ON PK Fc 1000 Hz Gain -4.5 dB Q 1.50\n"
            "Filter 3: ON HSC Fc 10000 Hz Gain 2.0 dB Q 0.70\n"
        )
        sw = eq.parse_software_eq_content(apo)
        self.assertEqual(sw["preamp"], -8.4)
        self.assertEqual(len(sw["parametric_bands"]), 3)
        self.assertEqual(sw["parametric_bands"][0]["type"], "Low-shelf")
        self.assertEqual(sw["parametric_bands"][1]["type"], "Bell")
        self.assertEqual(sw["parametric_bands"][2]["type"], "High-shelf")
        self.assertAlmostEqual(sw["bands"][5], -4.5, delta=0.5)
        self.assertGreater(sw["bands"][0], 6.5)

        hw = eq.parse_eq_content(apo)
        self.assertTrue(all(isinstance(x, int) and -9 <= x <= 6 for x in hw))

    def test_parse_graphiceq_with_log_interpolation(self):
        txt = "GraphicEQ: 20 -6.0; 40 0.0; 80 6.0; 16000 -2.0"
        sw = eq.parse_software_eq_content(txt)
        # 31 Hz lies between 20 and 40 Hz -> should interpolate smoothly below 0.0
        self.assertLess(sw["bands"][0], 0.0)
        self.assertGreater(sw["bands"][0], -6.0)
        # 62 Hz lies between 40 and 80 Hz -> midpoint near +3.8 dB
        self.assertGreater(sw["bands"][1], 2.0)
        self.assertLess(sw["bands"][1], 5.5)

    def test_parse_mic_json_and_ignore_raw_noise(self):
        ee_json = json.dumps({
            "input": {
                "equalizer": {
                    "input-gain": 0.0,
                    "left": {
                        f"band{i}": {"frequency": float(f), "gain": float(i - 5)}
                        for i, f in enumerate(constants.TARGET_MIC_FREQS)
                    },
                }
            }
        })
        bands = mic.parse_mic_eq_content(ee_json)
        self.assertEqual(bands, [-5.0, -4.0, -3.0, -2.0, -1.0, 0.0, 1.0, 2.0, 3.0, 4.0])
        # Unstructured prose numbers shouldn't become garbage mic EQ curves.
        self.assertEqual(mic.parse_mic_eq_content("some text with 1 2 3 4 5 6 7 8 9 10"), [0.0] * 10)

    def test_kdialog_preserves_spaces_in_filenames(self):
        fake_res = mock.Mock(returncode=0, stdout="/home/user/My EQ/Harman Profile.txt\n/tmp/a b.txt\n")
        with (
            mock.patch.dict("sys.modules", {"PySide6": None, "PySide6.QtWidgets": None}),
            mock.patch.object(eq, "has_file_dialog_tool", return_value=True),
            mock.patch("shutil.which", side_effect=lambda name: "/usr/bin/kdialog" if name == "kdialog" else None),
            mock.patch("subprocess.run", return_value=fake_res),
        ):
            paths, tool_ok = eq.pick_files_dialog("Title", "Filter")

        self.assertTrue(tool_ok)
        self.assertEqual(paths, ["/home/user/My EQ/Harman Profile.txt", "/tmp/a b.txt"])

    def test_missing_file_dialog_reports_no_tool(self):
        with mock.patch.object(eq, "has_file_dialog_tool", return_value=False):
            paths, tool_ok = eq.pick_files_dialog("Title", "Filter")
        self.assertEqual(paths, [])
        self.assertFalse(tool_ok)

    def test_graphiceq_ignores_nonpositive_freq_and_nan(self):
        parsed = eq.parse_software_eq_content("GraphicEQ: 0 -5.0; 25 nan; 100 3.0; 1000 -2.0")
        self.assertEqual(len(parsed["bands"]), 10)
        self.assertTrue(all(isinstance(b, float) and math.isfinite(b) for b in parsed["bands"]))
        self.assertEqual(parsed["bands"][2], 2.5)
        self.assertEqual(parsed["bands"][5], -2.0)

    def test_sw_eq_custom_preserves_preamp_and_clears_stale_parametric(self):
        saved = {}
        with (
            mock.patch.object(eq, "load_eq_mode", return_value={"mode": "software", "software_preset": "Main"}),
            mock.patch.object(eq, "load_user_software_profiles", return_value={"Main": {"preamp": -4.2, "bands": [0.0] * 10, "parametric_bands": [{"frequency": 100, "gain": 5.0, "type": "Bell"}]}}),
            mock.patch.object(eq, "save_user_software_profiles", side_effect=lambda d: saved.update(d)),
            mock.patch.object(eq, "update_dms_preset_list") as upd_dms,
            mock.patch.object(eq, "apply_output_dsp") as apply_dsp,
        ):
            eq.cmd_software_eq_custom(["1", "2", "0", "0", "0", "0", "0", "0", "-1", "-2"])
        self.assertEqual(saved["Main"]["preamp"], -4.2)
        self.assertEqual(saved["Main"]["bands"][0], 1.0)
        self.assertNotIn("parametric_bands", saved["Main"])
        upd_dms.assert_called_once()
        apply_dsp.assert_called_once()

    def test_eq_save_syncs_dms_preset_list_and_invalid_inputs_exit_cleanly(self):
        with (
            mock.patch.object(eq, "load_user_profiles", return_value={}),
            mock.patch.object(eq, "save_user_profiles"),
            mock.patch.object(eq, "update_dms_preset_list") as upd_dms,
            mock.patch.object(eq, "set_active_preset_name"),
        ):
            eq.cmd_eq_save(None, "Rock", ["2"] * 10)
        upd_dms.assert_called_once()

        for fn in (
            lambda: hid.cmd_sleep(None, "abc"),
            lambda: mic.cmd_sidetone_vol(None, "xyz"),
            lambda: eq._parse_band_numbers(["1", "nan"] + ["0"] * 8, -9.0, 6.0, True),
            lambda: eq._parse_band_numbers(["1", "oops"] + ["0"] * 8, -9.0, 6.0, False),
        ):
            with self.assertRaises(SystemExit) as ctx:
                fn()
            self.assertEqual(ctx.exception.code, 1)

    def test_output_and_mic_dsp_chain_order_and_safe_defaults(self):
        with (
            mock.patch.object(eq, "load_bass_boost", return_value={"enabled": True, "level": 8}),
            mock.patch.object(eq, "load_voice_clarity", return_value={"enabled": True, "level": 15}),
            mock.patch.object(eq, "load_sound_normalization", return_value={"enabled": True, "level": 15}),
            mock.patch.object(eq, "load_air_clarity", return_value={"enabled": False, "level": 3}),
            mock.patch.object(eq, "load_crossfeed", return_value={"enabled": True}),
            mock.patch.object(eq, "load_spatial_state", return_value={"enabled": False, "profile": "razer_thx"}),
            mock.patch.object(eq, "load_dsp_quality", return_value="low-latency"),
            mock.patch.object(eq, "load_eq_mode", return_value={"mode": "software", "software_preset": "Flat (0 dB)"}),
            mock.patch.object(eq, "load_software_profiles", return_value={"Flat (0 dB)": [0.0] * 10}),
            mock.patch.object(eq, "detect_blackshark_device", return_value={"capabilities": {"hw_eq": True}}),
        ):
            out = eq._build_output_preset_data()

        self.assertEqual(out["plugins_order"], ["equalizer", "bass_enhancer", "exciter", "autogain", "compressor", "crossfeed", "limiter"])
        self.assertEqual(out["crossfeed"]["fcut"], 700.0)
        self.assertEqual(out["crossfeed"]["feed"], 4.5)
        self.assertEqual(out["equalizer"]["left"]["band6"]["gain"], 15.0)
        self.assertLess(out["equalizer"]["left"]["band5"]["gain"], out["equalizer"]["left"]["band7"]["gain"])
        self.assertLess(out["equalizer"]["input-gain"], 0.0)
        self.assertEqual(out["bass_enhancer"]["floor"], 28.0)
        self.assertEqual(out["bass_enhancer"]["scope"], 100.0)
        self.assertEqual(out["bass_enhancer"]["harmonics"], 6.5)
        self.assertGreater(out["bass_enhancer"]["blend"], 0.0)
        self.assertEqual(out["bass_enhancer"]["amount"], 8.0)
        self.assertTrue(out["exciter"]["ceil-active"])
        self.assertEqual(out["exciter"]["scope"], 5500.0)
        self.assertEqual(out["autogain"]["reference"], "Geometric Mean (MSI)")
        self.assertEqual(out["autogain"]["target"], -8.0)
        self.assertEqual(out["autogain"]["silence-threshold"], -50.0)
        self.assertEqual(out["compressor"]["mode"], "Downward")
        self.assertEqual(out["compressor"]["hpf-mode"], "12 dB/oct")
        self.assertEqual(out["compressor"]["hpf-frequency"], 100.0)
        self.assertFalse(out["limiter"]["alr"])
        self.assertEqual(out["limiter"]["mode"], "Herm Wide")
        self.assertEqual(out["limiter"]["alr-knee"], -2.0)
        self.assertEqual(out["limiter"]["threshold"], -0.8)
        self.assertEqual(out["limiter"]["lookahead"], 2.0)
        self.assertEqual(out["limiter"]["attack"], 2.0)
        self.assertEqual(out["limiter"]["release"], 4.0)
        self.assertEqual(out["limiter"]["oversampling"], "Half x2/24 bit")

        # Standalone Air Clarity (1:1 dB), crossfeed auto-bypass in 7.1 Spatial, and Hi-Fi True Peak limiter
        with (
            mock.patch.object(eq, "load_bass_boost", return_value={"enabled": False, "level": 4}),
            mock.patch.object(eq, "load_voice_clarity", return_value={"enabled": True, "level": 4}),
            mock.patch.object(eq, "load_sound_normalization", return_value={"enabled": False, "level": 8}),
            mock.patch.object(eq, "load_air_clarity", return_value={"enabled": True, "level": 9}),
            mock.patch.object(eq, "load_crossfeed", return_value={"enabled": True}),
            mock.patch.object(eq, "load_spatial_state", return_value={"enabled": True, "profile": "sbx33"}),
            mock.patch.object(eq, "load_dsp_quality", return_value="hifi"),
            mock.patch.object(eq, "load_pre_limiter_boost", return_value={"level": 9}),
            mock.patch.object(eq, "load_eq_mode", return_value={"mode": "software", "software_preset": "Flat (0 dB)"}),
            mock.patch.object(eq, "load_software_profiles", return_value={"Flat (0 dB)": [0.0] * 10}),
            mock.patch.object(eq, "detect_blackshark_device", return_value={"capabilities": {"hw_eq": True}}),
        ):
            hifi = eq._build_output_preset_data()
        self.assertEqual(hifi["exciter"]["amount"], 9.0)
        self.assertNotIn("crossfeed", hifi["plugins_order"])
        self.assertFalse(hifi["limiter"]["alr"])
        self.assertEqual(hifi["limiter"]["mode"], "Herm Thin")
        self.assertEqual(hifi["limiter"]["threshold"], -0.3)
        self.assertEqual(hifi["limiter"]["oversampling"], "True Peak/24 bit")
        self.assertEqual(hifi["limiter"]["lookahead"], 5.0)
        self.assertEqual(hifi["limiter"]["release"], 10.0)
        self.assertEqual(hifi["limiter"]["input-gain"], 9.0)

        # Pure hardware DSP mode with all software enhancements disabled bypasses limiter for 0 ms latency
        with (
            mock.patch.object(eq, "load_bass_boost", return_value={"enabled": False, "level": 4}),
            mock.patch.object(eq, "load_voice_clarity", return_value={"enabled": False, "level": 4}),
            mock.patch.object(eq, "load_sound_normalization", return_value={"enabled": False, "level": 8}),
            mock.patch.object(eq, "load_air_clarity", return_value={"enabled": False, "level": 3}),
            mock.patch.object(eq, "load_crossfeed", return_value={"enabled": False}),
            mock.patch.object(eq, "load_pre_limiter_boost", return_value={"level": 0}),
            mock.patch.object(eq, "load_eq_mode", return_value={"mode": "hardware", "software_preset": "Flat (0 dB)"}),
            mock.patch.object(eq, "detect_blackshark_device", return_value={"capabilities": {"hw_eq": True}}),
        ):
            hw_bypass = eq._build_output_preset_data()
        self.assertEqual(hw_bypass["plugins_order"], [])

        # Non-zero Pre-Limiter Boost keeps limiter active even in hardware DSP mode
        with (
            mock.patch.object(eq, "load_bass_boost", return_value={"enabled": False, "level": 4}),
            mock.patch.object(eq, "load_voice_clarity", return_value={"enabled": False, "level": 4}),
            mock.patch.object(eq, "load_sound_normalization", return_value={"enabled": False, "level": 8}),
            mock.patch.object(eq, "load_air_clarity", return_value={"enabled": False, "level": 3}),
            mock.patch.object(eq, "load_crossfeed", return_value={"enabled": False}),
            mock.patch.object(eq, "load_pre_limiter_boost", return_value={"level": 3}),
            mock.patch.object(eq, "load_eq_mode", return_value={"mode": "hardware", "software_preset": "Flat (0 dB)"}),
            mock.patch.object(eq, "detect_blackshark_device", return_value={"capabilities": {"hw_eq": True}}),
        ):
            hw_boost = eq._build_output_preset_data()
        self.assertEqual(hw_boost["plugins_order"], ["limiter"])
        self.assertEqual(hw_boost["limiter"]["input-gain"], 3.0)

        with (
            mock.patch.object(mic, "load_mic_settings", return_value={"clarity_enabled": True, "gate_enabled": True, "gate_threshold": 40, "norm_enabled": True, "eq_preset": "boost"}),
            mock.patch.object(mic, "load_mic_profiles", return_value=constants.DEFAULT_MIC_PROFILES),
        ):
            inp = mic._build_mic_preset_data(mic.load_mic_settings())
        self.assertEqual(inp["plugins_order"], ["rnnoise", "gate", "equalizer", "autogain", "limiter"])
        self.assertEqual(inp["rnnoise"]["release"], 50.0)
        self.assertEqual(inp["gate"]["reduction"], -16.0)
        self.assertLess(inp["equalizer"]["input-gain"], -5.0)
        self.assertEqual(inp["autogain"]["reference"], "Geometric Mean (MSI)")
        self.assertEqual(inp["autogain"]["silence-threshold"], -48.0)
        self.assertFalse(inp["limiter"]["alr"])
        self.assertEqual(inp["limiter"]["mode"], "Herm Wide")
        self.assertEqual(inp["limiter"]["lookahead"], 1.0)
        self.assertEqual(inp["limiter"]["release"], 2.0)
        self.assertEqual(inp["limiter"]["oversampling"], "None")

        # Verify all factory software EQ presets have non-clipping headroom
        for name, entry in constants.DEFAULT_SW_PROFILES.items():
            pre = constants.get_software_profile_preamp(entry)
            pb = constants.get_software_profile_parametric(entry)
            gb = constants.get_software_profile_bands(entry)
            peak = max(
                sum(eq.eval_parametric_filter_db(b, 20.0 * (1000.0 ** (i / 119.0))) for b in pb)
                if pb
                else sum(eq.eval_parametric_filter_db({"frequency": constants.TARGET_FREQS[j], "gain": gb[j], "q": 1.4, "type": "Bell"}, 20.0 * (1000.0 ** (i / 119.0))) for j in range(10))
                for i in range(120)
            )
            self.assertLessEqual(pre + peak, 0.1, f"Factory preset {name} exceeds 0 dBFS: {pre + peak:.2f}")

        # Verify LSP Limiter bounds enforcement
        lim = eq.make_limiter_preset(attack=10.0, release=50.0, lookahead=2.0)
        self.assertEqual(lim["attack"], 2.0)
        self.assertEqual(lim["release"], 4.0)

    def test_spatial_conf_has_14_convolvers_zero_rear_delay_and_blocksize(self):
        conf_path = os.path.join(PLUGIN_ROOT, "assets", "spatial-7.1.conf")
        with open(conf_path, "r", encoding="utf-8") as f:
            txt = f.read()
        self.assertEqual(txt.count("label = convolver"), 14)
        self.assertNotIn("mixFC_LFE", txt)
        self.assertEqual(txt.count("blocksize = 256"), 14)
        self.assertEqual(txt.count("gain = 1.0"), 14)
        self.assertIn('control = { "Gain 8" = 0.707 }', txt)
        self.assertIn('{ output = "copyLFE:Out"    input="mixL:In 8" }', txt)
        self.assertIn('{ output = "copyLFE:Out"    input="mixR:In 8" }', txt)
        self.assertIn("channelmix.rear-delay = 0.0", txt)
        self.assertIn("channelmix.upmix      = false", txt)

    def test_razer_thx_hrir_channel_order_and_profile_gains(self):
        import struct

        wav_path = os.path.join(PLUGIN_ROOT, "assets", "hrir", "razer_thx.wav")
        with open(wav_path, "rb") as f:
            data = f.read()
        pos, ch, pcm = 12, 0, b""
        while pos + 8 <= len(data):
            cid, csz = struct.unpack_from("<4sI", data, pos)
            pos += 8
            chunk = data[pos : pos + csz]
            pos += csz + (csz & 1)
            if cid == b"fmt ":
                _, ch = struct.unpack_from("<HH", chunk, 0)
            elif cid == b"data":
                pcm = chunk
        self.assertEqual(ch, 14)
        vals = struct.unpack(f"<{len(pcm) // 4}f", pcm)
        cols = [vals[c::ch] for c in range(ch)]
        self.assertEqual(cols[6], cols[13])
        self.assertEqual(cols[0], cols[7])
        pk = lambda c: max(range(len(cols[c])), key=lambda i: abs(cols[c][i]))
        self.assertEqual(pk(0), 0)
        self.assertEqual(pk(6), 0)
        self.assertGreater(pk(3), pk(1))
        self.assertGreater(pk(1), pk(0))
        fc_db = 10.0 * math.log10(sum(v * v for v in cols[6]))
        self.assertGreater(fc_db, -8.0)
        for pid, meta in constants.SPATIAL_PROFILES.items():
            self.assertGreater(meta["gain"], 0.3, pid)
            self.assertLess(meta["gain"], 1.5, pid)


if __name__ == "__main__":
    unittest.main()
