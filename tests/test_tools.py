"""Offline unit tests for extract_savedvariables.py and alpha_contour.py."""
import hashlib
import json
from pathlib import Path
import struct
import sys
import tempfile
import unittest
import zlib

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / 'tools'))
import alpha_contour as ac
import compare_reference as cr
import extract_savedvariables as sv


def write_png(path, width, height, rgb_rows, filter_type=0):
    def chunk(ctype, data):
        crc = zlib.crc32(ctype + data) & 0xFFFFFFFF
        return struct.pack('>I4s', len(data), ctype) + data + struct.pack('>I', crc)

    raw = bytearray()
    prev = bytearray(width * 3)
    for row_pixels in rgb_rows:
        row = bytearray()
        for r, g, b in row_pixels:
            row.extend((r, g, b))
        raw.append(filter_type)
        if filter_type == 0:
            raw.extend(row)
        elif filter_type == 1:
            for i, val in enumerate(row):
                left = row[i - 3] if i >= 3 else 0
                raw.append((val - left) & 0xFF)
        elif filter_type == 4:
            for i, val in enumerate(row):
                left = row[i - 3] if i >= 3 else 0
                up = prev[i]
                up_left = prev[i - 3] if i >= 3 else 0
                raw.append((val - ac._paeth(left, up, up_left)) & 0xFF)
        prev = row

    ihdr = struct.pack('>IIBBBBB', width, height, 8, 2, 0, 0, 0)
    data = b'\x89PNG\r\n\x1a\n' + chunk(b'IHDR', ihdr) + chunk(b'IDAT', zlib.compress(bytes(raw))) + chunk(b'IEND', b'')
    Path(path).write_bytes(data)


def add_test_metadata(path):
    data = b'tEXtAuthor\x00CANARY_ONLY_243'
    chunk = struct.pack('>I', len(data)-4) + data + struct.pack('>I', zlib.crc32(data))
    src = path.read_bytes()
    path.write_bytes(src[:33] + chunk + src[33:] + b'PRIVATE_TRAILER')


def write_tga(path, width, height, rgb_rows, top_origin=False):
    descriptor = 0x20 if top_origin else 0x00
    header = struct.pack('<BBBHHBHHHHBB', 0, 0, 2, 0, 0, 0, 0, 0, width, height, 24, descriptor)
    body = bytearray()
    rows = rgb_rows if top_origin else list(reversed(rgb_rows))
    for row in rows:
        for r, g, b in row:
            body.extend((b, g, r))
    Path(path).write_bytes(header + bytes(body))


def composite_pair(width, height, box, fg_rgba_fn):
    black_rows, white_rows = [], []
    bx0, by0, bx1, by1 = box
    for y in range(height):
        br, wr = [], []
        for x in range(width):
            if bx0 <= x < bx1 and by0 <= y < by1:
                fr, fg, fb, alpha = fg_rgba_fn(x - bx0, y - by0)
            else:
                fr, fg, fb, alpha = 0, 0, 0, 0.0
            br.append((round(fr * alpha), round(fg * alpha), round(fb * alpha)))
            wr.append((
                round(fr * alpha + 255 * (1.0 - alpha)),
                round(fg * alpha + 255 * (1.0 - alpha)),
                round(fb * alpha + 255 * (1.0 - alpha)),
            ))
        black_rows.append(br)
        white_rows.append(wr)
    return black_rows, white_rows


class ToolsTests(unittest.TestCase):
    def test_skycode_bundle(self):
        import skycode_bundle as sc
        series = 'skycode-20261215-9'
        roles = ('clean', 'measurement', 'black', 'white')
        profile = {
            'profileId': 'actions.modular', 'previewScale': 1,
            'skycode': {'id': series, 'images': [{'id': f'{series}-{r}', 'role': r} for r in roles]},
            'screenResolution': {'width': 12, 'height': 8},
            'previewOriginPx': {'x': 0, 'y': 0},
            'reference': {'pixelRange': dict(left=1, right=11, top=1, bottom=7, width=10, height=6)},
            'regions': [
                {'id': 'leftGryphon', 'module': 'left', 'pixelRange': dict(left=1, top=1, right=5, bottom=7)},
                {'id': 'main1', 'module': 'main', 'pixelRange': dict(left=5, top=1, right=11, bottom=7)},
            ]
        }
        def shape(x, y):
            return (100, 50, 20, float(y < (4 if x < 4 else 5)))
        black, white = composite_pair(12, 8, (1, 1, 11, 7), shape)
        paths = {r: self.dir / (r + '.png') for r in roles}
        for r in roles:
            write_png(paths[r], 12, 8, white if r in ('white', 'measurement') else black)
        path = sc.bundle(profile, paths, self.dir)
        report = json.loads((path / 'report.json').read_text(encoding='utf-8'))
        self.assertEqual(report['gryphonBottomDeltaPx']['left'], -1)
        self.assertEqual(len(report['images']), 4)
        with self.assertRaises(FileExistsError):
            sc.bundle(profile, paths, self.dir)
        with self.assertRaises(ValueError):
            sc.bundle(dict(profile, stale=True), paths, self.dir)
        with self.assertRaises(ValueError):
            sc.bundle(dict(profile, skycode={'id': '../bad'}), paths, self.dir)

        # A local bundle retains full measurements, but never copies input metadata.
        profile.update(client={'build': '71346', 'interface': 16001}, globalUIScale=1)
        profile['sample'] = {'hotkeys': {'mainSlot1': 'TESTKEY_267'}}
        native = self.dir / 'private-original.png'
        write_png(native, 12, 8, white)
        for src in [*paths.values(), native]:
            add_test_metadata(src)
        originals = {p: p.read_bytes() for p in [*paths.values(), native]}
        result = sc.bundle(profile, paths, self.dir / 'converted', native=native, origin=(1, 1))
        report = json.loads((result / 'report.json').read_text(encoding='utf-8'))
        for key, src in {**paths, 'native': native}.items():
            dest = result / ('native.png' if key == 'native' else f'{series}-{key}.png')
            self.assertEqual(ac.load_rgb(src), ac.load_rgb(dest))
            self.assertEqual(src.read_bytes(), originals[src])
            self.assertNotIn(b'CANARY_ONLY_243', dest.read_bytes())
            self.assertNotIn(b'PRIVATE_TRAILER', dest.read_bytes())
            digest = hashlib.sha256(dest.read_bytes()).hexdigest()
            if key == 'native':
                self.assertEqual(report['nativeComparison']['sha256']['native'], digest)
            else:
                self.assertEqual(report['images'][key]['sha256'], digest)
        for path in result.glob('*.json'):
            data = path.read_text(encoding='utf-8')
            self.assertNotIn('private-original', data)
            self.assertNotIn(str(self.dir), data)
            self.assertEqual('TESTKEY_267' in data, path.stem != 'report')

    def test_skycode_tga_bmp_and_transparency(self):
        import skycode_bundle as sc
        screen = {'width': 2, 'height': 1}
        tga, bmp = self.dir/'src.tga', self.dir/'src.bmp'
        write_tga(tga, 2, 1, [[(7, 8, 9), (1, 2, 3)]])
        header = struct.pack('<2sIHHI', b'BM', 62, 0, 0, 54)
        dib = struct.pack('<IiiHHIIiiII', 40, 2, 1, 1, 24, 0, 8, 0, 0, 0, 0)
        bmp.write_bytes(header + dib + bytes([9, 8, 7, 3, 2, 1, 0, 0]))
        for src in (tga, bmp):
            src.write_bytes(src.read_bytes()+b'PRIVATE_TRAILER')
            dest = src.with_suffix(src.suffix+'.png')
            sc.write_capture(src, dest, screen)
            self.assertEqual(ac.load_rgb(src), ac.load_rgb(dest))
            self.assertNotIn(b'PRIVATE_TRAILER', dest.read_bytes())
        tga.write_bytes(tga.read_bytes()[:16] + bytes([32, 8, 9, 8, 7, 0, 3, 2, 1, 255]))
        with self.assertRaisesRegex(ValueError, 'Transparent'):
            sc.write_capture(tga, self.dir/'unsafe.png', screen)
        self.assertFalse((self.dir/'unsafe.png').exists())

    def setUp(self):
        temp = tempfile.TemporaryDirectory()
        self.addCleanup(temp.cleanup)
        self.dir = Path(temp.name)

    def test_extract_savedvariables_parses_and_writes_bundle_and_split(self):
        p1 = json.dumps({'schemaVersion': 1, 'profileId': 'player.full', 'widthUI': 202}, separators=(',', ':'))
        p2 = json.dumps({'schemaVersion': 1, 'profileId': 'xp.gamepad', 'widthUI': 596}, separators=(',', ':'))
        lua_escape = lambda s: s.replace('\\', '\\\\').replace('"', '\\"')
        d1 = json.dumps({
            'schemaVersion': 1,
            'type': 'ForeverUIStudioDesign',
            'designName': 'Raid HUD',
            'nodes': [{'id': 'player_1'}],
            'connections': [],
        }, separators=(',', ':'))
        lua_text = f'''
-- SavedVariables generated by WoW
ForeverUIStudioDB = {{
    ["schemaVersion"] = 1,
    ["settings"] = {{
        ["hex"] = "30343A",
        ["scale"] = 1.25,
        ["measure"] = true,
    }},
    ["profiles"] = {{
        ["xp.gamepad"] = {{
            ["profileId"] = "xp.gamepad",
            ["json"] = "{lua_escape(p2)}",
        }},
        ["player.full"] = {{
            ["profileId"] = "player.full",
            ["json"] = "{lua_escape(p1)}",
        }},
    }},
    ["designs"] = {{
        ["Raid HUD"] = {{
            ["designName"] = "Raid HUD",
            ["json"] = "{lua_escape(d1)}",
            ["lua"] = "-- Raid HUD\\nlocal x = 1",
        }},
    }},
}}
'''
        sv_path = self.dir / 'ForeverUIStudio.lua'
        sv_path.write_text(lua_text, encoding='utf-8')
        out_file = self.dir / 'profiles.json'
        split_dir = self.dir / 'split'
        designs_dir = self.dir / 'designs'
        sv.main([str(sv_path), '--out', str(out_file), '--split-dir', str(split_dir), '--designs-dir', str(designs_dir), '--pretty'])
        loaded = json.loads(out_file.read_text(encoding='utf-8'))
        self.assertEqual([p['profileId'] for p in loaded], ['player.full', 'xp.gamepad'])
        self.assertEqual(json.loads((split_dir / 'player.full.json').read_text(encoding='utf-8'))['widthUI'], 202)
        self.assertEqual(json.loads((split_dir / 'xp.gamepad.json').read_text(encoding='utf-8'))['widthUI'], 596)
        self.assertEqual(json.loads((designs_dir / 'Raid_HUD.json').read_text(encoding='utf-8'))['designName'], 'Raid HUD')
        self.assertIn('local x = 1', (designs_dir / 'Raid_HUD.lua').read_text(encoding='utf-8'))

    def test_export_collisions_keep_each_layout_and_existing_files(self):
        names = ['Raid HUD', 'Raid_HUD', 'Raid-HUD', 'raid_hud', 'Raid/HUD']
        layouts = []
        for name in names:
            data = json.dumps({'type': 'ForeverUIStudioDesign', 'designName': name})
            layouts.append(f'["{name}"]={{ json={json.dumps(data)}, lua="-- {name}" }}')
        source = self.dir / 'saved.lua'
        source.write_text('ForeverUIStudioDB={designs={' + ','.join(layouts) + '}}')
        target = self.dir / 'exports'
        target.mkdir()
        existing = target / 'RAID_hud.lua'
        existing.write_text('keep me')
        sv.main([str(source), '--designs-dir', str(target)])
        self.assertEqual(existing.read_text(), 'keep me')
        self.assertEqual(len({f.name.casefold() for f in target.iterdir()}), 2 * len(names) + 1)
        exported = set()
        for file in target.glob('*.json'):
            name = json.loads(file.read_text())['designName']
            self.assertEqual(file.with_suffix('.lua').read_text().strip(), '-- ' + name)
            exported.add(name)
        self.assertEqual(exported, set(names))
        with self.assertRaises((OSError, sv.LuaParseError)):
            sv.main([str(source), '--out', str(source)])
        self.assertTrue(source.read_text().startswith('ForeverUIStudioDB='))

    def test_export_alpha_pairs_uses_captured_snapshot_and_separate_filenames(self):
        source = self.dir / 'saved.lua'
        source.write_text('''ForeverUIStudioDB={
            profiles={["player.full"]={json='{"profileId":"player.full","previewScale":0.5}'}},
            alphaPairs={["player.full"]={json='{"profileId":"player.full","previewScale":1}'}}
        }''')
        pairs = self.dir / 'pairs'
        sv.main([str(source), '--alpha-pairs-dir', str(pairs)])
        snapshot = pairs / 'player.full.json'
        self.assertEqual(json.loads(snapshot.read_text())['previewScale'], 1)
        sv.main([str(source), '--split-dir', str(pairs)])
        self.assertEqual(json.loads(snapshot.read_text())['previewScale'], 1)
        self.assertEqual(sorted(json.loads(f.read_text())['previewScale'] for f in pairs.iterdir()), [0.5, 1])

    def test_alpha_contour_png_and_fullscreen_auto_offset(self):
        # Fullscreen 40x30 screenshot, canvas starts at offset (10, 4).
        # Reference box in canvas coords: [2, 22) x [2, 18) -> 20x16 px.
        # Visible content has a 2px transparent inset on left, 3px top, 4px right, 1px bottom:
        # visible local coords inside box: x in [2, 16), y in [3, 15).
        def shape(x, y):
            if 2 <= x < 16 and 3 <= y < 15:
                if x == 2:
                    return (200, 120, 40, 0.5)  # semi-transparent anti-aliased edge
                return (200, 120, 40, 1.0)
            return (0, 0, 0, 0.0)

        black_rows, white_rows = composite_pair(40, 30, (12, 6, 32, 22), shape)
        black_png = self.dir / 'black.png'
        white_png = self.dir / 'white.png'
        write_png(black_png, 40, 30, black_rows, filter_type=4)
        write_png(white_png, 40, 30, white_rows, filter_type=1)

        profile = {
            'profileId': 'player.full',
            'screenResolution': {'width': 40, 'height': 30},
            'previewOriginPx': {'x': 10.0, 'y': 4.0},
            'reference': {'pixelRange': {'left': 2, 'top': 2, 'right': 22, 'bottom': 18, 'width': 20, 'height': 16}},
            'regions': [
                {'id': 'border', 'role': 'texture', 'pixelRange': {'left': 2, 'top': 2, 'right': 22, 'bottom': 18, 'width': 20, 'height': 16}},
            ],
        }
        prof_path = self.dir / 'profile.json'
        out_path = self.dir / 'enriched.json'
        prof_path.write_text(json.dumps(profile), encoding='utf-8')
        ac.main(['--black', str(black_png), '--white', str(white_png), '--profile', str(prof_path), '--out', str(out_path)])

        result = json.loads(out_path.read_text(encoding='utf-8'))
        contour = result['alphaContour']
        self.assertEqual(contour['status'], 'Verifiziert (Alpha-Paar)')
        self.assertEqual(contour['insetPx'], {'left': 2, 'top': 3, 'right': 4, 'bottom': 1})
        self.assertEqual(contour['visiblePixelRange'], {'left': 4, 'top': 5, 'right': 18, 'bottom': 17, 'width': 14, 'height': 12})
        self.assertEqual(contour['semiTransparentPixels'], 12)
        self.assertEqual(contour['opaquePixels'], 13 * 12)
        self.assertEqual(result['regions'][0]['alphaContour']['insetPx'], {'left': 2, 'top': 3, 'right': 4, 'bottom': 1})

    def test_alpha_control_and_physical_bounds(self):
        black, white = composite_pair(20, 12, (6, 4, 10, 7), lambda x, y: (32, 90, 77, 1))
        a, b = self.dir / "a.png", self.dir / "b.png"
        write_png(a, 20, 12, black)
        write_png(b, 20, 12, white)
        box = {"left": 5, "top": 3, "right": 11, "bottom": 8}
        p = {"simulation": {"mode": "4K"}, "screenResolution": {"width": 20, "height": 12},
             "reference": {"pixelRange": dict(box, left=500), "captureRange": box}}
        result = ac.enrich_profile(p, a, b)
        self.assertEqual(result["alphaContour"]["opaquePixels"], 12)
        self.assertEqual(result["alphaContour"]["coordinates"], "screenPx")
        camera = ac.enrich_profile(dict(p, camera={"zoom": 1.25}), a, b)
        self.assertEqual(camera["verification"], "Nicht verifiziert")
        for paths in ((a, a), (b, a), (b, b)):
            self.assertEqual(ac.enrich_profile(p, *paths)["verification"], "Nicht verifiziert")
        for area in (dict(box, left=-1), dict(box, left=0, right=2), None):
            p["reference"]["captureRange"] = area
            self.assertEqual(ac.enrich_profile(p, a, b)["verification"], "Nicht verifiziert")

    def test_native_reference_diff(self):
        p = {"profileId": "player.full", "client": {"build": "71346", "interface": 16001},
             "globalUIScale": .8, "previewScale": 1, "previewOriginPx": {"x": 1, "y": 2},
             "screenResolution": {"width": 20, "height": 12},
             "reference": {"pixelRange": {"left": 5, "top": 2, "width": 4, "height": 3}}}
        a, b = self.dir / "native.png", self.dir / "studio.png"
        def shape(x, y):
            return 60, 110, 150, 1
        native, _ = composite_pair(20, 12, (2, 1, 6, 4), shape)
        rendered, _ = composite_pair(20, 12, (6, 4, 10, 7), shape)
        write_png(a, 20, 12, native)
        write_png(b, 20, 12, rendered)
        result = cr.compare(p, a, b, "71346", (2, 1))
        self.assertEqual(result["differentPixels"], 0)
        self.assertEqual(result["verification"], "Manuelle Abnahme offen")
        rendered[5][7] = (61, 110, 150)
        write_png(b, 20, 12, rendered)
        result = cr.compare(p, a, b, "71346", (2, 1))
        self.assertEqual(result["differenceBoundsInCrop"], [1, 1, 2, 2])
        with self.assertRaises(ValueError):
            cr.compare(p, a, b, "71139", (2, 1))
        with self.assertRaises(ValueError):
            cr.compare(dict(p, camera={"zoom": 1.25}), a, b, "71346", (2, 1))

    def test_alpha_contour_tga_bottom_origin(self):
        def shape(x, y):
            if 1 <= x < 9 and 2 <= y < 8:
                return (50, 220, 90, 1.0)
            return (0, 0, 0, 0.0)

        black_rows, white_rows = composite_pair(12, 10, (0, 0, 12, 10), shape)
        black_tga = self.dir / 'black.tga'
        white_tga = self.dir / 'white.tga'
        write_tga(black_tga, 12, 10, black_rows, top_origin=False)
        write_tga(white_tga, 12, 10, white_rows, top_origin=False)
        profile = {'profileId': 'test.tga', 'reference': {'pixelRange': {'left': 0, 'top': 0, 'right': 12, 'bottom': 10, 'width': 12, 'height': 10}}, 'regions': []}
        enriched = ac.enrich_profile(profile, black_tga, white_tga)
        self.assertEqual(enriched['alphaContour']['insetPx'], {'left': 1, 'top': 2, 'right': 3, 'bottom': 2})
        self.assertEqual(enriched['alphaContour']['visiblePixelRange'], {'left': 1, 'top': 2, 'right': 9, 'bottom': 8, 'width': 8, 'height': 6})


if __name__ == '__main__':
    unittest.main()
