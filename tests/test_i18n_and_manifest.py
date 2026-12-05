"""Tests for plugin manifest, i18n parity across all 12 languages, and documentation consistency."""

import glob
import json
import os
import re
import unittest

PLUGIN_ROOT = os.path.dirname(os.path.dirname(os.path.realpath(__file__)))


class ManifestAndI18nTests(unittest.TestCase):
    def test_plugin_json_metadata(self):
        with open(os.path.join(PLUGIN_ROOT, "plugin.json"), "r", encoding="utf-8") as f:
            meta = json.load(f)
        self.assertEqual(meta["id"], "blacksharkBattery")
        self.assertEqual(meta["name"], "RHS")
        self.assertEqual(meta["requires_dms"], ">=2.0.0")
        self.assertTrue(os.path.exists(os.path.join(PLUGIN_ROOT, meta["component"])))
        self.assertTrue(os.path.exists(os.path.join(PLUGIN_ROOT, meta["settings"])))
        self.assertTrue(os.path.exists(os.path.join(PLUGIN_ROOT, "assets", "screenshot.png")))

    def test_locales_and_qml_parity(self):
        with open(os.path.join(PLUGIN_ROOT, "locales.json"), "r", encoding="utf-8") as f:
            loc = json.load(f)
        with open(os.path.join(PLUGIN_ROOT, "LocaleHelper.qml"), "r", encoding="utf-8") as f:
            lh_txt = f.read()

        expected_langs = {"en", "uk", "de", "zh_CN", "es", "pt_BR", "pl", "fr", "ja", "ko", "tr"}
        self.assertEqual(set(loc.keys()), expected_langs)

        en_keys = set(loc["en"].keys())
        placeholder_re = re.compile(r"\{[a-zA-Z0-9_]+\}")

        for lang, entries in loc.items():
            self.assertEqual(set(entries.keys()), en_keys, f"Key mismatch in {lang}")
            for k, val in entries.items():
                self.assertIsInstance(val, str)
                self.assertTrue(val.strip(), f"Empty translation in {lang} for {k!r}")
                self.assertEqual(
                    set(placeholder_re.findall(k)),
                    set(placeholder_re.findall(val)),
                    f"Placeholder mismatch in {lang} for {k!r}",
                )

        start = lh_txt.index("readonly property var _enDict: ({")
        end = lh_txt.index("property var _locales: ({})")
        block = lh_txt[start:end]
        en_dict_keys = {
            m.group(1).replace('\\"', '"').replace("\\\\", "\\")
            for m in re.finditer(r'^\s*"((?:[^"\\]|\\.)+)"\s*:', block, re.M)
        }
        self.assertEqual(en_dict_keys, en_keys)

        tr_re = re.compile(r'root\.tr\(\s*"((?:[^"\\]|\\.)*)"')
        used_keys = set()
        for qml_path in sorted(glob.glob(os.path.join(PLUGIN_ROOT, "*.qml"))):
            with open(qml_path, "r", encoding="utf-8") as f:
                for m in tr_re.finditer(f.read()):
                    used_keys.add(m.group(1).replace('\\"', '"').replace("\\\\", "\\"))

        missing = used_keys - en_keys
        self.assertEqual(missing, set(), f"Missing QML translation keys: {missing}")

    def test_readmes_aligned_and_free_of_chroma(self):
        readme_files = [os.path.join(PLUGIN_ROOT, "README.md")] + sorted(
            glob.glob(os.path.join(PLUGIN_ROOT, "docs", "readme", "README.*.md"))
        )
        self.assertEqual(len(readme_files), 12)
        for path in readme_files:
            with open(path, "r", encoding="utf-8") as f:
                txt = f.read()
            self.assertIn("DMS-%3E%3D2.0.0", txt, f"Stale DMS badge in {path}")
            self.assertNotIn("DMS-%3E%3D1.6.1", txt, f"Old 1.6.1 badge in {path}")
            self.assertNotIn("Chroma RGB", txt, f"Unexpected Chroma RGB mention in {path}")


if __name__ == "__main__":
    unittest.main()
