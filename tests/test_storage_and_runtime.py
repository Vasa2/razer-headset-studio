"""Tests for atomic locked storage, DMS preset sync, mic casing, and runtime bootstrap."""

import json
import os
import sys
import tempfile
import threading
import unittest
from unittest import mock

PLUGIN_ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
sys.path.insert(0, os.path.join(PLUGIN_ROOT, "bin"))

from rhs_ctl import constants, runtime, storage  # noqa: E402


class StorageAndRuntimeTests(unittest.TestCase):
    def test_atomic_and_concurrent_dms_updates_preserve_valid_json(self):
        with tempfile.TemporaryDirectory() as tmp:
            dms_path = os.path.join(tmp, "plugin_settings.json")
            storage.atomic_write_json(
                dms_path,
                {
                    "blacksharkBattery": {
                        "presetConfig": [
                            {"id": "flat", "label": "Flat (0 dB)", "builtin": True, "bands": [0] * 10}
                        ]
                    }
                },
            )
            errors = []

            def worker(idx):
                try:
                    with mock.patch.dict(os.environ, {"RHS_DMS_SETTINGS_FILE": dms_path}):
                        storage.update_dms_preset_list(
                            "presetConfig",
                            [{"name": f"User-{idx}", "bands": [idx % 5] * 10}],
                            constants.is_factory_preset,
                        )
                except Exception as exc:
                    errors.append(exc)

            threads = [threading.Thread(target=worker, args=(i,)) for i in range(12)]
            for t in threads:
                t.start()
            for t in threads:
                t.join()

            self.assertEqual(errors, [])
            with open(dms_path, "r", encoding="utf-8") as f:
                final_data = json.load(f)
            ids = {item["id"] for item in final_data["blacksharkBattery"]["presetConfig"]}
            self.assertIn("flat", ids)
            for i in range(12):
                self.assertIn(f"User-{i}", ids)

    def test_load_mic_settings_preserves_canonical_case(self):
        with tempfile.TemporaryDirectory() as tmp:
            mic_file = os.path.join(tmp, "mic_settings.json")
            storage.atomic_write_json(
                mic_file,
                {
                    "gate_enabled": True,
                    "gate_threshold": 42,
                    "clarity_enabled": True,
                    "norm_enabled": False,
                    "eq_preset": "Вещание (Broadcast / Стрим)",
                },
            )
            with mock.patch.object(storage, "MIC_SETTINGS_FILE", mic_file):
                st = storage.load_mic_settings()
            self.assertEqual(st["eq_preset"], "Вещание (Broadcast / Стрим)")
            self.assertTrue(st["gate_enabled"])
            self.assertEqual(st["gate_threshold"], 42)

            storage.atomic_write_json(mic_file, {"eq_preset": "Custom Stream Warm"})
            with mock.patch.object(storage, "MIC_SETTINGS_FILE", mic_file):
                st2 = storage.load_mic_settings()
            self.assertEqual(st2["eq_preset"], "Custom Stream Warm")

    def test_sound_norm_legacy_percent_conversion(self):
        self.assertEqual(storage.normalize_sound_norm_level(100), 15)
        self.assertEqual(storage.normalize_sound_norm_level(50), 8)
        self.assertEqual(storage.normalize_sound_norm_level(8), 8)
        self.assertEqual(storage.normalize_sound_norm_level(0), 1)

    def test_corrupted_numeric_fields_and_channel_test_wav(self):
        import wave

        with tempfile.TemporaryDirectory() as tmp:
            side_f = os.path.join(tmp, "sidetone.json")
            mic_f = os.path.join(tmp, "mic.json")
            wav_f = os.path.join(tmp, "test71.wav")
            storage.atomic_write_json(side_f, {"enabled": True, "level": "broken"})
            storage.atomic_write_json(mic_f, {"gate_threshold": "bad", "eq_preset": "default"})
            with (
                mock.patch.object(storage, "SIDETONE_FILE", side_f),
                mock.patch.object(storage, "MIC_SETTINGS_FILE", mic_f),
            ):
                self.assertEqual(storage.load_sidetone(), {"enabled": True, "level": 10})
                self.assertEqual(storage.load_mic_settings()["gate_threshold"], 50)
            runtime.generate_default_channel_test_wav(wav_f)
            with wave.open(wav_f, "rb") as wf:
                self.assertEqual(wf.getnchannels(), 8)
                self.assertEqual(wf.getsampwidth(), 2)
                self.assertEqual(wf.getframerate(), 48000)
                self.assertGreater(wf.getnframes(), 100000)

    def test_ensure_runtime_environment_updates_stale_unit_and_spatial_conf(self):
        with tempfile.TemporaryDirectory() as tmp:
            fake_home = os.path.join(tmp, "home")
            fake_cfg = os.path.join(fake_home, ".config", "blackshark")
            fake_hrir = os.path.join(fake_cfg, "hrir")
            fake_assets = os.path.join(tmp, "assets")
            os.makedirs(os.path.join(fake_assets, "hrir"), exist_ok=True)
            with open(os.path.join(fake_assets, "spatial-7.1.conf"), "w", encoding="utf-8") as f:
                f.write("filename = \"@USER_HOME@/.config/blackshark/hrir/active.wav\"\n")
            with open(os.path.join(fake_assets, "hrir", "atmos.wav"), "wb") as f:
                f.write(b"RIFF")
            with open(os.path.join(fake_assets, "hrir", "oal_dflt.wav"), "wb") as f:
                f.write(b"UNUSED")

            systemd_dir = os.path.join(fake_home, ".config", "systemd", "user")
            os.makedirs(systemd_dir, exist_ok=True)
            stale_unit = os.path.join(systemd_dir, "blackshark-volume-sync.service")
            with open(stale_unit, "w", encoding="utf-8") as f:
                f.write("[Service]\nExecStart=/old/stale/path\n")

            ctl_bin = os.path.join(tmp, "bin", "blackshark-ctl")
            os.makedirs(os.path.dirname(ctl_bin), exist_ok=True)
            with open(ctl_bin, "w", encoding="utf-8") as f:
                f.write("#!/bin/sh\n")

            with (
                mock.patch("os.path.expanduser", side_effect=lambda p: p.replace("~", fake_home)),
                mock.patch.object(runtime, "CONFIG_DIR", fake_cfg),
                mock.patch.object(runtime, "HRIR_DIR", fake_hrir),
                mock.patch.object(runtime, "PLUGIN_ASSETS_DIR", fake_assets),
                mock.patch.object(runtime, "CTL_BIN", ctl_bin),
                mock.patch.object(runtime, "has_user_systemd", return_value=False),
            ):
                runtime.ensure_runtime_environment()

            with open(stale_unit, "r", encoding="utf-8") as f:
                unit_txt = f.read()
            self.assertIn("graphical-session.target", unit_txt)
            self.assertIn(ctl_bin, unit_txt)
            with open(os.path.join(fake_cfg, "spatial-7.1.conf"), "r", encoding="utf-8") as cf:
                spatial_cfg_txt = cf.read()
            self.assertEqual(
                spatial_cfg_txt,
                f'filename = "{fake_home}/.config/blackshark/hrir/active.wav"\n',
            )
            self.assertTrue(os.path.islink(os.path.join(fake_home, ".local", "bin", "rhs-ctl")))
            self.assertTrue(os.path.exists(os.path.join(fake_hrir, "atmos.wav")))
            self.assertFalse(os.path.exists(os.path.join(fake_hrir, "oal_dflt.wav")))

    def test_patch_spatial_conf_home_supports_var_home_and_root(self):
        with tempfile.TemporaryDirectory() as tmp:
            conf = os.path.join(tmp, "spatial-7.1.conf")
            with open(conf, "w", encoding="utf-8") as f:
                f.write('filename = "/var/home/alice/.config/blackshark/hrir/active.wav"\n')
            with mock.patch("os.path.expanduser", return_value="/home/bob"):
                runtime.patch_spatial_conf_home(conf)
            with open(conf, "r", encoding="utf-8") as f:
                self.assertEqual(f.read(), 'filename = "/home/bob/.config/blackshark/hrir/active.wav"\n')
            with open(conf, "w", encoding="utf-8") as f:
                f.write('filename = "/root/.config/blackshark/hrir/active.wav"\n')
            with mock.patch("os.path.expanduser", return_value="/var/home/charlie"):
                runtime.patch_spatial_conf_home(conf)
            with open(conf, "r", encoding="utf-8") as f:
                self.assertEqual(f.read(), 'filename = "/var/home/charlie/.config/blackshark/hrir/active.wav"\n')


if __name__ == "__main__":
    unittest.main()
