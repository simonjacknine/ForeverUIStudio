# Releases

1. Merge the release changes, including the version in `ForeverUIStudio/ForeverUIStudio.toc`.
2. Create and save a GitHub **draft** with tag `vX.Y.Z` (or `vX.Y.Z-hotfix`) and add the player-facing changelog. Create/push the matching tag at the release commit **after** saving the draft. The tag must contain the workflows. The hotfix suffix belongs to the tag, not the TOC version.
3. In Actions, wait for **Build GitHub release assets**. It runs the Lua and packaging tests, builds `ForeverUIStudio-X.Y.Z.zip` and `SHA256SUMS.txt`, and attaches both to the existing draft without replacing assets. A manual run builds an Actions artifact only; it does not attach or publish a release.
4. Review the draft, then click **Publish release**. If configured, **Publish GitHub release to CurseForge** validates the published ZIP and checksum, resolves the current CurseForge ID for WoW Forever 1.60.1, and uploads that ZIP with the GitHub release notes. The run summary records the returned CurseForge file ID. Acceptance is not the same as public approval.

## One-time CurseForge setup

Set these under GitHub **Settings → Secrets and variables → Actions** for **ForeverUIStudio**:

- Secret `CF_API_TOKEN`: a CurseForge **Upload API** token with access to the Forever UI Studio project.
- Variable `CURSEFORGE_PROJECT_ID`: the numeric ID of **Forever UI Studio**, not Next! or Input Monitor.
- Variable `CURSEFORGE_ENABLED`: `true` when ready to allow automatic uploads.

The manual CurseForge workflow is always a dry run and validates an existing **published** release with its two assets. It does not create an upload reservation or write to CurseForge. No previous release is republished automatically.

If an upload fails after the `curseforge/vX.Y.Z/Forever` reservation is created, check the CurseForge project for the file first. The reservation deliberately survives uncertain failures. Only clear that specific reservation and retry the failed job after confirming no file was accepted. No automatic retries or duplicate uploads.

[CurseForge Upload API](https://support.curseforge.com/support/solutions/articles/9000197321)
