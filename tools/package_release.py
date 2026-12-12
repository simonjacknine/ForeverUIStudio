"""Build the installable Forever UI Studio ZIP from a version-matched checkout."""
import hashlib
import json
from pathlib import Path, PurePosixPath
import re
import sys
import zipfile


def load_expected_interfaces(root):
    pins = json.loads((root / "tools" / "client-versions.json").read_text(encoding="utf-8"))["flavors"]
    interfaces = {str(flavor["interface"]) for flavor in pins.values()}
    if not interfaces:
        raise ValueError("No client interfaces pinned in tools/client-versions.json")
    return interfaces


def build(root, tag, output):
    match = re.fullmatch(r"v([0-9]+\.[0-9]+\.[0-9]+)(?:-hotfix)?", tag)
    if not match:
        raise ValueError(f"Unsupported release tag: {tag}")
    addon = root / "ForeverUIStudio"
    toc = addon / "ForeverUIStudio.toc"
    lines = toc.read_text(encoding="utf-8-sig").splitlines()
    versions = [line.partition(":")[2].strip() for line in lines if line.startswith("## Version:")]
    if versions != [match[1]]:
        raise ValueError(f"Release tag {tag} differs from TOC version {versions}")
    interface_lines = [line.partition(":")[2].strip() for line in lines if line.startswith("## Interface:")]
    declared = {part for line in interface_lines for part in re.split(r",\s*", line) if part}
    expected_interfaces = load_expected_interfaces(root)
    if len(interface_lines) != 1 or declared != expected_interfaces:
        raise ValueError(f"Expected pinned interface(s) {sorted(expected_interfaces)}, got {interface_lines}")
    files = {f"ForeverUIStudio/{toc.name}": toc}
    if (root / "LICENSE").is_file():
        files["ForeverUIStudio/LICENSE"] = root / "LICENSE"
    for line in lines:
        entry = line.strip().replace("\\", "/")
        if not entry or entry.startswith("#"):
            continue
        path = PurePosixPath(entry)
        if path.is_absolute() or ".." in path.parts or path.suffix.lower() not in {".lua", ".xml"}:
            raise ValueError(f"Unexpected TOC entry: {entry}")
        files[f"ForeverUIStudio/{path}"] = addon / path
    if not {f"ForeverUIStudio/{name}" for name in ("Studio.lua", "Parts.xml")} <= files.keys():
        raise ValueError("Missing Studio scripts or templates")
    for path in files.values():
        if not path.is_file() or path.is_symlink() or not path.resolve().is_relative_to(root.resolve()):
            raise ValueError(f"Invalid addon file: {path}")
    contents = {name: path.read_bytes() for name, path in files.items()}
    output.mkdir(parents=True, exist_ok=True)
    package = output / f"ForeverUIStudio-{tag[1:]}.zip"
    checksums = output / "SHA256SUMS.txt"
    if package.exists() or checksums.exists():
        raise FileExistsError("Release artifacts already exist")
    with zipfile.ZipFile(package, "x", zipfile.ZIP_DEFLATED) as archive:
        for name, data in sorted(contents.items()):
            info = zipfile.ZipInfo(name, (2026, 1, 1, 0, 0, 0))
            info.external_attr = 0o644 << 16
            archive.writestr(info, data, compress_type=zipfile.ZIP_DEFLATED)
    with zipfile.ZipFile(package) as archive:
        if archive.testzip() or set(archive.namelist()) != set(contents):
            raise ValueError("Release ZIP failed verification")
        for name, data in contents.items():
            if archive.read(name) != data:
                raise ValueError(f"Corrupted ZIP entry: {name}")
    digest = hashlib.sha256(package.read_bytes()).hexdigest()
    with checksums.open("x", encoding="ascii") as file:
        file.write(f"{digest}  {package.name}\n")
    print(f"Verified {package.name}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        raise SystemExit("Usage: package_release.py vX.Y.Z OUTPUT_DIRECTORY")
    build(Path(__file__).resolve().parents[1], sys.argv[1], Path(sys.argv[2]))
