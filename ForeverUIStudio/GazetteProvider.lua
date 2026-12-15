local addonName, S = ...

-- A missing API can mean that Gazette loads later. Only skip it if the
-- client explicitly reports that the addon is absent or disabled.
if _G.AddonGazette == nil and C_AddOns then
    if C_AddOns.DoesAddOnExist and not C_AddOns.DoesAddOnExist("AddonGazette") then return end
    if C_AddOns.GetAddOnEnableState and C_AddOns.GetAddOnEnableState("AddonGazette") == 0 then return end
end

-- The generated data selects English when the locale is unavailable.
local GetLocale = GetLocale or function() return "enUS" end

-- BEGIN GENERATED GAZETTE DATA
local language = GetLocale()
local profile, releases
if language == "deDE" then
    profile = {
        ["author"] = "SimonJackNine",
        ["category"] = "interface",
        ["description"] = "Isolierte UI-Referenzen, Pixelvermessung, Soll/Ist-Abgleich und Design-Modus für WoW Forever.",
        ["locale"] = "deDE",
        ["refreshLocale"] = true,
        ["title"] = "Forever UI Studio",
    }
    releases = {
        {
            ["date"] = "2026-12-11",
            ["headline"] = "Erstveröffentlichung · Inspektor, Soll/Ist-Abgleich & Design-Modus",
            ["id"] = 1,
            ["locale"] = "deDE",
            ["markdown"] = "### Neu\n- **Isolierte Referenz-Vorschau:** Vermesse **PlayerFrame**, **TargetFrame**, **Minimap**, **Quest Tracker**, **Action Bars** und **XP-Leiste** mit festen Beispieldaten oder als **Nativen Gesamtzustand** außerhalb des Kampfes.\n- **Design-Modus (/foreverui design):** Stelle beliebige UI-Elemente und einzelne **Sub-Elemente** (inkl. zugehöriger Masken) frei zusammen, kopple Sub-Elemente ab und verbinde sie über alle 9 Ankerpunkte mit dem Canvas, anderen Elementen oder deren Sub-Elementen – inkl. Raster-Snap, Zyklusprüfung, **Design JSON**-, **Lua-Code**-Export und **JSON-Import**.\n- **Direkter Canvas- & Frame-Inspektor:** Wähle Teilregionen direkt per Hover & Klick im Canvas oder untersuche beliebige Frames per **/foreverui inspect <Name>**, Vorlagen oder Live-Maus-Picker.\n- **Soll/Ist-Abgleich:** Vergleiche feste Referenzvarianten live gegen den nativen HUD-Stand inklusive gestrichelter Vergleichskontur, UI-/Pixel-Deltas und JSON-Ausgabe.\n- **Aufnahme, Speicher & Export:** Saubere Einzel-Screenshots, automatische **Schwarz/Weiß-Alpha-Paare**, persistente Einstellungen & Profile in **ForeverUIStudioDB** sowie Sammel-Export aller Varianten.\n\n### Bedienung\n- Öffne das Studio mit **/foreverui** (oder direkt im Baukasten mit **/foreverui design**).\n- Die scrollbare Seitenleiste gliedert alle Werkzeuge in fünf logische Arbeitsabschnitte.",
            ["version"] = "0.1.0",
        },
        {
            ["date"] = "2026-12-12",
            ["headline"] = "Frame-Katalog und modulare Action Bars",
            ["id"] = 2,
            ["locale"] = "deDE",
            ["markdown"] = "- Durchsuche native Blizzard-Frames mit Quelldateien und öffne das Original direkt im Spiel.\n- Zeige mehrere Elemente gleichzeitig und stelle die Action Bar aus einzelnen Modulen zusammen.\n- Simuliere 1080p, 1440p und 4K. Der Inspektor, Design-Modus und JSON-Export bleiben verfügbar.",
            ["version"] = "0.2.0",
        },
        {
            ["changes"] = {
                {
                    ["text"] = "F8 blendet die Studio-GUI aus. Esc oder der halbtransparente Button holt sie zurück.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "58 Varianten, HUD-Filter, Solo-Ansicht und physische Messwerte für Alpha-Paare.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "Neue Porträt- und Zielzustände, korrigierte Questanker und gestapelte Ruf- und XP-Leisten.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "Der Designer erhält Masken und die Modulwahl. Der Katalog zeigt die letzte Erfassung an.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Strg+Z und Strg+Y, Gruppen, Komponenten und geschützter Layout-Import.",
                    ["type"] = "new",
                },
            },
            ["date"] = "2026-12-12",
            ["headline"] = "Arbeitsfläche, Layout-Verlauf und neue Forever-Varianten",
            ["id"] = 3,
            ["locale"] = "deDE",
            ["version"] = "1.0.0",
        },
        {
            ["changes"] = {
                {
                    ["text"] = "Inspektor, Design-Modus und Katalog sind auf Deutsch und Englisch verfügbar.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Deutsche Clients verwenden Deutsch. Bei allen anderen Spielsprachen sind Studio und Versionshinweise auf Englisch.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "Mit /foreverui here oder /foreverui hier untersuchst du den Frame unter dem Mauszeiger.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "1.0.0 · F8 hides the Studio UI. Esc or the translucent button brings it back.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "1.0.0 · 58 variants, HUD filters, solo preview and screen coordinates for alpha pairs.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "1.0.0 · New portrait and target states, corrected quest anchors and stacked reputation and XP bars.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "1.0.0 · Design Mode preserves masks and action bar modules. The catalog shows the latest capture status.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "1.0.0 · Ctrl+Z and Ctrl+Y, groups, components and transactional layout import.",
                    ["type"] = "new",
                },
            },
            ["date"] = "2026-12-12",
            ["headline"] = "Sprachauswahl und englischer Rückblick auf 1.0.0",
            ["id"] = 4,
            ["locale"] = "deDE",
            ["version"] = "1.0.1",
        },
        {
            ["changes"] = {
                {
                    ["text"] = "Nach dem Anmelden oder /reload öffnet sich zuerst der Inspektor. Mit /foreverui design startest du direkt im Design-Modus.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "Der Inspektor prüft die Vorschau, bevor er ein Element in die aktive Liste aufnimmt. Schlägt die Erfassung fehl, bleiben die bisherige Vorschau und ihre Messwerte erhalten.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "Mit „Vorschau laden“ lädst du das Blizzard-Modul bei Bedarf. Braucht ein Fenster aktuelle Spieldaten, wähle „Original öffnen“, rufe den passenden Inhalt auf und klicke für einen neuen Versuch auf „Zurück ins Studio“.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "Der Inspektor kann Fenster wie „Berufe“ bereits anzeigen, bevor WoW sie positioniert. Er nutzt dafür die Originalgrößen, Anker und Teilflächen.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Die Katalogsuche erkennt deutsche Umlaute korrekt. Kurze Suchbegriffe treffen nicht mehr über den gemeinsamen Präfix Blizzard_ auf jedes Modul zu.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Beschriftungen und einfache Markierungen ersetzen Symbole, die auf einigen Schaltflächen als leere Kästchen erschienen.",
                    ["type"] = "fixed",
                },
            },
            ["date"] = "2026-12-12",
            ["id"] = 5,
            ["version"] = "1.0.2",
        },
        {
            ["changes"] = {
                {
                    ["text"] = "Der Frame-Baum zeigt Unterelemente und Blizzard-Anker. Die Suche im Baum behält die übergeordneten Frames im Blick. Live-Updates aktualisieren dynamische Inhalte.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Die Bibliothek zeigt beim Suchen eine Vorschau und filtert nach Verfügbarkeit. Statusfarben unterscheiden verfügbare, unvollständige und gesperrte Inhalte.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Speichere Momentaufnahmen desselben Frames und vergleiche zwei Profile anhand ihrer Regions-IDs. Die farbige Ansicht zeigt Änderungen, neue und entfernte Regionen mit einstellbarer Pixeltoleranz.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Passe die Breite beider Seitenleisten an, klappe Werkzeuggruppen ein oder aktiviere den Kompaktmodus. Zoome mit dem Mausrad, verschiebe die Ansicht mit der rechten oder mittleren Maustaste und füge bewegliche Hilfslinien hinzu.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Über „Kürzel“ in der Fußzeile änderst du die Studio-Tastenkombinationen. Strg+F öffnet die Suche, Strg+D den Profilvergleich und Strg+0 setzt die Ansicht zurück.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Beim Bearbeiten einer Ebene bleibt der eingegebene Layoutname auch ohne Enter erhalten. Freie Frame-Pfade wie HUD.Test und HUD_Test erhalten getrennte Profile.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Nach einem Kampf oder einer fehlgeschlagenen Suche bleibt die letzte erfolgreiche Vorschau erhalten. Der Inspektor verwendet Arbeitskopien wieder und erkennt, wenn das Spiel einen dynamischen Frame ersetzt.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Rückgängig und Wiederholen verwenden vorhandene Ebenen weiter. Fehlt die Quelle einer gelöschten Ebene, bewahrt ein Platzhalter ihre Größe und Verbindungen.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Ungültige JSON-Zahlen und falsche Datentypen ersetzen das aktuelle Layout nicht mehr. Der Import prüft die Verbindungen und positioniert anschließend alle Ebenen in einem Durchlauf.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Rundungsfehler an ganzzahligen Pixelgrenzen erzeugen keine zusätzlichen Pixel mehr. Fehlen einzelne Platzangaben, verwendet die Hauptaktionsleiste die angezeigte Seite.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Der Offline-Export schützt vorhandene Dateien und vergibt bei Namenskonflikten eindeutige Dateinamen. Mit --alpha-pairs-dir erhältst du die Messwerte zu den Schwarz-Weiß-Aufnahmen.",
                    ["type"] = "fixed",
                },
            },
            ["date"] = "2026-12-14",
            ["id"] = 6,
            ["version"] = "1.1.0",
        },
        {
            ["changes"] = {
                {
                    ["text"] = "Suche mit deutschen oder englischen Begriffen und durchsuche die Treffer hierarchisch. Die Ladehilfe erklärt, welches Spielfenster du öffnen musst und wie du zum ausgewählten Unterelement zurückkehrst.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Mit Messfläche fixieren bleiben Messpunkte beim Ein- und Ausblenden der Seitenleisten an ihrer Position.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Übernimm ein Element, eine ausgewählte Teilregion oder alle sichtbaren Elemente vom Inspektor in den Designer. Die gesamte Übernahme lässt sich in einem Schritt rückgängig machen.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Speichere beide Arbeitsbereiche als benanntes Projekt. Beim Laden erhältst du Layout, Auswahl, Kamera, Hilfslinien und Ansichtseinstellungen zurück. Du kannst zum vorherigen Arbeitsstand zurückkehren.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Der Designer prüft Layouts automatisch bei 1080p, 1440p und 4K. Ein Klick auf eine Warnung wählt die betroffene Ebene aus. Markiere Schutzflächen, um unerwünschte Überlappungen zu erkennen.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Starte den Skycode-Referenzassistenten manuell mit /foreverui skycode. Er nimmt vier Bilder auf und exportiert die zugehörigen Messwerte als JSON. Mit tools/skycode_bundle.py aus dem Repository führst du die Dateien offline zusammen.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Der Inspektor zeigt Grün erst nach erfolgreicher Messung. Scheitert die nächste Erfassung, kennzeichnet er die letzten erfolgreichen Messwerte in der Vorschau, in gespeicherten Momentaufnahmen und im JSON-Export als Veraltet.",
                    ["type"] = "fixed",
                },
            },
            ["date"] = "2026-12-15",
            ["id"] = 7,
            ["version"] = "1.2.0",
        },
    }
else
    profile = {
        ["author"] = "SimonJackNine",
        ["category"] = "interface",
        ["description"] = "Isolated UI references, pixel rulers, live HUD diffing, and Design Mode composer for WoW Forever.",
        ["locale"] = "enUS",
        ["refreshLocale"] = true,
        ["title"] = "Forever UI Studio",
    }
    releases = {
        {
            ["date"] = "2026-12-11",
            ["headline"] = "Initial release · Inspector, Reference Diff & Design Mode",
            ["id"] = 1,
            ["locale"] = "enUS",
            ["markdown"] = "### Added\n- **Isolated reference preview:** Inspect **PlayerFrame**, **TargetFrame**, **Minimap**, **Quest Tracker**, **Action Bars**, and **XP Bar** with deterministic sample states or as a live **Native Snapshot** outside combat.\n- **Design Mode (/foreverui design):** Compose full UI elements and standalone **sub-elements** (preserving attached masks), detach sub-elements, and anchor them to the canvas, other elements, or other elements' sub-elements with grid snap, cycle protection, **Design JSON** & **Lua code** export, and **JSON import**.\n- **Direct canvas & frame inspector:** Hover and click regions directly on the canvas, or inspect arbitrary frames via **/foreverui inspect <Name>**, presets, or the live mouse picker.\n- **Reference vs. live diff:** Compare fixed references against the native HUD with a dashed comparison outline, UI/pixel deltas, and embedded JSON diff output.\n- **Capture, storage & export:** Clean single screenshots, automated **black/white alpha pairs**, persistent settings and layouts in **ForeverUIStudioDB**, and batch export for all variants.\n\n### Usage\n- Open the studio with **/foreverui** or jump straight into the composer with **/foreverui design**.",
            ["version"] = "0.1.0",
        },
        {
            ["date"] = "2026-12-12",
            ["headline"] = "Frame catalog and modular action bars",
            ["id"] = 2,
            ["locale"] = "enUS",
            ["markdown"] = "- Browse native Blizzard frames and their source files, and open the original in-game.\n- Preview multiple elements together and configure the action bar from individual modules.\n- Simulate 1080p, 1440p and 4K. The inspector, Design Mode and JSON export remain available.",
            ["version"] = "0.2.0",
        },
        {
            ["changes"] = {
                {
                    ["text"] = "F8 hides the Studio UI. Esc or the translucent button brings it back.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "58 variants, HUD filters, solo preview and screen coordinates for alpha pairs.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "New portrait and target states, corrected quest anchors and stacked reputation and XP bars.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "Design Mode preserves masks and action bar modules. The catalog shows the latest capture status.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Ctrl+Z and Ctrl+Y, groups, components and transactional layout import.",
                    ["type"] = "new",
                },
            },
            ["date"] = "2026-12-12",
            ["headline"] = "Workspace, layout history and new Forever variants",
            ["id"] = 3,
            ["locale"] = "enUS",
            ["version"] = "1.0.0",
        },
        {
            ["changes"] = {
                {
                    ["text"] = "The inspector, design workspace and frame catalog are available in English and German.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "The Studio and patch notes default to English unless your WoW client is set to German.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "Use /foreverui here or /foreverui hier to inspect the frame under the cursor.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "1.0.0 · F8 hides the Studio UI. Esc or the translucent button brings it back.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "1.0.0 · 58 variants, HUD filters, solo preview and screen coordinates for alpha pairs.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "1.0.0 · New portrait and target states, corrected quest anchors and stacked reputation and XP bars.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "1.0.0 · Design Mode preserves masks and action bar modules. The catalog shows the latest capture status.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "1.0.0 · Ctrl+Z and Ctrl+Y, groups, components and transactional layout import.",
                    ["type"] = "new",
                },
            },
            ["date"] = "2026-12-12",
            ["headline"] = "English and German localization and 1.0.0 highlights",
            ["id"] = 4,
            ["locale"] = "enUS",
            ["version"] = "1.0.1",
        },
        {
            ["changes"] = {
                {
                    ["text"] = "The Inspector opens first after login or /reload. Use /foreverui design to start in Design mode.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "The Inspector checks a preview before adding it to Active elements. If a capture fails, your previous preview and measurements stay available.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "Choose Load preview to load the Blizzard module on demand. If a panel needs live game data, choose Open original, display the relevant content and select Back to Studio to retry.",
                    ["type"] = "improved",
                },
                {
                    ["text"] = "The Inspector can now preview panels such as Professions before WoW positions them, using their original sizes, anchors and child regions.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Catalog searches handle German umlauts correctly. Short queries no longer match every module through the shared Blizzard_ prefix.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Text labels and simple markers replace symbols that appeared as empty squares on some controls.",
                    ["type"] = "fixed",
                },
            },
            ["date"] = "2026-12-12",
            ["id"] = 5,
            ["version"] = "1.0.2",
        },
        {
            ["changes"] = {
                {
                    ["text"] = "Inspect the frame tree, search its children and follow Blizzard anchor relationships. Live updates refresh dynamic frames while you work.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Preview search results and filter the library by availability. Status colors distinguish available, incomplete and blocked content.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Save separate snapshots of the same frame and compare two profiles by region ID. The color overlay shows geometry changes, additions and removals with adjustable pixel tolerance.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Resize both sidebars, collapse tool groups or enable compact mode. Zoom with the wheel, pan with a right or middle drag and add movable guides from View.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Change Studio shortcuts in the footer. Ctrl+F focuses search, Ctrl+D compares profiles and Ctrl+0 resets the view.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Editing a layer preserves the layout name you typed, even before you press Enter. Custom frame paths such as HUD.Test and HUD_Test now save to separate profiles.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "The Inspector retains the last successful preview after combat or a failed lookup. It reuses working copies and checks whether the game has replaced a dynamic frame.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Undo and redo reuse existing layers. If a deleted layer's source is missing, a placeholder preserves its size and connections.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Invalid JSON numbers and incorrectly typed settings no longer replace the current layout. The importer positions all layers in one pass after checking their connections.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "Pixel bounds tolerate floating-point rounding at integer edges. The main action bar uses the displayed page when individual buttons have no slot data.",
                    ["type"] = "fixed",
                },
                {
                    ["text"] = "The offline extractor preserves existing files and gives conflicting exports distinct names. Use --alpha-pairs-dir to extract measurements saved with B/W captures.",
                    ["type"] = "fixed",
                },
            },
            ["date"] = "2026-12-14",
            ["id"] = 6,
            ["version"] = "1.1.0",
        },
        {
            ["changes"] = {
                {
                    ["text"] = "Search with German or English terms and browse matching frames in a hierarchy. Guided loading explains which in-game window to open and how to return to the selected control.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Turn on Fixed canvas to keep measurements in place when you show or hide the sidebars.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Send one element, a selected region or all visible elements from the Inspector to the designer. Undo the whole transfer in one step.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Save both workspaces as a named project. Loading a project restores the layout, selection, camera, guides and view settings. You can return to the previous workspace.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "The designer checks layouts at 1080p, 1440p and 4K. Select a warning to locate the affected layer. Mark reserved areas to catch unwanted overlaps.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "Start the Skycode reference assistant manually with /foreverui skycode. It captures four images and exports the matching measurements as JSON. Use tools/skycode_bundle.py from the repository to combine the files offline.",
                    ["type"] = "new",
                },
                {
                    ["text"] = "The Inspector shows green only after a successful measurement. If the next capture fails, the last successful measurement is marked Stale in the preview, saved snapshots and JSON exports.",
                    ["type"] = "fixed",
                },
            },
            ["date"] = "2026-12-15",
            ["id"] = 7,
            ["version"] = "1.2.0",
        },
    }
end
-- END GENERATED GAZETTE DATA

-- The first release also shipped shorter summaries for text-only readers.
-- Gazette imports its Markdown, so keep these original fallbacks separately.
local firstReleaseLines = language == "deDE" and {
    "Neu",
    "Isolierte Referenz-Vorschau fuer PlayerFrame, TargetFrame, Minimap, Quest Tracker, Action Bars und XP-Leiste inkl. Nativem Gesamtzustand.",
    "Design-Modus (/foreverui design): UI-Elemente und einzelne Sub-Elemente frei zusammensetzen, auskoppeln, ueber 9 Ankerpunkte verbinden sowie als JSON oder Lua exportieren und wieder importieren.",
    "Direkter Canvas-Inspektor (Hover/Klick), freier Frame-Inspektor (/foreverui inspect <Name>), Vorlagen und Live-Maus-Picker.",
    "Soll/Ist-Abgleich zwischen Referenz und nativem HUD-Stand mit Vergleichskontur und Delta-Ausgabe im JSON.",
    "Saubere Einzel-Screenshots, Schwarz/Weiss-Alpha-Paare, SavedVariables-Speicher (ForeverUIStudioDB) und Sammel-Export aller Varianten.",
    "Bedienung",
    "Starte das Studio mit /foreverui oder direkt im Design-Modus mit /foreverui design.",
} or {
    "Added",
    "Isolated reference preview for PlayerFrame, TargetFrame, Minimap, Quest Tracker, Action Bars, and XP Bar plus live Native Snapshots.",
    "Design Mode (/foreverui design): compose UI elements and standalone sub-elements, detach sub-elements, connect via 9 anchor points, and export/import Design JSON or Lua code.",
    "Direct canvas hover/click inspector, arbitrary frame inspector (/foreverui inspect <Name>), presets, and live mouse picker.",
    "Reference vs. live native HUD comparison with dashed overlay and JSON delta summary.",
    "Clean screenshots, black/white alpha pairs, SavedVariables storage (ForeverUIStudioDB), and batch export for all variants.",
    "Usage",
    "Open the studio with /foreverui or open Design Mode directly with /foreverui design.",
}

local function addFallback(release)
    if release.id == 1 then release.lines = firstReleaseLines end
    if release.lines then return end
    local lines = {}
    if release.changes then
        for i, change in ipairs(release.changes) do lines[i] = change.text end
        release.markdown = "- " .. table.concat(lines, "\n- ")
    elseif release.markdown then
        for line in release.markdown:gmatch("[^\r\n]+") do
            lines[#lines + 1] = line:gsub("^%- ", "")
        end
    end
    release.lines = lines
end

local installed = releases[#releases]

local provider = {
    schemaVersion = 1,
    currentReleaseId = installed.id,
    currentVersion = installed.version,
    profile = profile,
    getReleases = function(afterReleaseId)
        local result = {}
        for _, release in ipairs(releases) do
            if release.id <= installed.id
                and (afterReleaseId == nil or release.id > afterReleaseId) then
                addFallback(release)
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
