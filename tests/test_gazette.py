"""Offline checks for the Studio adapter and the imported Gazette history."""
import hashlib
import json
from pathlib import Path
import sys
import unittest

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "tools"))
import sync_gazette as gazette


def candidate(data):
    body = data + b"\n-- Addon Gazette API v1.\nreturn 'stock adapter'\n"
    return gazette.MARKER + hashlib.sha256(body).hexdigest().encode() + b"\n" + body


class GazetteTests(unittest.TestCase):
    def setUp(self):
        self.studio = gazette.PROVIDER.read_bytes()
        self.before, self.data = self.studio.split(gazette.START)
        self.data, self.after = self.data.split(gazette.END)

    def test_replace_only_generated_region(self):
        self.assertEqual(gazette.compose(self.studio, candidate(self.data)), self.studio)
        newer = self.data + b"-- new notes\n"
        self.assertEqual(
            gazette.compose(self.studio, candidate(newer)),
            self.before + gazette.START + newer + gazette.END + self.after,
        )

    def test_reject_damaged_output_and_unknown_formats(self):
        valid = candidate(self.data)
        for malformed in (valid + b"edited", self.studio, candidate(b"local releases = {}")):
            with self.assertRaises(ValueError):
                gazette.compose(self.studio, malformed)
        for damaged in (self.before, self.studio + gazette.END, gazette.END + gazette.START):
            with self.assertRaises(ValueError):
                gazette.compose(damaged, valid)

    def test_bilingual_ledger_preserves_published_notes(self):
        state = json.loads(gazette.STATE.read_bytes())
        self.assertEqual(state["strategy"], "sequence")
        self.assertEqual(state["fallback"], "enUS")
        entries = state["entries"]
        # These four records were imported from the published v1.0.1 provider.
        imported = json.dumps(entries[:4], ensure_ascii=False, sort_keys=True, indent=2).encode()
        self.assertEqual(hashlib.sha256(imported).hexdigest(),
                         "184c4a6f001293a811b814c4e14e88bb7b9e206917f1e6201297a351ab771257")
        for expected_id, entry in enumerate(entries, start=1):
            self.assertEqual(entry["id"], expected_id)
            self.assertEqual(set(entry["notes"]), {"enUS", "deDE"})
        self.assertIn("## Version: " + entries[-1]["version"], gazette.TOC.read_text().splitlines())
