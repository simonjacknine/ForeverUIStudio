"""Synchronize Addon Gazette's localized release data with Studio's API v1 adapter."""

import argparse
import hashlib
from pathlib import Path
import shutil
import subprocess
import tempfile


ROOT = Path(__file__).resolve().parents[1]
ADDON = ROOT / "ForeverUIStudio"
TOC = ADDON / "ForeverUIStudio.toc"
PROVIDER = ADDON / "GazetteProvider.lua"
STATE = ROOT / ".gazette" / "ForeverUIStudio.json"
START = b"-- BEGIN GENERATED GAZETTE DATA\n"
END = b"-- END GENERATED GAZETTE DATA\n"
MARKER = b"-- Addon Gazette generated provider v1 / SHA256 "


def compose(studio, generated):
    header, _, body = generated.partition(b"\n")
    if header != MARKER + hashlib.sha256(body).hexdigest().encode():
        raise ValueError("Invalid generated provider checksum")
    # The pinned generator separates its data from its stock adapter at this marker.
    data, marker, _ = body.partition(b"\n-- Addon Gazette API v1.")
    if not marker or not data.startswith(b"local language = GetLocale()\nlocal profile, releases\n"):
        raise ValueError("Unexpected Gazette format. Check the generator version.")
    if studio.count(START) != 1 or studio.count(END) != 1 or studio.index(START) > studio.index(END):
        raise ValueError("Missing or ambiguous Studio data markers")
    return studio.partition(START)[0] + START + data.rstrip() + b"\n" + END + studio.partition(END)[2]


def sync(cli):
    # Stage both outputs so a failed generation or validation leaves the checkout alone.
    with tempfile.TemporaryDirectory() as tmp:
        stage = Path(tmp)
        toc = stage / TOC.name
        provider = stage / PROVIDER.name
        state = stage / STATE.name
        shutil.copyfile(TOC, toc)
        shutil.copyfile(STATE, state)
        subprocess.run([
            cli, "generate", "--toc", toc, "--changelog", "CHANGELOG.md",
            "--content-locale", "enUS", "--translation", "deDE=CHANGELOG.de.md",
            "--id-strategy", "sequence", "--state", state, "--previous", PROVIDER,
            "--history-limit", "all",
        ], cwd=ROOT, check=True)
        provider.write_bytes(compose(PROVIDER.read_bytes(), provider.read_bytes()))
        for locale in ("enUS", "deDE", "frFR"):
            subprocess.run([cli, "validate", provider, "--toc", toc, "--previous", PROVIDER,
                            "--locale", locale], cwd=ROOT, check=True)
        shutil.copyfile(state, STATE)
        shutil.copyfile(provider, PROVIDER)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gazette", default="gazette", help="Path to the Addon Gazette CLI")
    parser.add_argument("--check-generated", type=Path, help="Compare the CI output without writing files")
    args = parser.parse_args()
    try:
        if args.check_generated:
            studio = PROVIDER.read_bytes()
            if compose(studio, args.check_generated.read_bytes()) != studio:
                parser.error("Stale Studio provider. Run python3 tools/sync_gazette.py and commit both outputs.")
        else:
            sync(args.gazette)
    except subprocess.CalledProcessError as error:
        # The CLI already printed the diagnostic with the affected version or source line.
        raise SystemExit(error.returncode) from None
    except (OSError, ValueError) as error:
        parser.error(str(error))


if __name__ == "__main__":
    main()
