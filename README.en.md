# Forever UI Studio 1.2.0

[Deutsch](README.md) · [Patch notes](CHANGELOG.md) · [Privacy](PRIVACY.md)

Forever UI Studio is a standalone development addon for **WoW Forever 1.60.1**. Inspect live frames, try fixed example states, build layouts and export measurements for Skycoat.

## Privacy in the development build

Open **View → Privacy and data** or type `/foreverui privacy` to preview a protected screenshot, review a minimal support JSON and manage local data. These features are not included in v1.2.0. [What does Studio store and how can I delete it?](PRIVACY.md)

## New in 1.2.0

- Search by English or German synonyms, combine terms and use **Hierarchy** to navigate matching paths. **Flat list** returns to the technical results. A green status requires a successful measurement. **Stale** remains visible in snapshots and exported profiles until a fresh live capture succeeds. **Open original** gives instructions for context-dependent windows. Keep the requested control open and return to Studio to retry that path.
- **View > Fixed canvas** keeps the native measurement area stable beneath the panels. **To designer** transfers a whole element, a visible region or all visible elements in one undoable step. **Projects** saves both workspaces under one name, including settings, selection and layout. Sources are resolved locally again on load. With automatic recovery enabled you can restore the previous workspace.
- The designer automatically checks the layout at 1080p, 1440p and 4K. **Check resolutions** opens the report in either mode. Select a warning to focus its layer. Use **Reserved area** to flag unwanted overlaps. These checks project the bounds at the current UI scale.
- Only **`/foreverui skycode`** starts the reference assistant. Select a visible native source or modular action bar at 100% and native resolution. Use lossless screenshots. With screenshot protection on, confirm **Allow this capture** to record unmasked originals. **Start series** records a clean image, measurement, black background and white background in that order. Esc cancels the series. Copy the reference JSON or use the SavedVariables file after a UI reload. WoW stores the images separately.

```powershell
python tools/skycode_bundle.py ../FUI-private/reference.json --clean ../FUI-private/01.tga --measurement ../FUI-private/02.tga --black ../FUI-private/03.tga --white ../FUI-private/04.tga --out ../FUI-private/out
```

The tool creates an ID-specific folder with re-encoded PNGs free of source file metadata, the profile, alpha analysis and report. This local bundle still contains full images and unfiltered measurements. Add `--native original.tga --origin X Y` to compare against a separate native image with a known top-left origin.

## Getting started

1. Download [ForeverUIStudio-1.2.0.zip](https://github.com/simonjacknine/ForeverUIStudio/releases/download/v1.2.0/ForeverUIStudio-1.2.0.zip). Extract it into the Forever installation's `Interface/AddOns` folder. Check that the manifest is at `Interface/AddOns/ForeverUIStudio/ForeverUIStudio.toc`.
2. Enable the addon and type `/foreverui`. A German client selects German. All other clients use English. The Studio keeps text captured from the game, technical frame names and your custom names as supplied.
3. Choose a sample from the library. The six categories cover player and target frames, the minimap, quest tracker, action bars, experience and reputation. Use **Full native view** to inspect what the client currently shows.

The first `/foreverui` after login or `/reload` opens the Inspector. Use `/foreverui design` to start in Design mode. Reopening the Studio during the same session preserves your mode.

| Key or command | Action |
| --- | --- |
| `/foreverui inspect PlayerFrame` | Inspect a named frame. |
| `/foreverui here` or `/foreverui hier` | Inspect the recognized frame under the cursor. |
| `/foreverui design` | Open the design workspace. |
| F8 | Hide or restore the controls. When the picker is active, F8 selects its target. |
| Esc | Cancel the picker, restore hidden controls or close the Studio. |
| Shift + drag | Move a whole element. |
| Alt + drag | Scale the selected element. |
| Ctrl + click | Select multiple layers in design mode. |
| Ctrl+Z / Ctrl+Y | Undo or redo a layout edit. |

A translucent **Studio · Esc** button remains available when the controls are hidden. The Studio pauses previews and keyboard shortcuts in combat. It leaves your key bindings intact.

## Workspace

| Control | Action |
| --- | --- |
| Drag a sidebar grip | Resize that side. Right-click its grip to reset it. |
| Click a group heading | Collapse or expand the tools in that group. |
| Wheel or **− / +** | Zoom between 25% and 400%. The wheel keeps the point under the cursor in focus. |
| Right or middle drag | Pan the view. Click the zoom percentage or press **Ctrl+0** to reset it. |
| **View** or **Alt+V / Alt+H** | Add a vertical or horizontal guide. Drag to move it or right-click to remove it. Its label shows the offset from the canvas center in UI units. |
| **View → Compact mode** | Reduce the size of the sidebars and footer. Use **Help** to show the shortcut hints again. |
| **Shortcuts** | Choose an action and press a new combination. Esc cancels. Conflicts are reported. Bindings apply only within the Studio. |

Navigation works in both modes. Use the scale slider or Alt-drag to resize an element. Reset the view before capturing an alpha pair or performing a native screenshot comparison. Design mode can snap to guides. Sidebar widths, collapsed groups, guides, compact mode, shortcut bindings, tolerance and the live update setting persist across reloads.

### Inspecting children and anchors

Press **Ctrl+F** in the Inspector to search. Typing or hovering over a result previews it without loading modules or opening game windows. Press Enter to select a directly available first result. **Any availability** filters the list. Green means available, amber indicates partial or layout-only content, red means blocked and blue means a further action is required. Some limitations only become apparent during capture.

Open **Frame tree** from the Inspector or **Details**. Search by name or object type to keep matching nodes and their ancestors visible. Hidden children appear in gray. The Studio skips or marks protected branches. Hover over a row or select it to inspect the anchors. Live captures show readable **Blizzard anchors**, including targets, relative points and offsets. The pixel ruler connects measurable endpoints. Fixed examples show **Studio anchors**.

**Live updates** samples the selected dynamic source roughly once per second and rotates through other visible sources. Failed captures retain the previous preview. Automatic updates pause during combat, editing, capture and profile comparison.

### Comparing saved measurements

1. Choose **Save snapshot** to give the current measurement its own ID. Save another measurement, for example after moving the same frame.
2. Open **Compare saved profiles** or press **Ctrl+D**. Choose A and B. Select a row to highlight its bounds and inspect the deltas. The diagram uses the original preview pixel coordinates. Differences in resolution or scale can affect the result.
3. Blue shows the previous position of a changed region, amber its new position, green an addition and red a removal. **?** means missing pixel data. Adjust the tolerance with **− / +** or type a value and press Enter. Geometry changes count when the absolute change in X, Y, width or height exceeds the threshold. Asset changes always count. The same tolerance controls red outlines in the live comparison.

The diagram matches measured rectangles by region ID. Use `tools/compare_reference.py` for pixel-by-pixel screenshot comparisons.

## Inspector and library

Use **`/foreverui gamepad`** or **Action Bars → Variant → Gamepad · Full native view** to inspect all visible gamepad bars, button prompts and the page tracker as one element. Enable the gamepad UI in WoW and close the binding editor first. The command works out of combat and leaves your input settings unchanged. When only the gamepad bar is visible, **Full native view** also selects it. Use **Frame tree** to inspect individual bars and **Measure again** to refresh the preview.

Search by display name or Blizzard frame name. Use **All** to show filters for favorites, recent items, samples, native frames and the live HUD. Blizzard panels can depend on the character, game state or an addon loaded on demand.

- **Unchecked** means the Studio has not tried to capture this item yet. **Ready** means a preview is available.
- **Load preview** loads the relevant Blizzard module on demand. The Inspector adds an item to **Active elements** only after it can measure the preview. If a capture fails, the previous preview stays in place.
- **Layout only** shows a hidden or unpositioned frame. When screen coordinates are missing, the JSON field `sample.geometrySource` identifies the use of relative anchors (`anchors`) or child bounds (`children`). **Incomplete** indicates skipped content. Open **Details** to see omissions.
- **Open original** takes you to the game. Open the relevant window if needed, then select **Back to Studio** to retry automatically. Disabled entries are protected, have no readable content or require a different game state.

Click a region to measure it. Click an empty area to return to the whole element. Use **Solo** to isolate one selection and **Fit** to bring it inside the preview. Unlock its position before fitting. **Compare** measures a fixed example against the corresponding live frame. The Studio reports missing regions and differences in position and size.

Under **Action Bars**, choose **Action bar modules** to toggle the main bar, micro menu, bags, keyring, XP, gryphons, paging and additional bars. XP depends on whether the character can gain experience. Fixed XP examples remain available.

### BetterBlizzFrames

With both addons enabled, use `/foreverui bbf` to open the two BBF entries in the Inspector and select the player. You can also search for `bbf` or open the BBF entry from the regular PlayerFrame or TargetFrame variant menu.

Use `/foreverui bbf player` and `/foreverui bbf target` to inspect the visible frames. If the target frame is hidden, Studio starts with a Classic preview. **Variant** offers **Live** and up to 19 sample styles for the player and 18 for the target. Live captures readable parts of your current frame, including BBF children. The previews use sample data and local art. They work without a target and leave your BBF settings unchanged. The JSON export identifies each mode in `sample.mode`.

Append a style to select it directly, for example `/foreverui bbf player classicHD` or `/foreverui bbf target rareElite`. Available styles are `live`, `classic`, `classicHD`, `classicBig`, `classicHDLarge`, `elite`, `rare`, `rareElite`, `big`, `xl`, `noMana`, `noPortrait`, `noPortraitBig`, `pixel` and `mini`. Depending on your BBF version, `retail`, `retail-big`, `retail-no-mana`, `prepatch` and `symmetric` (player only) are also available.

### FlareUI

Enable FlareUI and Forever UI Studio and reload the UI. Use `/foreverui flare` or `/foreverui flareui` to open the Inspector with the player frame selected and the library filtered to FlareUI. You can also search for `flareui` or follow the **Variant** shortcut from any of the six standard cards.

| Command | Result |
|---|---|
| `/foreverui flare player current` | Preview the player with your current settings |
| `/foreverui flare target modern` | Preview the Modern target frame, even without a target |
| `/foreverui flare party` | Inspect your party or preview a sample group while solo |
| `/foreverui flare actions live` | Inspect the first visible FlareUI action bar |
| `/foreverui flare xp preview` | Preview the XP bar with sample values |
| `/foreverui flare nameplates cast` | Preview a casting nameplate |

For `player`, `target`, `focus`, `pet`, `targettarget` and `focustarget`, choose `flareui`, `forever`, `modern`, `current` or `live`. Other entries include `raid`, `boss`, `castbar`, `health`, `minimap`, `tracker`, `bags`, `loot`, `chat`, `meter` and `tooltip`.

If you omit the style, Studio prefers a visible, readable **Live · FlareUI** frame. **Preview** uses FlareUI's own local sample functions. Use **Measure again** to refresh the copy after changes. Studio leaves your FlareUI profile untouched. Some extra bars are live-only and depend on FlareUI creating them in game.

## Capture and export

Use native resolution or simulate 1080p, 1440p or 4K. The simulation changes the measurement space. Screenshots still use the actual game window. By default Studio screenshots hide canvas text and cover the background. Print Screen alone does not activate this protection. Confirm unmasked measurements separately when prompted. **B/W alpha pair** captures the same selection over black and white backgrounds. Wait for active cooldowns to finish and fit the selection first.

**Copy JSON** opens the selected profile. Press Ctrl+A and Ctrl+C to copy it. **Save to DB** stores a profile in `ForeverUIStudioDB`. **Export all variants** processes the built-in reference variants. The client writes SavedVariables to disk on logout or `/reload`.

Profiles use the top-left origin with X increasing right and Y increasing down. Pixel bounds exclude the right and bottom edges. For simulated views use `captureRange` and `captureViewport` to locate the physical screenshot pixels. Existing profiles keep their IDs. New custom profiles distinguish paths such as `HUD.Test` and `HUD_Test`.

The source repository includes Python 3 tools to extract SavedVariables and measure screenshots. The examples keep inputs and output together in a private folder `../FUI-private/` outside this checkout. Use the profile from `--alpha-pairs-dir` for the latest B/W capture of each profile ID. It retains the scale at capture time even if you save a different scale later.

```sh
python3 tools/extract_savedvariables.py ../FUI-private/ForeverUIStudio.lua --out ../FUI-private/profiles.json --split-dir ../FUI-private/out --alpha-pairs-dir ../FUI-private/pairs --designs-dir ../FUI-private/designs
python3 tools/alpha_contour.py --black ../FUI-private/black.png --white ../FUI-private/white.png --profile ../FUI-private/pairs/player.full.json --out ../FUI-private/contour.json
```

The extractor preserves existing files. When names collide, it adds matching suffixes such as `-2` to related JSON and Lua files. Choose a new filename for `--out` and preferably use empty output folders for each run.

## Design mode

- Add a whole element or an individual part. **Detach part** separates a region while retaining its size and masks. The layer list also lets you hide, reorder and group elements.
- Connect one of nine anchors to the canvas, a layer or a part. X increases right and Y increases up. The Studio rejects circular connections. **Disconnect** preserves the current position.
- Use **Snap** for edges, centers and region anchors. The grid supports 4, 8 or 16 UI units. Up to 40 edits remain available in session history.
- Undo and redo reuse existing previews. If a deleted layer's source is unavailable, the Studio restores a placeholder at the recorded size. Open the relevant game window and reload the draft to capture the layer again.
- **Save**, **Save a copy**, **Load layout** and **Compare layouts** manage named layouts. **Load draft** restores the last nonempty draft. Save a selection as a component to insert its layers and internal connections elsewhere.
- **Design JSON** includes sources, anchors, groups, layers and measurements. **Import JSON** replaces the current layout only after validation succeeds. **Lua code** exports `ApplyForeverUIDesign(root, resolver)`. Supply your own private frames and regions using the resolver.

## Optional patch notes

With [AddonGazette](https://github.com/simonjacknine/addongazette) installed, open `/gazette` and select the star next to Forever UI Studio. Use `/gazette check ForeverUIStudio` to verify registration. Switching the client language refreshes retained translations and preserves read status.

## Verification

Run `python3 tools/run_tests.py` with Lua 5.1 installed. The tests simulate client behavior. Native screenshot comparisons and a live in-game load test remain open. See [source references](SOURCES.md) and [example profiles](examples/profiles.json).
