-- Offline Lua 5.1 unit tests for ForeverUIStudio core modules (Geometry, Export/JSON, Storage, Compare, Design).
local api = dofile("tests/client.lua")
function GetLocale() return "deDE" end
local S = {}
for _, file in ipairs({"Locale", "Geometry", "Export", "Scene", "Adapters", "NativeView", "Compare", "Storage", "Design"}) do
    assert(loadfile("ForeverUIStudio/" .. file .. ".lua"))("ForeverUIStudio", S)
end

local G = S.geometry
local passed = 0
local function test(name, fn)
    local ok, err = pcall(fn)
    if not ok then
        error("Unit-Test fehlgeschlagen [" .. name .. "]: " .. tostring(err), 0)
    end
    passed = passed + 1
end

local function near(a, b, eps)
    assert(math.abs(a - b) <= (eps or 1e-6), string.format("%s ~= %s", tostring(a), tostring(b)))
end

-- 1. Geometry tests
test("Geometry.number filters NaN, Inf, secret values, and non-numbers", function()
    assert(G.number(0) and G.number(-42.5) and G.number(1e6))
    assert(not G.number(0 / 0))
    assert(not G.number(1 / 0))
    assert(not G.number(-1 / 0))
    assert(not G.number("123"))
    assert(not G.number(nil))
    local prev = issecretvalue
    issecretvalue = function(v) return v == 999 end
    assert(not G.number(999))
    assert(G.number(100))
    issecretvalue = prev
end)

test("Geometry.rect handles nil, zero-size, negative scale, and scales into Y-down root space", function()
    assert(G.rect(nil) == nil)
    local zero = {GetRect = function() return 10, 20, 0, 10 end, GetEffectiveScale = function() return 1 end}
    assert(G.rect(zero) == nil)
    local negScale = {GetRect = function() return 10, 20, 50, 30 end, GetEffectiveScale = function() return 0 end}
    assert(G.rect(negScale) == nil)
    local box = {GetRect = function() return 10, 20, 100, 50 end, GetEffectiveScale = function() return 2 end}
    local r = G.rect(box)
    near(r.left, 20)
    near(r.right, 220)
    near(r.top, -140)
    near(r.bottom, -40)
end)

test("Geometry.map, union, cover, point, and calibrate", function()
    local a = {left = 10.2, top = 20.8, right = 30.1, bottom = 40.2}
    local b = {left = 5, top = 25, right = 35, bottom = 50}
    local u = G.union(a, b)
    near(u.left, 5)
    near(u.top, 20.8)
    near(u.right, 35)
    near(u.bottom, 50)
    assert(G.union(nil, b) == b)

    local c = G.cover(a)
    assert(c.left == 10 and c.top == 20 and c.right == 31 and c.bottom == 41)
    assert(c.width == 21 and c.height == 21)

    local m = G.map({left = 15, top = 30, right = 25, bottom = 50}, {left = 10, top = 20}, 2, 0.5)
    near(m.left, 10)
    near(m.right, 30)
    near(m.top, 5)
    near(m.bottom, 15)

    local p = G.point({left = 10, top = 20, right = 110, bottom = 70}, "CENTER")
    near(p.x, 60)
    near(p.y, 45)

    -- 1920x1080 with UIParent width=1365.3333, height=768 -> factor = 1080/768 = 1.40625
    local factor = G.calibrate(1920, 1080, {left = 0, top = -768, right = 1920 / (1080 / 768), bottom = 0})
    near(factor, 1080 / 768)
    -- Mismatched aspect ratio fails closed
    assert(G.calibrate(1920, 1080, {left = 0, top = -768, right = 1000, bottom = 0}) == nil)
end)

-- 2. Export / JSON serializer tests
test("Export.json escapes control chars, quotes, backslashes, and normalizes -0", function()
    assert(S.json(nil) == "null")
    assert(S.json(true) == "true")
    assert(S.json(false) == "false")
    assert(S.json(-0.0) == "0")
    assert(S.json('a"b\\c\nd\re\tf\1') == '"a\\"b\\\\c\\nd\\re\\tf\\u0001"')
end)

test("Export.json distinguishes empty arrays vs objects and sorts object keys deterministically", function()
    assert(S.json({}) == "{}")
    assert(S.json(S.array()) == "[]")
    assert(S.json({1, 2, 3}) == "[1,2,3]")
    assert(S.json({z = 1, a = 2, m = 3}) == '{"a":2,"m":3,"z":1}')
end)

test("Export.json rejects NaN, Inf, and unsupported types", function()
    assert(not pcall(S.json, 0 / 0))
    assert(not pcall(S.json, 1 / 0))
    assert(not pcall(S.json, function() end))
end)

-- 3. Storage tests
test("Storage initializes SavedVariables, preserves typed settings, saves/overwrites profiles, and bundles JSON", function()
    ForeverUIStudioDB = nil
    local defaults = {item = 1, variant = 1, scale = 1, measure = true, compare = false, hex = "2E3338", customFrame = ""}
    local loaded = S.storage.loadSettings(defaults)
    assert(loaded.item == 1 and loaded.hex == "2E3338" and loaded.measure == true)

    -- Type mismatch in saved DB falls back safely to defaults
    ForeverUIStudioDB.settings.scale = "invalid"
    ForeverUIStudioDB.settings.hex = "FF00FF"
    local reloaded = S.storage.loadSettings(defaults)
    assert(reloaded.scale == 1 and reloaded.hex == "FF00FF")

    S.storage.saveSettings({item = 2, variant = 3, scale = 1.5, measure = false, compare = true, hex = "00FF00", customFrame = "BuffFrame"})
    assert(ForeverUIStudioDB.settings.customFrame == nil)
    ForeverUIStudioDB.rememberInputs = true
    S.storage.saveSettings({item = 2, variant = 3, scale = 1.5, measure = false, compare = true, hex = "00FF00", customFrame = "BuffFrame"})
    assert(ForeverUIStudioDB.settings.customFrame == "BuffFrame" and ForeverUIStudioDB.settings.scale == 1.5)

    local p1 = {profileId = "b.profile", variant = "B", nativeFrame = "BFrame", verification = "Nicht verifiziert", widthUI = 100, heightUI = 50}
    local p2 = {profileId = "a.profile", variant = "A", nativeFrame = "AFrame", verification = "Nicht verifiziert", widthUI = 200, heightUI = 80}
    S.storage.saveProfile(p1)
    S.storage.saveProfile(p2)
    assert(S.storage.countProfiles() == 2)
    -- Overwriting existing profile does not duplicate count
    p2.widthUI = 210
    S.storage.saveProfile(p2)
    assert(S.storage.countProfiles() == 2)

    local bundle, count = S.storage.bundleJSON()
    assert(count == 2)
    local posA = bundle:find('"profileId":"a.profile"', 1, true)
    local posB = bundle:find('"profileId":"b.profile"', 1, true)
    assert(posA and posB and posA < posB, "bundleJSON muss deterministisch sortiert sein")

    local alphaRec = S.storage.recordAlphaPair(p1)
    assert(alphaRec.backgrounds[1] == "000000" and alphaRec.backgrounds[2] == "FFFFFF")
    assert(ForeverUIStudioDB.alphaPairs["b.profile"] == alphaRec)
end)

-- 4. Compare guard-clause & diff tests
test("Compare handles invalid states, native variants, combat pause, and exact reference vs native diff", function()
    assert(S.compare(nil, nil, nil).status == "Nicht verfügbar")

    local canvas = CreateFrame("Frame", nil, UIParent)
    canvas:SetSize(960, 620)
    canvas:SetPoint("CENTER")

    local playerItem = S.items[1]
    local fixedVariant = playerItem.variants[1]
    local nativeVariant = playerItem.variants[#playerItem.variants]

    -- Fixed variant reports unavailable when native root does not exist yet
    local fixedScene = S.newScene(canvas, playerItem, fixedVariant)
    fixedScene.root:Show()
    playerItem.build(fixedScene, fixedVariant)
    fixedScene:center()
    local fixedProf = S.profile(fixedScene, canvas)

    _G.PlayerFrame = nil
    local missingNative = S.compare(fixedScene, fixedProf, canvas)
    assert(missingNative.status == "Nicht verfügbar")

    -- Mount a mock native PlayerFrame
    local liveNative = S.newScene(UIParent, playerItem, fixedVariant)
    playerItem.build(liveNative, fixedVariant)
    for id, obj in pairs(liveNative.nodes) do obj.key = id end
    liveNative.nodes.portrait.key = "PlayerPortrait"
    _G.PlayerFrame = liveNative.root

    -- Native variant cannot compare against itself
    local nativeScene = S.newScene(canvas, playerItem, nativeVariant)
    nativeScene.root:Show()
    S.captureNative(nativeScene, nativeVariant)
    nativeScene:center()
    local nativeProf = S.profile(nativeScene, canvas)
    assert(S.compare(nativeScene, nativeProf, canvas).status == "Nicht verfügbar")
    nativeScene.root:Hide()

    api.combat = true
    local paused = S.compare(fixedScene, fixedProf, canvas)
    assert(paused.status == "Nicht verfügbar" and paused.reason:find("Kampf", 1, true))
    api.combat = false

    local diff = S.compare(fixedScene, fixedProf, canvas)
    assert(diff.status == "Abgeglichen")
    assert(diff.matchedCount >= 1)
    assert(diff.overlayPixelRange and diff.overlayPixelRange.width > 0)
    assert(type(diff.summary) == "string" and diff.summary:find("Soll/Ist:", 1, true))
    fixedScene.offsetX, fixedScene.offsetY = 118, 62
    fixedScene:center()
    liveNative.nodes.name.key = "HealthText"
    liveNative.nodes.health:GetStatusBarTexture().key = "health"
    local shifted = S.profile(fixedScene, canvas)
    local after = S.compare(fixedScene, shifted, canvas)
    assert(after.deltaLeftPx == 0 and after.deltaTopPx == 0)
    local match
    for _, pair in ipairs(after.matched) do
        if pair.referenceRegion == "health" then match = pair.nativeRegion end
    end
    assert(match and match:match("%.health$"), tostring(match))
    fixedScene.root:Hide()
end)

-- 5. Design Mode tests
test("Design adds whole elements and standalone sub-elements while keeping attached masks", function()
    local canvas = CreateFrame("Frame", nil, UIParent)
    canvas:SetSize(960, 620)
    canvas:SetPoint("CENTER")
    local stage = S.design.new(canvas)
    stage.root:Show()

    local subs = stage:listSubElements("player", "full")
    assert(#subs >= 5, "PlayerFrame muss mehrere Sub-Elemente melden")

    local playerNode = stage:addNode({itemId = "player", variantId = "full"})
    local hpNode = stage:addNode({itemId = "player", variantId = "full", subElement = "health"})
    assert(playerNode.frame and hpNode.frame)
    assert(hpNode.source.subElement == "health")
    -- Standalone health bar keeps its healthMask visible and hides unrelated parts like portrait.
    assert(hpNode.scene.nodes.health:IsShown())
    assert(hpNode.scene.nodes.healthMask:IsShown())
    assert(not hpNode.scene.nodes.portrait:IsShown())

    -- Extract mana sub-element from playerNode hides mana inside playerNode and links extracted mana to playerNode.
    local extracted = assert(stage:extractSubElement(playerNode.id, "mana", true))
    assert(extracted.source.subElement == "mana")
    assert(extracted.anchor.targetNode == playerNode.id)
    assert(not playerNode.scene.nodes.mana:IsShown())
end)

test("Design connects elements to sub-elements, blocks anchor cycles, and preserves position on unlink", function()
    local canvas = CreateFrame("Frame", nil, UIParent)
    canvas:SetSize(960, 620)
    canvas:SetPoint("CENTER")
    local stage = S.design.new(canvas)
    stage.root:Show()

    local a = stage:addNode({itemId = "player", variantId = "full"})
    local b = stage:addNode({itemId = "target", variantId = "elite", subElement = "elite"})
    local c = stage:addNode({itemId = "actions", variantId = "h6"})

    -- Connect b -> a.health and c -> b
    assert(stage:connect(b.id, "LEFT", a.id, "health", "RIGHT", 6, 0))
    assert(stage:connect(c.id, "TOP", b.id, nil, "BOTTOM", 0, -8))

    -- Cycle a -> c must be rejected cleanly (a -> c -> b -> a)
    local okCycle, reason = stage:connect(a.id, "CENTER", c.id, nil, "CENTER", 0, 0)
    assert(not okCycle and reason:find("Zyklische", 1, true))

    -- Topological order places a before b before c
    local order = stage:topologicalOrder()
    local pos = {}
    for i, n in ipairs(order) do pos[n.id] = i end
    assert(pos[a.id] < pos[b.id] and pos[b.id] < pos[c.id])

    -- Overlay data reports both links
    local odata = stage:overlayData()
    assert(odata and #odata.links == 2)

    -- Unlink b preserves its visual center position on screen
    local before = G.rect(b.frame)
    assert(stage:unlinkToCanvas(b.id))
    local after = G.rect(b.frame)
    near((before.left + before.right) / 2, (after.left + after.right) / 2, 0.5)
    near((before.top + before.bottom) / 2, (after.top + after.bottom) / 2, 0.5)

    -- Removing a safely re-anchors children and decrements node count
    assert(stage:remove(a.id))
    assert(#stage.nodes == 2)
end)

test("Design exports JSON and Lua, imports JSON round-trip, and persists in Storage", function()
    local canvas = CreateFrame("Frame", nil, UIParent)
    canvas:SetSize(960, 620)
    canvas:SetPoint("CENTER")
    local stage = S.design.new(canvas)
    stage.root:Show()
    stage.name = "Arena Compact"
    stage.gridSnap = 4

    local p = stage:addNode({itemId = "player", variantId = "full", scale = 1.2, alpha = 0.9})
    local mp = stage:addNode({itemId = "player", variantId = "full", subElement = "mana"})
    assert(stage:connect(mp.id, "TOPLEFT", p.id, "health", "BOTTOMLEFT", 0, -4))

    local jsonOut = stage:exportJSON(true)
    local luaOut = stage:exportLua()
    assert(jsonOut:find('"designName":"Arena Compact"', 1, true))
    assert(jsonOut:find('"toSubElement":"health"', 1, true))
    assert(luaOut:find("ApplyForeverUIDesign", 1, true))
    assert(luaOut:find('subElement = "health"', 1, true))

    -- Storage persistence
    ForeverUIStudioDB = nil
    local rec = S.storage.saveDesign(stage)
    assert(rec.designName == "Arena Compact" and rec.nodeCount == 2 and rec.connectionCount == 1)
    assert(S.storage.countDesigns() == 1)
    assert(S.storage.listDesigns()[1] == "Arena Compact")

    -- Round-trip import into a fresh stage
    local stage2 = S.design.new(canvas)
    stage2.root:Show()
    local count = stage2:importJSON(S.storage.loadDesign("Arena Compact").json)
    assert(count == 2 and stage2.name == "Arena Compact" and stage2.gridSnap == 4)
    local importedMana = stage2.byId[mp.id]
    assert(importedMana and importedMana.anchor.targetNode == p.id and importedMana.anchor.targetPart == "health")
    near(importedMana.anchor.dy, -4)
    assert(S.storage.deleteDesign("Arena Compact") and S.storage.countDesigns() == 0)
end)

-- 6. AddonGazette v1 provider contract tests
test("GazetteProvider complies with AddonGazette API v1 contract in both load orders and locales", function()
    local tocVersion
    for line in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
        local v = line:match("^##%s*Version:%s*(.-)%s*$")
        if v then tocVersion = v break end
    end
    assert(tocVersion, "TOC Version fehlt")

    local allowedCategories = {quests = true, combat = true, interface = true, utility = true, other = true}
    local function verifyProvider(provider, label, locale)
        assert(provider.schemaVersion == 1, label .. ": schemaVersion muss 1 sein")
        assert(type(provider.currentReleaseId) == "number" and provider.currentReleaseId >= 1 and provider.currentReleaseId == math.floor(provider.currentReleaseId))
        assert(provider.currentVersion == tocVersion, label .. ": currentVersion muss TOC-Version entsprechen")
        assert(type(provider.getReleases) == "function")

        local prof = provider.profile
        assert(type(prof) == "table")
        assert(prof.author == "SimonJackNine" and prof.category == "interface")
        assert(prof.locale == locale and prof.refreshLocale == true, label .. ": falsche Ausgabesprache")
        assert(type(prof.title) == "string" and #prof.title > 0 and #prof.title <= 96)
        assert(allowedCategories[prof.category], label .. ": ungültige Gazette-Kategorie")
        assert(type(prof.description) == "string" and #prof.description > 0 and #prof.description <= 240)
        assert(not prof.description:find("[%z\1-\31]"), label .. ": Beschreibung darf keine Steuerzeichen enthalten")

        local all = provider.getReleases(nil)
        assert(type(all) == "table" and getmetatable(all) == nil and #all >= 1 and #all <= 256)
        local prevId = 0
        local foundInstalled = false
        for i = 1, #all do
            local r = all[i]
            assert(type(r) == "table" and type(r.id) == "number" and r.id > prevId)
            prevId = r.id
            if r.id == provider.currentReleaseId then
                foundInstalled = true
                assert(r.version == provider.currentVersion)
            end
            -- Imported notes retain all metadata. Changelog entries may be plain bullet lists.
            if r.id <= 4 then assert(r.date and r.headline and r.markdown) end
            assert(r.date == nil or (type(r.date) == "string" and #r.date <= 48))
            assert(r.headline == nil or (type(r.headline) == "string" and #r.headline > 0 and #r.headline <= 160))
            assert(r.markdown == nil or (type(r.markdown) == "string" and #r.markdown > 0 and #r.markdown <= 512 * 1024))
            assert(type(r.lines) == "table" and getmetatable(r.lines) == nil and #r.lines >= 1 and #r.lines <= 192)
            if r.changes then
                assert(#r.changes == #r.lines)
                for j, change in ipairs(r.changes) do
                    assert(change.text == r.lines[j] and r.markdown:find(change.text, 1, true))
                end
            end
            for j = 1, #r.lines do
                local line = r.lines[j]
                assert(type(line) == "string" and #line > 0 and #line <= 2048)
                assert(not line:find("[%z\1-\31]"), label .. ": Plain-Text-Zeile darf kein Newline/Steuerzeichen enthalten")
            end
        end
        assert(foundInstalled, label .. ": installierte Release-ID fehlt im Batch")
        assert(all[1].id == 1 and all[1].version == "0.1.0")
        assert(all[2].id == 2 and all[2].version == "0.2.0")
        assert(all[3].id == 3 and all[3].version == "1.0.0")
        local typed = all[3]
        local kinds = {}
        for _, change in ipairs(typed.changes) do
            kinds[change.type] = true
        end
        assert(kinds.new and kinds.improved and kinds.fixed)
        assert(typed.lines[1]:find(locale == "deDE" and "blendet" or "hides", 1, true))
        for i, release in ipairs(all) do
            local later = provider.getReleases(release.id)
            assert(#later == #all-i)
            for j, entry in ipairs(later) do assert(entry.id == all[i+j].id) end
        end
        assert(#provider.getReleases(provider.currentReleaseId) == 0, label .. ": nach aktuellem Release darf nichts folgen")
    end

    -- Load order A: ForeverUIStudio loads before AddonGazette -> queues in _G.AddonGazettePendingV1
    _G.AddonGazette = nil
    _G.AddonGazettePendingV1 = nil
    local prevLocale = _G.GetLocale
    _G.GetLocale = function() return "deDE" end
    local nsDe = {}
    assert(loadfile("ForeverUIStudio/GazetteProvider.lua"))("ForeverUIStudio", nsDe)
    assert(type(_G.AddonGazettePendingV1) == "table" and #_G.AddonGazettePendingV1 == 1)
    assert(_G.AddonGazettePendingV1[1][1] == "ForeverUIStudio")
    verifyProvider(_G.AddonGazettePendingV1[1][2], "deDE/queued", "deDE")

    -- Load order B: AddonGazette loads before ForeverUIStudio -> calls AddonGazette.Register(addonName, provider)
    local registeredName, registeredProvider
    _G.AddonGazette = {
        apiVersion = 1,
        Register = function(name, prov)
            registeredName, registeredProvider = name, prov
            return true
        end,
    }
    _G.GetLocale = function() return "enUS" end
    local nsEn = {}
    assert(loadfile("ForeverUIStudio/GazetteProvider.lua"))("ForeverUIStudio", nsEn)
    assert(registeredName == "ForeverUIStudio" and registeredProvider)
    verifyProvider(registeredProvider, "enUS/direct", "enUS")
    _G.GetLocale = function() return "frFR" end
    registeredProvider = nil
    assert(loadfile("ForeverUIStudio/GazetteProvider.lua"))("ForeverUIStudio", {})
    verifyProvider(registeredProvider, "frFR/fallback", "enUS")

    _G.GetLocale = prevLocale
    _G.AddonGazette = nil
    _G.AddonGazettePendingV1 = nil
end)

test("Gazette stays optional and respects other queued providers", function()
    local loadProvider = assert(loadfile("ForeverUIStudio/GazetteProvider.lua"))
    local oldAddOns = C_AddOns
    C_AddOns = {DoesAddOnExist = function(name) assert(name == "AddonGazette") return false end}
    loadProvider("ForeverUIStudio", {})
    assert(not AddonGazettePendingV1)
    C_AddOns.DoesAddOnExist = function() return true end
    C_AddOns.GetAddOnEnableState = function() return 0 end
    loadProvider("ForeverUIStudio", {})
    assert(not AddonGazettePendingV1)
    C_AddOns.GetAddOnEnableState = function() return 2 end
    AddonGazette = {apiVersion = 2, Register = function() error("Incompatible API") end}
    local ok, reason = loadProvider("ForeverUIStudio", {})
    assert(not ok and reason == "unsupported_api" and not AddonGazettePendingV1)
    AddonGazette = nil
    local other = {"Other", {}}
    AddonGazettePendingV1 = {[1] = other, [256] = other}
    ok, reason = loadProvider("ForeverUIStudio", {})
    assert(ok and reason == "queued")
    assert(AddonGazettePendingV1[1] == other and AddonGazettePendingV1[256] == other)
    assert(AddonGazettePendingV1[2][1] == "ForeverUIStudio")
    for i = 1, 256 do AddonGazettePendingV1[i] = other end
    ok, reason = loadProvider("ForeverUIStudio", {})
    assert(not ok and reason == "queue_full" and not AddonGazettePendingV1[257])
    AddonGazettePendingV1 = "reserved"
    ok, reason = loadProvider("ForeverUIStudio", {})
    assert(not ok and reason == "invalid_queue" and AddonGazettePendingV1 == "reserved")
    AddonGazettePendingV1, C_AddOns = nil, oldAddOns
end)

print(("OK: %d Offline-Unit-Tests (Geometry, Export/JSON, Storage, Compare, Design, AddonGazette)"):format(passed))
