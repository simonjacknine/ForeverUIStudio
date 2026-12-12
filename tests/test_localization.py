"""Check the English source strings and German format arguments without loading WoW."""
from pathlib import Path
import re
import unittest

ADDON = Path(__file__).resolve().parents[1] / "ForeverUIStudio"


class LocalizationTests(unittest.TestCase):
    def test_dictionary(self):
        locale = (ADDON / "Locale.lua").read_text(encoding="utf-8")
        pairs = re.findall(r'^\s*\["(.*?)"\] = "(.*?)",$', locale, re.M)
        self.assertTrue(pairs)
        keys = dict(pairs)
        self.assertEqual(len(keys), len(pairs), "Duplicate English key")
        for english, german in pairs:
            self.assertTrue(german.strip(), english)
            placeholders = r"%[-+0-9.]*[a-zA-Z%]"
            self.assertEqual(re.findall(placeholders, english), re.findall(placeholders, german), english)
        for path in ADDON.glob("*.lua"):
            source = path.read_text(encoding="utf-8")
            for key in re.findall(r'\bL\("([^"]+)"\)', source):
                self.assertIn(key, keys, f"Missing translation in {path.name} for {key}")

    def test_manifest(self):
        toc = (ADDON / "ForeverUIStudio.toc").read_text(encoding="utf-8")
        self.assertIn("## Notes: Inspect", toc)
        self.assertIn("## Notes-deDE: UI-Elemente", toc)
        self.assertEqual(next(line for line in toc.splitlines() if line.endswith(".lua")), "Locale.lua")
