"""Associate four explicitly chosen WoW screenshots with a Skycode reference."""
import argparse
import copy
import hashlib
import json
from pathlib import Path
import re
import shutil
import tempfile

from alpha_contour import enrich_profile, load_rgb
from compare_reference import compare
from extract_savedvariables import parse_savedvariables

ROLES = ("clean", "measurement", "black", "white")


def read_profile(source, series=None):
    text = source.read_text(encoding="utf-8-sig")
    if source.suffix.lower() == ".lua":
        db = parse_savedvariables(text)
        series = series or db["lastReference"]
        profile = json.loads(db["references"][series]["json"])
    else:
        profile = json.loads(text)
    if series and profile["skycode"]["id"] != series:
        raise ValueError("Die Aufnahme-ID stimmt nicht überein.")
    return profile


def gryphon_offsets(regions):
    # These are composite pixels inside the part bounds. Other modules can
    # overlap the same rectangles, so this is not isolated texture alpha.
    def bottom(region):
        return ((region.get("alphaContour") or {}).get("visiblePixelRange") or {}).get("bottom")

    main = [r for r in regions if r.get("module") == "main" and bottom(r) is not None]
    if not main:
        return {}
    edge = max(bottom(r) for r in main)
    return {r["module"]: bottom(r) - edge for r in regions
            if r.get("id") in ("leftGryphon", "rightGryphon") and bottom(r) is not None}


def bundle(profile, paths, output, native=None, origin=None):
    info = profile["skycode"]
    series = info["id"]
    if not re.fullmatch(r"skycode-[0-9]*-[0-9]+", series):
        raise ValueError("Ungültige Aufnahme-ID")
    if any(profile.get(key) for key in ("stale", "simulation", "camera", "clipped")) or profile["previewScale"] != 1:
        raise ValueError("Für dieses Profil ist eine neue Aufnahme nötig.")
    if any(profile.get("sample", {}).get(k) for k in ("dynamic", "hidden", "omissions", "geometrySource")):
        raise ValueError("Die Quelle ist unvollständig oder dynamisch.")
    if [(im["role"], im["id"]) for im in info["images"]] != [(r, f"{series}-{r}") for r in ROLES]:
        raise ValueError("Die vier Bilder gehören zu keiner vollständigen Serie.")
    if len({paths[r].resolve() for r in ROLES}) != 4:
        raise ValueError("Vier getrennte Bilddateien erforderlich.")
    if (native is None) != (origin is None):
        raise ValueError("--native und --origin müssen gemeinsam angegeben werden.")
    result = output / series
    output.mkdir(parents=True, exist_ok=True)
    if result.exists():
        raise FileExistsError(result)
    report = {"id": series, "profileId": profile["profileId"], "images": {}, "nativeComparison": None,
              "buildVerified": info.get("buildVerified", False), "client": profile.get("client")}
    with tempfile.TemporaryDirectory(dir=output) as temp:
        folder = Path(temp) / series
        folder.mkdir()
        images = {}
        for role in ROLES:
            src = paths[role]
            ext = src.suffix.lower()
            if ext not in (".png", ".bmp", ".tga"):
                raise ValueError("Verlustfreie PNG-, TGA- oder BMP-Datei erforderlich.")
            path = folder / f"{series}-{role}{ext}"
            shutil.copyfile(src, path)
            images[role] = path
            w, h = load_rgb(path)[:2]
            if {"width": w, "height": h} != profile["screenResolution"]:
                raise ValueError(f"{role} hat eine abweichende Auflösung.")
            report["images"][role] = {"file": path.name, "sha256": hashlib.sha256(path.read_bytes()).hexdigest()}
        enriched = enrich_profile(copy.deepcopy(profile), images["black"], images["white"])
        if enriched["verification"] != "Alpha-Kontur verifiziert":
            raise ValueError(enriched["alphaContour"].get("reason", "Alpha-Analyse fehlgeschlagen"))
        report["gryphonBottomDeltaPx"] = gryphon_offsets(enriched.get("regions", []))
        if native is not None:
            report["nativeComparison"] = compare(profile, native, images["clean"], profile["client"]["build"], origin)
            shutil.copyfile(native, folder / ("native" + native.suffix.lower()))
        for name, data in (("profile", profile), ("alpha", enriched), ("report", report)):
            (folder / f"{name}.json").write_text(json.dumps(data, ensure_ascii=False, indent=2), encoding="utf-8")
        folder.rename(result)
    return result


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("profile", type=Path, help="Reference JSON or ForeverUIStudio.lua SavedVariables")
    parser.add_argument("--series")
    parser.add_argument("--out", type=Path, required=True)
    for role in ROLES:
        parser.add_argument("--" + role, type=Path, required=True)
    parser.add_argument("--native", type=Path)
    parser.add_argument("--origin", nargs=2, type=int, metavar=("X", "Y"))
    args = parser.parse_args()
    try:
        profile = read_profile(args.profile, args.series)
        print(bundle(profile, vars(args), args.out, args.native, args.origin))
    except (OSError, KeyError, ValueError, TypeError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
