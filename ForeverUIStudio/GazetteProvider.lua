local addonName, S = ...

-- A missing API can mean that Gazette loads later. Only skip it if the
-- client explicitly reports that the addon is absent or disabled.
if _G.AddonGazette == nil and C_AddOns then
    if C_AddOns.DoesAddOnExist and not C_AddOns.DoesAddOnExist("AddonGazette") then return end
    if C_AddOns.GetAddOnEnableState and C_AddOns.GetAddOnEnableState("AddonGazette") == 0 then return end
end

local isGerman = (type(GetLocale) == "function" and GetLocale() == "deDE") or false

local releasesDe = {
    {
        id = 1,
        version = "0.1.0",
        date = "2026-12-11",
        headline = "Erstveröffentlichung · Inspektor, Soll/Ist-Abgleich & Design-Modus",
        markdown = [=[### Neu
- **Isolierte Referenz-Vorschau:** Vermesse **PlayerFrame**, **TargetFrame**, **Minimap**, **Quest Tracker**, **Action Bars** und **XP-Leiste** mit festen Beispieldaten oder als **Nativen Gesamtzustand** außerhalb des Kampfes.
- **Design-Modus (/foreverui design):** Stelle beliebige UI-Elemente und einzelne **Sub-Elemente** (inkl. zugehöriger Masken) frei zusammen, kopple Sub-Elemente ab und verbinde sie über alle 9 Ankerpunkte mit dem Canvas, anderen Elementen oder deren Sub-Elementen – inkl. Raster-Snap, Zyklusprüfung, **Design JSON**-, **Lua-Code**-Export und **JSON-Import**.
- **Direkter Canvas- & Frame-Inspektor:** Wähle Teilregionen direkt per Hover & Klick im Canvas oder untersuche beliebige Frames per **/foreverui inspect <Name>**, Vorlagen oder Live-Maus-Picker.
- **Soll/Ist-Abgleich:** Vergleiche feste Referenzvarianten live gegen den nativen HUD-Stand inklusive gestrichelter Vergleichskontur, UI-/Pixel-Deltas und JSON-Ausgabe.
- **Aufnahme, Speicher & Export:** Saubere Einzel-Screenshots, automatische **Schwarz/Weiß-Alpha-Paare**, persistente Einstellungen & Profile in **ForeverUIStudioDB** sowie Sammel-Export aller Varianten.

### Bedienung
- Öffne das Studio mit **/foreverui** (oder direkt im Baukasten mit **/foreverui design**).
- Die scrollbare Seitenleiste gliedert alle Werkzeuge in fünf logische Arbeitsabschnitte.]=],
        lines = {
            "Neu",
            "Isolierte Referenz-Vorschau fuer PlayerFrame, TargetFrame, Minimap, Quest Tracker, Action Bars und XP-Leiste inkl. Nativem Gesamtzustand.",
            "Design-Modus (/foreverui design): UI-Elemente und einzelne Sub-Elemente frei zusammensetzen, auskoppeln, ueber 9 Ankerpunkte verbinden sowie als JSON oder Lua exportieren und wieder importieren.",
            "Direkter Canvas-Inspektor (Hover/Klick), freier Frame-Inspektor (/foreverui inspect <Name>), Vorlagen und Live-Maus-Picker.",
            "Soll/Ist-Abgleich zwischen Referenz und nativem HUD-Stand mit Vergleichskontur und Delta-Ausgabe im JSON.",
            "Saubere Einzel-Screenshots, Schwarz/Weiss-Alpha-Paare, SavedVariables-Speicher (ForeverUIStudioDB) und Sammel-Export aller Varianten.",
            "Bedienung",
            "Starte das Studio mit /foreverui oder direkt im Design-Modus mit /foreverui design.",
        },
    },
}

local releasesEn = {
    {
        id = 1,
        version = "0.1.0",
        date = "2026-12-11",
        headline = "Initial release · Inspector, Reference Diff & Design Mode",
        markdown = [=[### Added
- **Isolated reference preview:** Inspect **PlayerFrame**, **TargetFrame**, **Minimap**, **Quest Tracker**, **Action Bars**, and **XP Bar** with deterministic sample states or as a live **Native Snapshot** outside combat.
- **Design Mode (/foreverui design):** Compose full UI elements and standalone **sub-elements** (preserving attached masks), detach sub-elements, and anchor them to the canvas, other elements, or other elements' sub-elements with grid snap, cycle protection, **Design JSON** & **Lua code** export, and **JSON import**.
- **Direct canvas & frame inspector:** Hover and click regions directly on the canvas, or inspect arbitrary frames via **/foreverui inspect <Name>**, presets, or the live mouse picker.
- **Reference vs. live diff:** Compare fixed references against the native HUD with a dashed comparison outline, UI/pixel deltas, and embedded JSON diff output.
- **Capture, storage & export:** Clean single screenshots, automated **black/white alpha pairs**, persistent settings and layouts in **ForeverUIStudioDB**, and batch export for all variants.

### Usage
- Open the studio with **/foreverui** or jump straight into the composer with **/foreverui design**.]=],
        lines = {
            "Added",
            "Isolated reference preview for PlayerFrame, TargetFrame, Minimap, Quest Tracker, Action Bars, and XP Bar plus live Native Snapshots.",
            "Design Mode (/foreverui design): compose UI elements and standalone sub-elements, detach sub-elements, connect via 9 anchor points, and export/import Design JSON or Lua code.",
            "Direct canvas hover/click inspector, arbitrary frame inspector (/foreverui inspect <Name>), presets, and live mouse picker.",
            "Reference vs. live native HUD comparison with dashed overlay and JSON delta summary.",
            "Clean screenshots, black/white alpha pairs, SavedVariables storage (ForeverUIStudioDB), and batch export for all variants.",
            "Usage",
            "Open the studio with /foreverui or open Design Mode directly with /foreverui design.",
        },
    },
}

local releases = isGerman and releasesDe or releasesEn

local function addStudioUpdate(id, version, headline, lines, changes)
    if changes then
        lines = {}
        for i, entry in ipairs(changes) do lines[i] = entry.text end
    end
    releases[#releases + 1] = {
        id = id,
        version = version,
        date = "2026-12-12",
        headline = headline,
        changes = changes,
        lines = lines,
        markdown = "- " .. table.concat(lines, "\n- "),
    }
end
addStudioUpdate(2, "0.2.0", isGerman and "Frame-Katalog und modulare Action Bars"
    or "Frame catalog and modular action bars", isGerman and {
    "Durchsuche native Blizzard-Frames mit Quelldateien und öffne das Original direkt im Spiel.",
    "Zeige mehrere Elemente gleichzeitig und stelle die Action Bar aus einzelnen Modulen zusammen.",
    "Simuliere 1080p, 1440p und 4K. Der Inspektor, Design-Modus und JSON-Export bleiben verfügbar.",
} or {
    "Browse native Blizzard frames and their source files, and open the original in-game.",
    "Preview multiple elements together and configure the action bar from individual modules.",
    "Simulate 1080p, 1440p and 4K. The inspector, Design Mode and JSON export remain available.",
})

-- Keep both translations and the legacy markdown/lines in sync. The queue
-- is populated before we can know which formats the receiver supports.
local function change(kind, de, en)
    return {type = kind, text = isGerman and de or en}
end

local englishNotes = {
    "F8 hides the Studio UI. Esc or the translucent button brings it back.",
    "58 variants, HUD filters, solo preview and screen coordinates for alpha pairs.",
    "New portrait and target states, corrected quest anchors and stacked reputation and XP bars.",
    "Design Mode preserves masks and action bar modules. The catalog shows the latest capture status.",
    "Ctrl+Z and Ctrl+Y, groups, components and transactional layout import.",
}
local changes = {
    change("new", "F8 blendet die Studio-GUI aus. Esc oder der halbtransparente Button holt sie zurück.", englishNotes[1]),
    change("improved", "58 Varianten, HUD-Filter, Solo-Ansicht und physische Messwerte für Alpha-Paare.", englishNotes[2]),
    change("improved", "Neue Porträt- und Zielzustände, korrigierte Questanker und gestapelte Ruf- und XP-Leisten.", englishNotes[3]),
    change("fixed", "Der Designer erhält Masken und die Modulwahl. Der Katalog zeigt die letzte Erfassung an.", englishNotes[4]),
    change("new", "Strg+Z und Strg+Y, Gruppen, Komponenten und geschützter Layout-Import.", englishNotes[5]),
}
addStudioUpdate(3, "1.0.0", isGerman and "Arbeitsfläche, Layout-Verlauf und neue Forever-Varianten"
    or "Workspace, layout history and new Forever variants", nil, changes)
local update = {
    change("new", "Inspektor, Design-Modus und Katalog sind auf Deutsch und Englisch verfügbar.",
        "The inspector, design workspace and frame catalog are available in English and German."),
    change("improved", "Deutsche Clients verwenden Deutsch. Bei allen anderen Spielsprachen sind Studio und Versionshinweise auf Englisch.",
        "The Studio and patch notes default to English unless your WoW client is set to German."),
    change("new", "Mit /foreverui here oder /foreverui hier untersuchst du den Frame unter dem Mauszeiger.",
        "Use /foreverui here or /foreverui hier to inspect the frame under the cursor."),
}
-- Include the English recap with the new entry. Keep the archived ID 3 intact.
for i, entry in ipairs(changes) do
    update[#update + 1] = {type = entry.type, text = "1.0.0 · " .. englishNotes[i]}
end
addStudioUpdate(4, "1.0.1", isGerman and "Sprachauswahl und englischer Rückblick auf 1.0.0"
    or "English and German localization and 1.0.0 highlights", nil, update)
local installed = releases[#releases]

local provider = {
    schemaVersion = 1,
    currentReleaseId = installed.id,
    currentVersion = installed.version,
    profile = {
        title = "Forever UI Studio",
        category = "interface",
        author = "SimonJackNine",
        locale = isGerman and "deDE" or "enUS",
        refreshLocale = true,
        description = isGerman
            and "Isolierte UI-Referenzen, Pixelvermessung, Soll/Ist-Abgleich und Design-Modus für WoW Forever."
            or "Isolated UI references, pixel rulers, live HUD diffing, and Design Mode composer for WoW Forever.",
    },
    getReleases = function(afterReleaseId)
        local result = {}
        for _, release in ipairs(releases) do
            if release.id <= installed.id
                and (afterReleaseId == nil or release.id > afterReleaseId) then
                result[#result + 1] = release
            end
        end
        return result
    end,
}

local function register(targetName)
    local name = targetName or addonName or "ForeverUIStudio"
    local receiver = _G.AddonGazette
    if receiver ~= nil then
        if type(receiver) ~= "table" or receiver.apiVersion ~= 1 or type(receiver.Register) ~= "function" then
            return false, "unsupported_api"
        end
        return receiver.Register(name, provider)
    end
    local pending = _G.AddonGazettePendingV1
    if pending == nil then
        pending = {}
        _G.AddonGazettePendingV1 = pending
    end
    if type(pending) ~= "table" then return false, "invalid_queue" end
    -- Gazette consumes positions 1–256, including queues with gaps.
    for i = 1, 256 do
        if pending[i] == nil then
            pending[i] = { name, provider }
            return true, "queued"
        end
    end
    return false, "queue_full"
end

if type(S) == "table" then
    S.gazette = {
        provider = provider,
        releases = releases,
        register = register,
    }
end

return register(addonName)
