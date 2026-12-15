#!/usr/bin/env python3
"""Compare a native Forever crop with a Studio crop at the same measured scale."""
import argparse
import hashlib
import json
from pathlib import Path

from alpha_contour import load_rgb, resolve_offsets


def compare(profile, native, studio, build, native_origin, threshold=0):
    client = profile.get("client", {})
    if str(client.get("build")) != str(build) or client.get("interface") != 16001:
        raise ValueError("Build oder Interface stimmt nicht mit dem Profil überein")
    if profile.get("stale"):
        raise ValueError("Stale measurement")
    if profile.get("evidence") or profile.get("simulation") or profile.get("camera") or profile.get("clipped"):
        raise ValueError("Unbeschnittenes, natives Clientprofil erforderlich")
    if profile.get("sample", {}).get("omissions"):
        raise ValueError("Das Profil hat ausgelassene Regionen")
    if not 0 <= threshold <= 255:
        raise ValueError("Ungültige Kanaltoleranz")
    width, height, original = load_rgb(native)
    sw, sh, rendered = load_rgb(studio)
    if original == rendered or (width, height) != (sw, sh):
        raise ValueError("Zwei unterschiedliche Vollbildaufnahmen derselben Größe erforderlich")
    if profile["screenResolution"] != {"width": sw, "height": sh}:
        raise ValueError("Bildgröße weicht vom Profil ab")
    if "x" not in profile["previewOriginPx"]:
        raise ValueError("Pixelkalibrierung fehlt")
    ox, oy = resolve_offsets(profile, sw, sh, None, None)
    bbox = profile["reference"]["pixelRange"]
    sx, sy = ox + bbox["left"], oy + bbox["top"]
    nx, ny = native_origin
    w, h = bbox["width"], bbox["height"]
    for x, y in ((sx, sy), (nx, ny)):
        if min(x, y) < 0 or w <= 0 or h <= 0 or x+w > sw or y+h > sh:
            raise ValueError("Ausschnitt außerhalb des Bildes")
    changed = total = peak = 0
    left, top, right, bottom = w, h, 0, 0
    for y in range(h):
        ni = ((ny+y)*sw+nx)*3
        si = ((sy+y)*sw+sx)*3
        for x in range(w):
            diff = max(abs(original[ni+i]-rendered[si+i]) for i in range(3))
            ni += 3
            si += 3
            total += diff
            peak = max(peak, diff)
            if diff > threshold:
                changed += 1
                left, top = min(left, x), min(top, y)
                right, bottom = max(right, x+1), max(bottom, y+1)
    return {
        "profileId": profile["profileId"], "client": client, "globalUIScale": profile["globalUIScale"],
        "previewScale": profile["previewScale"], "resolution": [sw, sh],
        "nativeTopLeft": list(native_origin), "studioTopLeft": [sx, sy], "cropSize": [w, h],
        "sha256": {label: hashlib.sha256(path.read_bytes()).hexdigest()
                   for label, path in (("native", native), ("studio", studio))},
        "threshold": threshold, "differentPixels": changed, "pixelCount": w*h,
        "maxChannelDifference": peak, "meanMaxChannelDifference": round(total/(w*h), 4),
        "differenceBoundsInCrop": [left, top, right, bottom] if changed else None,
        "verification": "Manuelle Abnahme offen",
    }


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("profile", "native", "studio", "out"):
        parser.add_argument("--"+name, type=Path, required=True)
    parser.add_argument("--build", required=True)
    parser.add_argument("--native-origin", nargs=2, type=int, required=True, metavar=("X", "Y"))
    parser.add_argument("--threshold", type=int, default=0)
    args = parser.parse_args()
    try:
        profile = json.loads(args.profile.read_text(encoding="utf-8-sig"))
        if args.out.resolve() in [p.resolve() for p in (args.native, args.studio, args.profile)]:
            raise ValueError("Separaten Ausgabepfad angeben")
        result = compare(profile, args.native, args.studio, args.build, args.native_origin, args.threshold)
        args.out.write_text(json.dumps(result, indent=2, ensure_ascii=False)+"\n", encoding="utf-8")
    except (ValueError, KeyError, TypeError, OSError) as exc:
        parser.error(str(exc))


if __name__ == "__main__":
    main()
