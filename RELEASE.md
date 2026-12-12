# Releases

## Prepare the bilingual patch notes

Use Python 3.12 and Node.js 24. Install the [Addon Gazette CLI](https://github.com/simonjacknine/addongazette/blob/f592def4ff6ef4ae81dc661616c2d2fd21907d62/docs/GENERATION.md) once in a separate directory. Run these commands from the Studio repository in a POSIX shell.

```sh
gazette_dir="$(pwd)/../addongazette-cli"
git clone https://github.com/simonjacknine/addongazette.git "$gazette_dir"
git -C "$gazette_dir" checkout --detach f592def4ff6ef4ae81dc661616c2d2fd21907d62
python3.12 -m venv "$gazette_dir/.venv"
"$gazette_dir/.venv/bin/python" -m pip install --only-binary=:all: -r "$gazette_dir/tests/requirements.txt"
```

1. Set the version in `ForeverUIStudio/ForeverUIStudio.toc`. Add matching sections to [CHANGELOG.md](CHANGELOG.md) (English fallback) and [CHANGELOG.de.md](CHANGELOG.de.md) (German), newest first. Use a heading such as `## [1.2.3] - 2026-12-15` and bullets under `### Added`, `### Changed` or `### Fixed` (`Neu`, `Verbessert`, `Behoben`). Use `## [Unreleased]` for work in progress.
2. Run the following in the Studio repository before committing.

```sh
export PATH="$PWD/../addongazette-cli/tools:$PWD/../addongazette-cli/.venv/bin:$PATH"
python3 tools/sync_gazette.py
python3 tools/run_tests.py
```

3. Commit both changelogs, the TOC, `ForeverUIStudio/GazetteProvider.lua` and `.gazette/ForeverUIStudio.json` together. The sync tool replaces the generated data block and validates Studio's registration code in German, English and a fallback locale. Keep the CLI and both workflow pins in sync when upgrading the generator.

The ledger preserves IDs 1–4 and their original translations from the v1.0.1 provider. It assigns one shared ID per new version. Keep it in Git and never reinitialize it. Publish corrections under a new version. A rebuild with the same version, including a hotfix, retains its ID and notes. The ledger stays outside the game ZIP.

## Build and publish

1. Merge the tested release commit. Pull requests and manual builds validate both load orders and preview the translations. Relevant pushes to `main` also run the provider checks and preview.
2. Create and save a GitHub **draft** with tag `vX.Y.Z` (or `vX.Y.Z-hotfix`) and add the player-facing changelog. Create/push the matching tag at the release commit **after** saving the draft. The tag must contain the workflows. Keep the hotfix suffix on the tag only.
3. In Actions, wait for **Build GitHub release assets**. It regenerates the data in a temporary directory, checks the committed provider and ledger, runs the test suite and builds the ZIP and `SHA256SUMS.txt`. Gazette checks the packaged TOC and provider byte for byte before upload. Only tag pushes attach files to an existing draft. Existing assets are preserved. Manual runs create an Actions artifact only.
4. Review the draft, then click **Publish release**. If configured, **Publish GitHub release to CurseForge** validates the published ZIP and checksum, resolves the current CurseForge ID for WoW Forever 1.60.1, and uploads that ZIP with the GitHub release notes. The run summary records the returned CurseForge file ID. Acceptance is not the same as public approval.

## One-time CurseForge setup

Set these under GitHub **Settings → Secrets and variables → Actions** for **ForeverUIStudio**:

- Secret `CF_API_TOKEN`: a CurseForge **Upload API** token with access to the Forever UI Studio project.
- Variable `CURSEFORGE_PROJECT_ID`: the numeric ID of **Forever UI Studio**, not Next! or Input Monitor.
- Variable `CURSEFORGE_ENABLED`: `true` when ready to allow automatic uploads.

The manual CurseForge workflow is always a dry run and validates an existing **published** release with its two assets. It does not create an upload reservation or write to CurseForge. No previous release is republished automatically.

If an upload fails after the `curseforge/vX.Y.Z/Forever` reservation is created, check the CurseForge project for the file first. The reservation deliberately survives uncertain failures. Only clear that specific reservation and retry the failed job after confirming no file was accepted. No automatic retries or duplicate uploads.

[CurseForge Upload API](https://support.curseforge.com/support/solutions/articles/9000197321)
