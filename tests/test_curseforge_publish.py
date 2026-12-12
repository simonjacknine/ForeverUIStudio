"""Offline regression tests for Forever UI Studio's release publisher."""
import hashlib
import json
import os
from pathlib import Path
import shutil
import sys
import tempfile
from types import SimpleNamespace
import unittest
import zipfile
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import package_release as pack
import publish_curseforge as pub


class PublisherTests(unittest.TestCase):
    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.folder = Path(temp.name)
        self.version = next(line.split(':', 1)[1].strip() for line in
                            (pub.ROOT / 'ForeverUIStudio/ForeverUIStudio.toc').read_text().splitlines()
                            if line.startswith('## Version:'))
        self.tag = 'v' + self.version
        pack.build(pub.ROOT, self.tag, self.folder)
        self.filename = pub.archive_name(self.version)
        self.release = {'tagName': self.tag, 'isDraft': False, 'isPrerelease': False,
                        'body': '- Player notes', 'assets': [
                            {'name': self.filename}, {'name': 'SHA256SUMS.txt'}]}
        flavors = json.loads((pub.ROOT / 'tools/client-versions.json').read_text())['flavors']
        self.rows = [{'name': flavors[f]['version'], 'id': n} for n, f in enumerate(pub.FLAVORS, 1)]
        self.interfaces = [flavors[f]['interface'] for f in pub.FLAVORS]

    def fake_gh(self, *args):
        if args[1] == 'view':
            return SimpleNamespace(stdout=json.dumps(self.release))
        if args[1] == 'download':
            target = Path(args[args.index('--dir') + 1])
            for name in (self.filename, 'SHA256SUMS.txt'):
                shutil.copyfile(self.folder / name, target / name)
            return SimpleNamespace(stdout='')
        if args[0] == 'api' and '/commits/' in args[1]:
            return SimpleNamespace(stdout=json.dumps({'sha': '0' * 40}))
        self.fail(f'Unexpected gh call: {args}')

    def run_publisher(self, mode, enabled='true', reserved=True, project_id='123456'):
        calls = []
        def fake_cf(endpoint, token, *payload):
            calls.append((endpoint, payload))
            return self.rows if endpoint == '/game/versions' else {'id': 42}
        with patch.dict(os.environ, {'CURSEFORGE_ENABLED': enabled, 'CF_API_TOKEN': 'fake', 'CURSEFORGE_PROJECT_ID': project_id}, clear=True), \
             patch.object(sys, 'argv', ['publisher', '--tag', self.tag, mode]), \
             patch.object(pub, 'gh', side_effect=self.fake_gh), \
             patch.object(pub, 'cf_json', side_effect=fake_cf), \
             patch.object(pub, 'reserve_upload', return_value=reserved) as reserve:
            pub.main()
            return calls, reserve.call_count

    def test_published_release_uploads_one_zip_for_forever_only(self):
        calls, count = self.run_publisher('--publish')
        self.assertEqual(count, 1)
        self.assertEqual([x[0] for x in calls], ['/game/versions', '/projects/123456/upload-file'])
        self.assertIn(b'"gameVersions": [1]', calls[1][1][0])
        self.assertIn(b'- Player notes', calls[1][1][0])

    def test_live_upload_requires_numeric_project_id(self):
        for value in ('', '0', 'some/project'):
            with self.assertRaisesRegex(pub.PublishError, 'CURSEFORGE_PROJECT_ID'):
                self.run_publisher('--publish', project_id=value)

    def test_manual_dry_run_never_reserves_or_uploads(self):
        calls, count = self.run_publisher('--dry-run')
        self.assertEqual(count, 0)
        self.assertEqual([x[0] for x in calls], ['/game/versions'])

    def test_rejects_disabled_uploads_and_duplicate_reservations(self):
        with self.assertRaisesRegex(pub.PublishError, 'CURSEFORGE_ENABLED'):
            self.run_publisher('--publish', enabled='false')
        with self.assertRaisesRegex(pub.PublishError, 'already reserved'):
            self.run_publisher('--publish', reserved=False)

    def test_rejects_draft_prerelease_wrong_tag_and_empty_notes(self):
        for delta in ({'isDraft': True}, {'isPrerelease': True}, {'tagName': 'v0.0.0'}):
            with self.assertRaises(pub.PublishError):
                pub.release_version(self.tag, dict(self.release, **delta))
        with self.assertRaises(pub.PublishError):
            pub.read_changelog({'body': ' '})
        with self.assertRaises(pub.PublishError):
            pub.release_tag_parts(self.tag + '-rc1')

    def test_stable_and_hotfix_assets_require_checksum_and_every_interface(self):
        path = self.folder / self.filename
        checksums = pub.read_checksums(self.folder / 'SHA256SUMS.txt')
        pub.verify_asset(path, self.version, checksums, self.interfaces)
        with self.assertRaisesRegex(pub.PublishError, 'checksum'):
            pub.verify_asset(path, self.version, {}, self.interfaces)
        with self.assertRaisesRegex(pub.PublishError, 'interface'):
            pub.verify_asset(path, self.version, checksums, self.interfaces + [99999])
        hotfix = self.folder / 'hotfix'
        pack.build(pub.ROOT, self.tag + '-hotfix', hotfix)
        path = hotfix / pub.archive_name(self.version + '-hotfix')
        pub.verify_asset(path, self.version + '-hotfix', pub.read_checksums(hotfix / 'SHA256SUMS.txt'), self.interfaces)

    def test_version_resolution_fails_closed(self):
        pins = json.loads((pub.ROOT / 'tools/client-versions.json').read_text())['flavors']
        for rows in (self.rows[:-1], self.rows + [self.rows[0]]):
            with self.assertRaises(pub.PublishError):
                pub.resolve_versions(rows, pins, pub.FLAVORS)

    def test_build_rejects_wrong_version_and_unknown_suffix(self):
        for tag in ('v99.99.99', self.tag + '-beta1'):
            with self.assertRaises(ValueError):
                pack.build(pub.ROOT, tag, self.folder / 'unexpected')

    def test_extra_file_rejected_even_with_matching_checksum(self):
        path = self.folder / self.filename
        with zipfile.ZipFile(path, 'a') as archive:
            archive.writestr('ForeverUIStudio/extra.lua', '')
        checksums = {path.name: hashlib.sha256(path.read_bytes()).hexdigest()}
        with self.assertRaisesRegex(pub.PublishError, 'TOC manifest'):
            pub.verify_asset(path, self.version, checksums, self.interfaces)

    def test_release_zip_sets_posix_file_permissions(self):
        path = self.folder / self.filename
        with zipfile.ZipFile(path) as archive:
            for info in archive.infolist():
                self.assertEqual(info.external_attr >> 16, 0o644)

    def test_version_resolution_filters_by_type_id_and_disambiguates_duplicates(self):
        duplicate_rows = [
            {'name': '1.60.1', 'id': 10, 'gameVersionTypeID': 999},
            {'name': '1.60.1', 'id': 20, 'gameVersionTypeID': 777},
        ]
        pins_with_id = {'Forever': {'version': '1.60.1', 'interface': 16001, 'gameVersionTypeID': 777}}
        self.assertEqual(pub.resolve_versions(duplicate_rows, pins_with_id, ('Forever',)), {'Forever': 20})

        pins_plain = {'Forever': {'version': '1.60.1', 'interface': 16001}}
        version_types = [
            {'id': 999, 'name': 'WoW PTR', 'slug': 'wow-ptr'},
            {'id': 777, 'name': 'WoW Forever', 'slug': 'wow-forever'},
        ]
        self.assertEqual(
            pub.resolve_versions(duplicate_rows, pins_plain, ('Forever',), version_types),
            {'Forever': 20},
        )
        # Ambiguous even with version types still fails closed.
        ambiguous_types = [
            {'id': 999, 'name': 'WoW Forever PTR', 'slug': 'wow-forever-ptr'},
            {'id': 777, 'name': 'WoW Forever', 'slug': 'wow-forever'},
        ]
        with self.assertRaises(pub.PublishError):
            pub.resolve_versions(duplicate_rows, pins_plain, ('Forever',), ambiguous_types)

