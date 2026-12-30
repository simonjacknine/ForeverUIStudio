# Forever UI Studio

## Release-Check: Patchnotes kuratieren

Vor jedem Release den [Addon Gazette Patch Notes Editor](https://github.com/simonjacknine/addongazette/blob/main/docs/PATCH_NOTES_EDITOR.md) **anwenden**, bevor Patchnotes generiert, das Paket gebaut, ein Tag gesetzt oder der Release veröffentlicht wird. Den finalen Stand mit der zuletzt veröffentlichten Version vergleichen. Nur bestätigte, spielersichtbare Änderungen aufnehmen, Dopplungen zusammenführen und nötige Spieleraktionen zuerst nennen. Unklare Angaben zurückstellen; bei rein internen Änderungen keine spielersichtbare Änderung erfinden.

Die englische und deutsche Fassung in `CHANGELOG.md` und `CHANGELOG.de.md` inhaltlich abgleichen und die Gazette-/GitHub-/CurseForge-Notizen prüfen (ggf. als Textvorschau). Veröffentlichte Einträge und Release-IDs unverändert lassen. Anschließend den bestehenden [Release-Ablauf](RELEASE.md) verwenden.

## JackNine development workflow

Apply the versioned [JackNine Development Standard](docs/DEVELOPMENT_WORKFLOW.md) on every task, including when Superpowers is unavailable. Follow existing project-specific checks and release instructions. Use GitHub Flow with scoped branches and pull requests. AI may merge only after authenticated Codex Code Review of the exact current PR head has completed without unresolved blocking findings, all required checks have passed, and no required in-game/manual test or other human approval is outstanding. Recheck after changes; never bypass protections. Do not publish, tag or upload a release without explicit maintainer authorization. Keep private captures, credentials and unrelated local data out of Git and release artifacts.
