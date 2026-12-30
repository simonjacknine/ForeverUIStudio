# Privacy in Forever UI Studio

[Deutsch](PRIVACY.de.md) · [User guide](README.en.md)

These notes cover the development build. The published 1.2.0 package predates the new controls.

Open **View → Privacy and data** or type `/foreverui privacy`. Preferences apply across characters on the account. Studio sends no telemetry, measurements or images to its developers. You decide what to copy or upload.

## Reporting an issue

1. Start with the addon version, game build and steps using a sample frame.
2. If a measurement would help, open **Preview support JSON** in the Inspector or designer. The preview shows the entire text you can copy with Ctrl+A and Ctrl+C. It contains the build, interface, view type, local geometry and anchors with neutral IDs such as `e1`. An unusual layout may still be recognizable. This support format cannot be imported as a design.
3. **Preview protected screenshot** shows the masked view without creating a file. Press Esc or click to return. Review the entire image and the actual file's metadata before sharing.
4. A GitHub issue is public. Include only the necessary details or crops. Keep account paths, `ForeverUIStudio.lua`, complete exports and Skycode bundles private. Others may have copied any attachments you already posted.

## Screen and files

**Protect screenshots** is on by default. Studio's **Screenshot** button makes the background opaque and hides copied text including player and target names, recognized portraits and the minimap. Original frames stay untouched. Other overlays and text embedded in textures may still be visible. The protection only applies to Studio captures and protected previews. Print Screen, external recording software and hiding the controls with F8 do not activate it.

**B/W alpha pair** and **Skycode** require the original pixels. With protection enabled, each sequence requires one-time approval. Original images may show names. WoW stores them in its Screenshots folder. The offline tool encodes fresh PNG files from RGB values for the local bundle, including the optional reference image. It drops original file names and embedded author fields. Visible content remains. Checksums in the report refer to the newly encoded files.

**Copy JSON**, **Design JSON**, Lua layouts and offline extractions contain full data. They can include names, asset paths, timestamps, screen resolution, installed addons, action states and displayed key bindings. Exported design filenames are based on layout names.

## Managing local data

WoW writes `ForeverUIStudioDB` to account-wide SavedVariables on logout or `/reload`. Other locally active addons can access global Lua tables.

- Studio remembers the view, favorites, up to 24 recent items, guides and shortcuts. Projects and layouts retain loaded sources, including custom frame paths, to restore your work. **Remember searches and frame input** is off by default. Enabling it includes input fields in projects and the last loaded frame path in settings.
- Studio saves the last nonempty draft and the workspace before loading a project by default. Turn off automatic recovery to prevent new copies. You can delete existing copies separately. Older projects retain their contents until overwritten or deleted.
- Under **Account storage**, choose a category and entry. Click **Delete entry** or **Clear category** twice to confirm. Categories are independent. Check snapshots, B/W pairs, Skycode series, components, the draft and the previous workspace separately. Records have no automatic expiration. New edits can create a fresh draft.
- To reset all local settings and data, quit WoW and move only `ForeverUIStudio.lua` and any `ForeverUIStudio.lua.bak` from `WTF/Account/<Account>/SavedVariables/` to a private backup folder. Manage old backups, screenshots and exports separately.

## Other services

Addon Gazette receives release notes locally. When BetterBlizzFrames is enabled, Studio can use its display settings, version and visible player or target frames. GitHub and CurseForge handle the package and release metadata during distribution. Their respective policies apply to downloads and public posts. See [GitHub](https://docs.github.com/en/site-policy/privacy-policies/github-general-privacy-statement) and [CurseForge](https://www.curseforge.com/).
