## [1.2.0] - 2026-12-15

### Added

- Search with German or English terms and browse matching frames in a hierarchy. Guided loading explains which in-game window to open and how to return to the selected control.
- Turn on **Fixed canvas** to keep measurements in place when you show or hide the sidebars.
- Send one element, a selected region or all visible elements from the Inspector to the designer. Undo the whole transfer in one step.
- Save both workspaces as a named project. Loading a project restores the layout, selection, camera, guides and view settings. You can return to the previous workspace.
- The designer checks layouts at 1080p, 1440p and 4K. Select a warning to locate the affected layer. Mark reserved areas to catch unwanted overlaps.
- Start the Skycode reference assistant manually with `/foreverui skycode`. It captures four images and exports the matching measurements as JSON. Use `tools/skycode_bundle.py` from the repository to combine the files offline.

### Fixed

- The Inspector shows green only after a successful measurement. If the next capture fails, the last successful measurement is marked **Stale** in the preview, saved snapshots and JSON exports.

## [1.1.0] - 2026-12-14

### Added

- Inspect the frame tree, search its children and follow Blizzard anchor relationships. Live updates refresh dynamic frames while you work.
- Preview search results and filter the library by availability. Status colors distinguish available, incomplete and blocked content.
- Save separate snapshots of the same frame and compare two profiles by region ID. The color overlay shows geometry changes, additions and removals with adjustable pixel tolerance.
- Resize both sidebars, collapse tool groups or enable compact mode. Zoom with the wheel, pan with a right or middle drag and add movable guides from View.
- Change Studio shortcuts in the footer. Ctrl+F focuses search, Ctrl+D compares profiles and Ctrl+0 resets the view.

### Fixed

- Editing a layer preserves the layout name you typed, even before you press Enter. Custom frame paths such as `HUD.Test` and `HUD_Test` now save to separate profiles.
- The Inspector retains the last successful preview after combat or a failed lookup. It reuses working copies and checks whether the game has replaced a dynamic frame.
- Undo and redo reuse existing layers. If a deleted layer's source is missing, a placeholder preserves its size and connections.
- Invalid JSON numbers and incorrectly typed settings no longer replace the current layout. The importer positions all layers in one pass after checking their connections.
- Pixel bounds tolerate floating-point rounding at integer edges. The main action bar uses the displayed page when individual buttons have no slot data.
- The offline extractor preserves existing files and gives conflicting exports distinct names. Use `--alpha-pairs-dir` to extract measurements saved with B/W captures.

## [1.0.2] - 2026-12-12

### Changed

- The Inspector opens first after login or /reload. Use /foreverui design to start in Design mode.
- The Inspector checks a preview before adding it to Active elements. If a capture fails, your previous preview and measurements stay available.
- Choose Load preview to load the Blizzard module on demand. If a panel needs live game data, choose Open original, display the relevant content and select Back to Studio to retry.

### Fixed

- The Inspector can now preview panels such as Professions before WoW positions them, using their original sizes, anchors and child regions.
- Catalog searches handle German umlauts correctly. Short queries no longer match every module through the shared Blizzard_ prefix.
- Text labels and simple markers replace symbols that appeared as empty squares on some controls.

## [1.0.1] - 2026-12-12

**English and German localization**

Forever UI Studio now uses **English by default**. If your WoW client is set to German, the Studio opens in German automatically.

- The inspector, design workspace, frame catalog, preview variants, help, shortcuts and error messages follow the selected language. Text copied from live Blizzard frames stays in the game's language.
- Type `/foreverui here` to inspect the frame under the cursor. The existing `/foreverui hier` command works in either language.
- You can open existing layouts in either language. Custom names, frame identifiers, anchors and JSON field names stay intact.
- AddonGazette uses the same language selection and includes an English recap of 1.0.0. You can use the Studio without AddonGazette.

**Install or update**

Download **ForeverUIStudio-1.0.1.zip** from the release assets. Extract the `ForeverUIStudio` folder into your WoW Forever `Interface/AddOns` directory. Enable the addon and open it with `/foreverui` or `/foreverui design`.

For **WoW Forever 1.60.1** (Interface 16001). [English guide](https://github.com/simonjacknine/ForeverUIStudio/blob/v1.0.1/README.en.md) · [Deutsche Anleitung](https://github.com/simonjacknine/ForeverUIStudio/blob/v1.0.1/README.md)

## [1.0.0] - 2026-12-12

**English translation of the original release notes**

Forever UI Studio lets you inspect the WoW Forever interface, design layouts and export measurements. The preview includes 58 variants covering player and target frames, the minimap, quest tracker, action bars, experience and reputation.

**What's new in 1.0.0**

- **Unobstructed preview** — Press F8 to hide the controls. Press Esc or F8, or click the translucent button in the upper left to bring them back.
- **Inspector** — Search and the Live HUD filter help you find inherited child elements, chat input boxes and available action buttons. The latest capture status shows which content the client exposes.
- **Design mode** — Group layers, save reusable components and use Ctrl+Z and Ctrl+Y to undo or redo edits. Detached regions retain their size and masks.
- **Frames and bars** — Preview resting, threat, party leadership and enemy level states. The minimap supports zoom buttons and a header below the map. The quest tracker uses corrected anchors. Experience and reputation bars can appear together.
- **Action bars** — The Studio remembers module selections per layer and includes them in exports. It displays available key bindings, charges, action names and cooldowns.
- **Measurement and export** — Compare individual modules with their originals. Missing regions appear in the details panel and JSON. Screenshot pair analysis accounts for physical screen resolution.
- **Optional AddonGazette 1.0.0 or later** — Filter patch notes by new features, improvements and fixes. Switching between English and German preserves your read status. Run `/gazette check ForeverUIStudio` to check registration.

**Installing 1.0.0**

Extract `ForeverUIStudio-1.0.0.zip` from the [1.0.0 release](https://github.com/simonjacknine/ForeverUIStudio/releases/tag/v1.0.0) into your WoW Forever `Interface/AddOns` directory. Enable the addon and run `/foreverui` or `/foreverui design`.

**Verification**

The offline tests cover 348 geometry cases and 786 individually selectable regions. The UI sources were checked against Forever builds 71139 and 71346. Loading the addon in game and comparing the previews with native screenshots remain unverified.

[Original 1.0.0 guide](https://github.com/simonjacknine/ForeverUIStudio/blob/v1.0.0/README.md) · [Sources and verification](https://github.com/simonjacknine/ForeverUIStudio/blob/v1.0.0/SOURCES.md)
