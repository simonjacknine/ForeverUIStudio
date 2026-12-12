# Forever UI Studio 1.0.2

[Deutsch](README.md) · [Patch notes](CHANGELOG.md)

Forever UI Studio is a standalone development addon for **WoW Forever 1.60.1**. Inspect live frames, try fixed example states, build layouts and export measurements for Skycoat.

## Getting started

1. Download [ForeverUIStudio-1.0.2.zip](https://github.com/simonjacknine/ForeverUIStudio/releases/download/v1.0.2/ForeverUIStudio-1.0.2.zip). Extract it into the Forever installation's `Interface/AddOns` folder. Check that the manifest is at `Interface/AddOns/ForeverUIStudio/ForeverUIStudio.toc`.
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

## Inspector and library

Search by display name or Blizzard frame name. Use **All** to show filters for favorites, recent items, samples, native frames and the live HUD. Blizzard panels can depend on the character, game state or an addon loaded on demand.

- **Unchecked** means the Studio has not tried to capture this item yet. **Ready** means a preview is available.
- **Load preview** loads the relevant Blizzard module on demand. The Inspector adds an item to **Active elements** only after it can measure the preview. If a capture fails, the previous preview stays in place.
- **Layout only** shows a hidden or unpositioned frame. When screen coordinates are missing, the JSON field `sample.geometrySource` identifies the use of relative anchors (`anchors`) or child bounds (`children`). **Incomplete** indicates skipped content. Open **Details** to see omissions.
- **Open original** takes you to the game. Open the relevant window if needed, then select **Back to Studio** to retry automatically. Disabled entries are protected, have no readable content or require a different game state.

Click a region to measure it. Click an empty area to return to the whole element. Use **Solo** to isolate one selection and **Fit** to bring it inside the preview. Unlock its position before fitting. **Compare** measures a fixed example against the corresponding live frame. The Studio reports missing regions and differences in position and size.

Under **Action Bars**, choose **Action bar modules** to toggle the main bar, micro menu, bags, keyring, XP, gryphons, paging and additional bars. XP depends on whether the character can gain experience. Fixed XP examples remain available.

## Capture and export

Use native resolution or simulate 1080p, 1440p or 4K. The simulation changes the measurement space. Screenshots still use the actual game window. **B/W alpha pair** captures the same selection over black and white backgrounds. Wait for active cooldowns to finish and fit the selection first.

**Copy JSON** opens the selected profile. Press Ctrl+A and Ctrl+C to copy it. **Save to DB** stores a profile in `ForeverUIStudioDB`. **Export all variants** processes the built-in reference variants. The client writes SavedVariables to disk on logout or `/reload`.

Profiles use the top-left origin with X increasing right and Y increasing down. Pixel bounds exclude the right and bottom edges. For simulated views use `captureRange` and `captureViewport` to locate the physical screenshot pixels. Profile IDs, field names and schema 1 reference labels retain their original format for compatibility.

## Design mode

- Add a whole element or an individual part. **Detach part** separates a region while retaining its size and masks. The layer list also lets you hide, reorder and group elements.
- Connect one of nine anchors to the canvas, a layer or a part. X increases right and Y increases up. The Studio rejects circular connections. **Disconnect** preserves the current position.
- Use **Snap** for edges, centers and region anchors. The grid supports 4, 8 or 16 UI units. Up to 40 edits remain available in session history.
- **Save**, **Save a copy**, **Load layout** and **Compare layouts** manage named layouts. **Load draft** restores the last nonempty draft. Save a selection as a component to insert its layers and internal connections elsewhere.
- **Design JSON** includes sources, anchors, groups, layers and measurements. **Import JSON** replaces the current layout only after validation succeeds. **Lua code** exports `ApplyForeverUIDesign(root, resolver)`. Supply your own private frames and regions using the resolver.

## Optional patch notes

With [AddonGazette](https://github.com/simonjacknine/addongazette) installed, open `/gazette` and select the star next to Forever UI Studio. Use `/gazette check ForeverUIStudio` to verify registration. Switching the client language refreshes retained translations and preserves read status.

## Verification

Run `python3 tools/run_tests.py` with Lua 5.1 installed. The tests simulate client behavior. Native screenshot comparisons and a live in-game load test remain open. See [source references](SOURCES.md) and [example profiles](examples/profiles.json).
