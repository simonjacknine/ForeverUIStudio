"""Check a local Forever FrameXML checkout and Ketho resource dump against the shipped references."""
import argparse
import contextlib
import io
import json
from pathlib import Path
import re
import tempfile

if __package__:
    from . import build_frame_catalog
else:
    import build_frame_catalog


ROOT = Path(__file__).resolve().parents[1]
GROUP = re.compile(r'\{"([^"]+)","([^"]+)","([^"]+)"\}')
ATLAS = re.compile(r'\["([^"]+)"\]\s*=\s*\{([\d., -]+), (?:true|false),')
FIXTURE = re.compile(r'\["([^"]+)"\]\s*=\s*\{([\d., -]+)\}')


def atlas_rows(path):
    file_id = None
    with path.open(encoding="utf-8-sig") as dump:
        for line in dump:
            sheet = re.search(r'= \{ -- (\d+)', line)
            if sheet:
                file_id = int(sheet[1])
            row = ATLAS.search(line)
            if row and file_id is not None:
                yield row[1].lower(), tuple(map(float, row[2].split(","))) + (file_id,)


def check(addons, resources):
    catalog = (ROOT / "ForeverUIStudio/FrameSources.lua").read_bytes()
    with tempfile.TemporaryDirectory() as temp:
        target = Path(temp) / "FrameSources.lua"
        with contextlib.redirect_stdout(io.StringIO()):
            build_frame_catalog.write(addons.resolve(), target)
        current = catalog == target.read_bytes()
    paths = {name: (addon, source) for addon, source, names in GROUP.findall(catalog.decode("utf-8"))
             for name in names.split()}
    frames = (resources / "Frames.lua").read_text(encoding="utf-8")
    initial, dynamic = [set(re.findall(r'"([^"]+)"', text)) for text in frames.split("local LoadOnDemand")]
    fixture = (ROOT / "tests/atlases.lua").read_text(encoding="utf-8")
    requested = {(name.lower(), tuple(map(float, numbers.split(",")))) for name, numbers in FIXTURE.findall(fixture)}
    unmatched = requested.difference(atlas_rows(resources / "AtlasInfo.lua"))
    templates = set(re.findall(r'\["([^"]+)"\]\s*=', (resources / "Templates.lua").read_text(encoding="utf-8")))
    profiles = json.loads((ROOT / "examples/profiles.json").read_text(encoding="utf-8"))
    used = {name for p in profiles if isinstance(p["templates"], list) for name in p["templates"]}
    files = {path for p in profiles for path in p["sources"]["files"]}
    missing = sorted(f for f in files if not (addons / f).is_file())
    # Frame lists include the game's roots and internal event drivers. Report
    # coverage separately from errors in the declared Studio references.
    return {
        "ok": bool(current and paths and requested and not unmatched and files and not missing and used and used <= templates),
        "catalogIdentical": current,
        "catalogPaths": len(paths),
        "catalogSources": len({source for _, source in paths.values()}),
        "catalogAddons": len({addon for addon, _ in paths.values()}),
        "frames": {"initial": len(initial), "initialFound": len(initial & paths.keys()),
                   "loadOnDemand": len(dynamic), "loadOnDemandFound": len(dynamic & paths.keys()),
                   "unindexed": sorted((initial | dynamic) - paths.keys())},
        "atlasFixtures": len(requested),
        "unmatchedAtlases": sorted(name for name, _ in unmatched),
        "profileTemplates": len(used),
        "missingTemplates": sorted(used - templates),
        "profileSources": len(files),
        "missingSources": missing,
    }


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("addons", type=Path, help="Gethe Interface/AddOns")
    parser.add_argument("resources", type=Path, help="Ketho Resources")
    args = parser.parse_args()
    result = check(args.addons, args.resources)
    print(json.dumps(result, indent=2, ensure_ascii=False))
    raise SystemExit(0 if result["ok"] else 1)
