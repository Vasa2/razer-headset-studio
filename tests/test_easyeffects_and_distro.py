"""Tests for EasyEffects headless environment resilience, distro detection, and volume-sync events."""

import os
import sys
import tempfile
import unittest
from unittest import mock

PLUGIN_ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))
sys.path.insert(0, os.path.join(PLUGIN_ROOT, "bin"))

from rhs_ctl import devices, distro, easyeffects, spatial, volume_sync  # noqa: E402


class EasyEffectsAndDistroTests(unittest.TestCase):
    def test_ee_env_injects_systemd_display_or_offscreen_fallback(self):
        with mock.patch.object(easyeffects, "get_systemd_user_environment", return_value={"WAYLAND_DISPLAY": "wayland-1"}):
            env = easyeffects.build_ee_subprocess_env(headless_ok=True, base_env={})
        self.assertEqual(env["WAYLAND_DISPLAY"], "wayland-1")
        self.assertNotIn("QT_QPA_PLATFORM", env)

        with mock.patch.object(easyeffects, "get_systemd_user_environment", return_value={}):
            env_headless = easyeffects.build_ee_subprocess_env(headless_ok=True, base_env={})
        self.assertEqual(env_headless.get("QT_QPA_PLATFORM"), "offscreen")

    def test_distro_detection_and_install_commands(self):
        cases = [
            ('ID=arch\nPRETTY_NAME="Arch Linux"\n', "arch", "pacman"),
            ('ID=ubuntu\nID_LIKE=debian\nPRETTY_NAME="Ubuntu 24.04"\n', "debian", "apt"),
            ('ID=fedora\nPRETTY_NAME="Fedora Linux"\n', "fedora", "dnf"),
            ('ID=nixos\nPRETTY_NAME="NixOS"\n', "nixos", "services.pipewire.enable"),
            ('ID=void\nPRETTY_NAME="Void Linux"\n', "void", "xbps-install"),
        ]
        for osr_text, exp_family, exp_cmd_substr in cases:
            with tempfile.NamedTemporaryFile("w", encoding="utf-8", delete=False) as tf:
                tf.write(osr_text)
                tf_path = tf.name
            try:
                info = distro.detect_distro_info(tf_path)
                self.assertEqual(info["family"], exp_family)
                cmd = distro.build_distro_install_command(info["family"], ["pipewire", "easyeffects"])
                self.assertIn(exp_cmd_substr, cmd)
            finally:
                os.unlink(tf_path)

    def test_volume_sync_subscribe_filter_ignores_source_outputs(self):
        self.assertEqual(volume_sync.should_handle_subscribe_event("Event 'change' on sink #42"), (True, False))
        self.assertEqual(volume_sync.should_handle_subscribe_event("Event 'change' on sink-input #12"), (False, False))
        self.assertEqual(volume_sync.should_handle_subscribe_event("Event 'new' on source #17"), (False, True))
        self.assertEqual(volume_sync.should_handle_subscribe_event("Event 'new' on source-output #9"), (False, False))
        self.assertEqual(volume_sync.should_handle_subscribe_event("Event 'change' on client #3"), (False, False))

    def test_ee_filter_type_mapping_and_ini_upsert(self):
        self.assertEqual(easyeffects._decode_ee_filter_type(-1, 105.0), "Low-shelf")
        self.assertEqual(easyeffects._decode_ee_filter_type(-1, 10000.0), "High-shelf")
        self.assertEqual(easyeffects._decode_ee_filter_type(0, 1000.0), "Off")
        self.assertEqual(easyeffects._decode_ee_filter_type(1, 1000.0), "Bell")

        txt = "[StreamOutputs]\nprocessAllOutputs=false\n"
        updated = easyeffects._upsert_ini_key(txt, "StreamOutputs", "outputDevice", "alsa_output.razer")
        self.assertIn("outputDevice=alsa_output.razer", updated)
        updated2 = easyeffects._upsert_ini_key(updated, "StreamInputs", "inputDevice", "alsa_input.razer")
        self.assertIn("[StreamInputs]\ninputDevice=alsa_input.razer", updated2)

        with tempfile.NamedTemporaryFile("w", encoding="utf-8", delete=False) as tf:
            tf.write(
                "[soe][Equalizer#0]\nnumBands=3\ninputGain=-2.5\n"
                "[soe][Equalizer#0#left]\n"
                "band0Frequency=105\nband0Gain=4.0\nband0Q=0.7\nband0Type=-1\n"
                "band1Frequency=1000\nband1Gain=-1.5\nband1Q=1.4\nband1Type=1\n"
                "band2Frequency=4000\nband2Gain=0\nband2Q=1.4\nband2Type=0\n"
            )
            eq_rc = tf.name
        try:
            with mock.patch.object(easyeffects, "get_ee_env", return_value={"eq_rc": eq_rc}):
                parsed = easyeffects.parse_ee_equalizerrc("soe")
            self.assertEqual(parsed["preamp"], -2.5)
            self.assertEqual([b["type"] for b in parsed["param_bands"]], ["Low-shelf", "Bell"])
        finally:
            os.unlink(eq_rc)

    def test_spatial_profile_rejects_path_traversal(self):
        with self.assertRaises(SystemExit) as ctx:
            spatial.cmd_spatial_profile("../../etc/passwd")
        self.assertEqual(ctx.exception.code, 1)

    def test_sink_matching_is_exact_and_ignores_unrelated_cards(self):
        with mock.patch("subprocess.check_output", return_value="1\talsa_output.pci.stereo_2\tPipeWire\ts16le\tRUNNING\n"):
            self.assertFalse(spatial.is_sink_available("alsa_output.pci.stereo"))
            self.assertTrue(spatial.is_sink_available("alsa_output.pci.stereo_2"))
        with (
            mock.patch.object(devices, "list_pactl_nodes", return_value=[{"name": "alsa_output.hdmi", "desc": "HDMI Audio"}]),
            mock.patch.object(devices, "load_audio_target", return_value={"sink": "auto", "source": "auto"}),
            mock.patch("subprocess.check_output", side_effect=FileNotFoundError),
        ):
            self.assertIsNone(devices.get_blackshark_sink_name())

    def test_easyeffects_running_proc_fallback_without_pgrep(self):
        with (
            mock.patch("shutil.which", return_value=None),
            mock.patch("os.listdir", return_value=["99999"]),
            mock.patch.object(easyeffects, "read_text_safe", return_value="easyeffects\n"),
        ):
            self.assertTrue(easyeffects.is_easyeffects_process_running())

    def test_ee_socket_prefers_xdg_runtime_dir(self):
        with (
            mock.patch.dict(os.environ, {"XDG_RUNTIME_DIR": "/tmp/custom-run"}),
            mock.patch("shutil.which", side_effect=lambda b: "/usr/bin/easyeffects" if b == "easyeffects" else None),
        ):
            backend, _cmd, _cfg, _data, sockets = easyeffects._resolve_ee_backend()
        self.assertEqual(backend, "native")
        self.assertEqual(sockets[0], "/tmp/custom-run/EasyEffectsServer")
        self.assertIn(f"/run/user/{os.getuid()}/EasyEffectsServer", sockets)

    def test_spatial_profile_switch_applies_gain_relinks_and_syncs_volume(self):
        with tempfile.TemporaryDirectory() as tmp:
            hrir_dir = os.path.join(tmp, "hrir")
            os.makedirs(hrir_dir, exist_ok=True)
            wav = os.path.join(hrir_dir, "cmss.wav")
            with open(wav, "wb") as f:
                f.write(b"RIFF")
            sp_conf = os.path.join(tmp, "spatial-7.1.conf")
            with open(sp_conf, "w", encoding="utf-8") as f:
                f.write('{ type = builtin label = convolver name = convFL_L config = { filename = "a.wav" channel = 0 blocksize = 256 gain = 1.0 } }\n')
            with (
                mock.patch.object(spatial, "HRIR_DIR", hrir_dir),
                mock.patch.object(spatial, "ACTIVE_HRIR", os.path.join(hrir_dir, "active.wav")),
                mock.patch.object(spatial, "CONFIG_DIR", tmp),
                mock.patch.object(spatial, "load_spatial_state", return_value={"enabled": True, "profile": "atmos"}),
                mock.patch.object(spatial, "save_spatial_state"),
                mock.patch.object(spatial, "is_spatial_service_running", return_value=True),
                mock.patch.object(spatial, "is_spatial_sink_available", return_value=True),
                mock.patch.object(spatial, "_restart_spatial_service"),
                mock.patch.object(spatial, "ensure_spatial_out_linked_to_easyeffects") as relink,
                mock.patch.object(spatial, "apply_default_sink") as apply_def,
                mock.patch.object(spatial, "get_blackshark_sink_name", return_value="alsa_output.razer"),
                mock.patch.object(spatial, "get_sink_volume_percent", return_value=82),
                mock.patch.object(spatial, "is_sink_muted", return_value=False),
                mock.patch.object(spatial, "set_sink_volume_percent") as set_vol,
                mock.patch.object(spatial, "set_sink_muted") as set_mute,
            ):
                spatial.cmd_spatial_profile("cmss")
            with open(sp_conf, "r", encoding="utf-8") as f:
                self.assertIn("gain = 0.468", f.read())
            relink.assert_called_once()
            apply_def.assert_called_once_with(spatial.SPATIAL_SINK_NAME)
            set_vol.assert_called_once_with(spatial.SPATIAL_SINK_NAME, 82)
            set_mute.assert_called_once_with(spatial.SPATIAL_SINK_NAME, False)

    def test_distro_detection_ostree_alpine_gentoo_opensuse(self):
        cases = [
            ('ID=bazzite\nID_LIKE=fedora\nVARIANT_ID=bazzite\n', "fedora_ostree", "rpm-ostree"),
            ('ID=alpine\nPRETTY_NAME="Alpine Linux"\n', "alpine", "doas apk add"),
            ('ID=gentoo\nPRETTY_NAME="Gentoo Linux"\n', "gentoo", "emerge -av"),
            ('ID=opensuse-tumbleweed\nPRETTY_NAME="openSUSE Tumbleweed"\n', "opensuse", "zypper install"),
        ]
        for osr_text, exp_family, exp_cmd_substr in cases:
            with tempfile.NamedTemporaryFile("w", encoding="utf-8", delete=False) as tf:
                tf.write(osr_text)
                tf_path = tf.name
            try:
                info = distro.detect_distro_info(tf_path)
                self.assertEqual(info["family"], exp_family)
                cmd = distro.build_distro_install_command(info["family"], ["pipewire", "easyeffects"])
                self.assertIn(exp_cmd_substr, cmd)
            finally:
                os.unlink(tf_path)

    def test_match_device_to_target_selects_matching_headset(self):
        candidates = [
            {"id": "bs", "series": "blackshark", "name": "Razer BlackShark V2 HS"},
            {"id": "kr", "series": "kraken", "name": "Razer Kraken Tournament Edition"},
        ]
        sinks = [
            {"name": "alsa_output.usb-Razer_Kraken_TE-00.game", "desc": "Razer Kraken Tournament Edition Game"},
            {"name": "alsa_output.usb-Razer_BlackShark_V2_HS-00.stereo", "desc": "Razer BlackShark V2 HS"},
        ]
        chosen_kr = devices._match_device_to_target(candidates, sinks[0]["name"], sinks)
        chosen_bs = devices._match_device_to_target(candidates, sinks[1]["name"], sinks)
        self.assertEqual(chosen_kr["id"], "kr")
        self.assertEqual(chosen_bs["id"], "bs")
        self.assertIsNone(devices._match_device_to_target(candidates, "auto", sinks))


if __name__ == "__main__":
    unittest.main()
