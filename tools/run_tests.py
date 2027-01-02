#!/usr/bin/env python3
"""Offline test runner for Forever UI Studio (Lua 5.1 syntax, unit & integration tests, TOC/XML, Python tools)."""

from __future__ import annotations

import argparse
import json
import pathlib
import shutil
import subprocess
import sys
import xml.etree.ElementTree as ET

ROOT = pathlib.Path(__file__).resolve().parent.parent
ADDON_DIR = ROOT / "ForeverUIStudio"
TOC_PATH = ADDON_DIR / "ForeverUIStudio.toc"
EXAMPLES_PATH = ROOT / "examples" / "profiles.json"


def find_lua51() -> str | None:
    """Return an executable compatible with WoW's Lua 5.1 runtime, or None."""
    for candidate in ("lua5.1", "luajit", "texlua", "lua"):
        exe = shutil.which(candidate)
        if not exe:
            continue
        try:
            proc = subprocess.run(
                [exe, "-e", "print(_VERSION)"],
                capture_output=True,
                text=True,
                timeout=5,
                check=False,
            )
        except OSError:
            continue
        if proc.returncode == 0 and "Lua 5.1" in proc.stdout:
            return exe
    return None


def print_install_help() -> None:
    print(
        "Fehler: Keine Lua-5.1-Laufzeit gefunden (gesucht: lua5.1, luajit, texlua, lua 5.1).\n"
        "Installation:\n"
        "  - Debian/Ubuntu: sudo apt-get update && sudo apt-get install -y lua5.1\n"
        "  - macOS (Homebrew): brew install lua@5.1\n"
        "  - Windows (Scoop): scoop install lua51  (oder MSYS2 / LuaBinaries 5.1)\n",
        file=sys.stderr,
    )


def check_lua_syntax() -> int:
    luac = shutil.which("luac5.1")
    lua_files = sorted(ADDON_DIR.glob("*.lua")) + sorted((ROOT / "tests").glob("*.lua"))
    if not luac:
        print("Hinweis: luac5.1 nicht gefunden – reine Bytecode-Syntaxprüfung wird über lua5.1 abgedeckt.")
        return len(lua_files)
    for path in lua_files:
        proc = subprocess.run([luac, "-p", str(path)], capture_output=True, text=True, check=False)
        if proc.returncode != 0:
            print(f"Lua-5.1-Syntaxfehler in {path.relative_to(ROOT)}:\n{proc.stderr}", file=sys.stderr)
            raise SystemExit(1)
    print(f"OK: luac5.1 Syntaxprüfung ({len(lua_files)} Lua-Dateien)")
    return len(lua_files)


def check_toc_and_xml() -> None:
    if not TOC_PATH.exists():
        raise SystemExit(f"TOC fehlt: {TOC_PATH}")
    seen: set[str] = set()
    headers: dict[str, str] = {}
    entries: list[str] = []
    for raw in TOC_PATH.read_text(encoding="utf-8").splitlines():
        line = raw.strip()
        if not line:
            continue
        if line.startswith("##"):
            key, _, val = line[2:].partition(":")
            headers[key.strip()] = val.strip()
            continue
        if line.startswith("#"):
            continue
        if line in seen:
            raise SystemExit(f"Doppelter TOC-Eintrag: {line}")
        seen.add(line)
        entries.append(line)
        target = ADDON_DIR / line
        if not target.is_file():
            raise SystemExit(f"TOC verweist auf fehlende Datei: {line}")
        if target.suffix.lower() == ".xml":
            try:
                ET.parse(target)
            except ET.ParseError as exc:
                raise SystemExit(f"XML-Fehler in {line}: {exc}") from exc

    if headers.get("Interface") != "16001":
        raise SystemExit(f"Erwartetes TOC-Interface 16001, gefunden: {headers.get('Interface')!r}")
    if "ForeverUIStudioDB" not in headers.get("SavedVariables", ""):
        raise SystemExit("TOC muss SavedVariables: ForeverUIStudioDB deklarieren")
    if headers.get("X-AddonGazette") != "1":
        raise SystemExit("TOC muss X-AddonGazette: 1 deklarieren")
    print(f"OK: TOC & XML geprüft ({len(entries)} Dateien, Interface {headers['Interface']})")


def run_step(cmd: list[str], label: str) -> None:
    proc = subprocess.run(cmd, cwd=ROOT, check=False)
    if proc.returncode != 0:
        raise SystemExit(f"Fehlgeschlagen ({label}) mit Exit-Code {proc.returncode}")


def check_examples_json() -> None:
    data = json.loads(EXAMPLES_PATH.read_text(encoding="utf-8"))
    if not isinstance(data, list) or len(data) != 59:
        raise SystemExit(f"examples/profiles.json muss 59 Profile enthalten, gefunden: {len(data) if isinstance(data, list) else type(data)}")
    for item in data:
        if "profileId" not in item or "previewOriginPx" not in item:
            raise SystemExit(f"Unvollständiges Profil in examples/profiles.json: {item.get('profileId')}")
    print(f"OK: examples/profiles.json validiert ({len(data)} Profile)")


def main() -> int:
    parser = argparse.ArgumentParser(description="Offline-Testsuite für Forever UI Studio ausführen.")
    parser.add_argument("--examples", action="store_true", help="examples/profiles.json beim Testlauf neu erzeugen")
    parser.add_argument("--skip-python", action="store_true", help="Python-Unittests überspringen")
    args = parser.parse_args()

    lua = find_lua51()
    if not lua:
        print_install_help()
        return 1

    print(f"Verwende Lua-5.1-Laufzeit: {lua}")
    check_toc_and_xml()
    check_lua_syntax()
    run_step([lua, "tests/unit.lua"], "Lua-Unit-Tests")
    run_cmd = [lua, "tests/run.lua"]
    if args.examples:
        run_cmd.append("--examples")
    run_step(run_cmd, "Lua-Integrationstests")
    run_step([lua, "tests/workspace.lua"], "Arbeitsfläche 1.0")
    run_step([lua, "tests/maintenance.lua"], "Wartungsregressionen")
    run_step([lua, "tests/inspector.lua"], "Inspektor, Profilvergleich und Arbeitsfläche")
    run_step([lua, "tests/studio_workflows.lua"], "Bibliothek, Projekte, Auflösungen und Skycode")
    run_step([lua, "tests/betterblizzframes.lua"], "BetterBlizzFrames · Live-Ansichten und Stilbeispiele")
    run_step([lua, "tests/privacy.lua"], "Datenschutz, Support-Export und lokale Datenverwaltung")
    run_step([lua, "tests/gamepad.lua"], "Native Gamepad-Aktionsleisten")
    run_step([lua, "tests/bbf_styles.lua"], "BetterBlizzFrames und Stilvorschauen")
    run_step([lua, "tests/flareui.lua"], "FlareUI und Modulvorschauen")
    run_step([lua, "tests/flareui.lua", "--disabled"], "Ohne FlareUI")
    run_step([lua, "tests/localization.lua"], "Lokalisierung und Sprachwechsel")
    check_examples_json()

    if not args.skip_python:
        run_step([sys.executable, "-m", "unittest", "discover", "-s", "tests", "-v"], "Python-Tests")

    print("ALLE OFFLINE-TESTS ERFOLGREICH.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
