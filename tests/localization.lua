-- Load each client independently, carrying only an exported layout across locales.
local function boot(locale)
    local api = dofile("tests/client.lua")
    ForeverUIStudioDB, AddonGazettePendingV1 = nil, nil
    GetLocale = locale and function() return locale end or nil
    local S = {}
    for file in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
        if file:match("%.lua$") then
            assert(loadfile("ForeverUIStudio/" .. file))("ForeverUIStudio", S)
        end
    end
    return S, api
end

local function check(locale, layout)
    local S, api = boot(locale)
    local de = locale == "deDE"
    local function expect(en, german) return de and german or en end
    assert(S.locale == expect("enUS", "deDE"))
    local provider = S.gazette.provider
    assert(provider.profile.locale == S.locale)
    local update = provider.getReleases(3)
    assert(#update >= 1 and update[1].id == 4 and update[1].version == "1.0.1")
    assert(update[1].lines[1]:find(expect("inspector", "Inspektor"), 1, true))
    assert(update[1].markdown:find("1.0.0 · F8 hides the Studio UI.", 1, true))
    assert(update[1].lines[#update[1].lines]:find("Ctrl+Z and Ctrl+Y", 1, true))
    assert(S.items[1].variants[1].label == expect("Full bars", "Volle Balken"))
    assert(S.items[1].variants[1].exportLabel == "Volle Balken")
    assert(S.items[2].variants[3].label == expect("Friendly", "Freundlich"))
    assert(S.items[3].variants[4].label == expect("Mail and coordinates", "Post und Koordinaten"))
    assert(S.items[4].label == expect("Quest Tracker", "Questverfolgung"))
    assert(S.items[5].label == expect("Action Bars", "Aktionsleisten"))
    assert(S.gamepadBars.variant.label == expect("Gamepad · Full native view", "Gamepad · Nativer Gesamtzustand"))
    assert(S.items[6].label == expect("XP bar", "XP-Leiste"))
    assert(S.actionModules[6].label == expect("Left gryphon", "Greif links"))
    assert(S.filters[6] == expect("Live HUD", "HUD live"))
    assert(S.comparisonText(S.compare()):find(expect("No active profile", "Kein aktives Profil"), 1, true))
    assert(S.comparisonText({summary="stored",status="Unvollständig",deltaWidthPx=4,
        deltaHeightPx=3,matchedCount=1,referenceRegionCount=2})
        == expect("Comparison: ΔW +4 px, ΔH +3 px · 1/2 regions · Incomplete",
                  "Soll/Ist: ΔB +4 px, ΔH +3 px · 1/2 Regionen · Unvollständig"))
    if not locale or locale == "enGB" then return layout end

    SlashCmdList.FOREVERUISTUDIO("")
    api.flush()
    assert(api.findButton(expect("Library", "Bibliothek")):IsVisible())
    api.click(expect("Privacy and data","Datenschutz und Daten"))
    assert(api.findButton(expect("[x] Protect screenshots","[x] Screenshots schützen")):IsVisible())
    assert(api.findButton(expect("Preview support JSON","Support-JSON prüfen")):IsVisible())
    api.click(expect("Close","Schließen"))
    assert(api.findButton(expect("Help", "Hilfe")):IsVisible())
    assert(api.findButton(expect("Full bars", "Volle Balken")):IsVisible())
    api.click(expect("UI · F8", "GUI · F8"))
    assert(api.findButton("Studio · Esc"):IsVisible())
    api.click("Studio · Esc")
    api.click(expect("Frame tree","Frame-Baum"))
    local anchorTitle=expect("Studio anchors","Studio-Anker")
    local found=false
    for _,obj in ipairs(api.objects) do
        if obj:IsVisible() and tostring(obj:GetText()):find(anchorTitle,1,true) then found=true end
    end
    assert(found)
    api.click("Details")
    api.click(expect("Compare saved profiles","Messprofile vergleichen"))
    assert(api.findButton(expect("Changes only","Nur Unterschiede")):IsVisible())
    api.click(expect("Close","Schließen"))
    local canvas
    for _,obj in ipairs(api.objects) do if obj.inspectHover then canvas=obj break end end
    assert(canvas)
    local group = assert(S.catalogItem("frame.LFGParentFrame"))
    assert(S.items[S.searchItems(expect("GROUP FINDER", "Gruppensuche"),1)[1]] == group)
    assert(S.items[S.searchItems(expect("MERCHANT", "HÄNDLER"),1)[1]].native == "MerchantFrame")
    local testFrame = CreateFrame("Frame","LFGParentFrame",UIParent)
    testFrame:SetPoint("CENTER")
    testFrame:SetSize(250,300)
    local scene = S.newScene(canvas,group,group.variants[1])
    local function failure(en, german)
        assert(not pcall(scene.variant.capture,scene))
        assert(S.previewStatus(group) == expect(en,german), S.previewStatus(group))
    end
    api.combat=true
    failure("Paused","Pausiert")
    api.combat=false
    testFrame.forbidden=true
    failure("Protected","Geschützt")
    testFrame.forbidden=false
    failure("No readable content","Kein lesbarer Inhalt")
    local texture=testFrame:CreateTexture()
    texture:SetAllPoints()
    texture:SetTexture(1234)
    api.mouseFoci={testFrame}
    SlashCmdList.FOREVERUISTUDIO(expect("here","hier"))
    api.flush()
    assert(S.previewStatus(group) == expect("Ready","Bereit"))

    api.click(expect("Design mode","Design-Modus"))
    api.click("+ Element")
    local stage = canvas.designStage
    assert(stage.name == expect("My HUD layout","Mein HUD-Layout"))
    local name="Hilfe · Save · ÄÖÜ"
    if layout then
        assert(stage:importJSON(layout)==1)
        assert(stage.name==name and stage.nodes[1].label=="Speichern")
        assert(stage.nodes[1].source.itemId=="player" and stage.nodes[1].source.variantId=="full")
    else
        stage.name=name
        stage.nodes[1].label="Speichern"
    end
    local before=stage:exportJSON()
    local ok,err=pcall(stage.importJSON,stage,'{"type":"bad"}')
    assert(not ok and tostring(err):find(expect("Invalid", "Kein gültiges"),1,true),tostring(err))
    assert(stage:exportJSON()==before)
    return before
end

local layout = check("deDE")
layout = check("enUS",layout)
check("frFR",layout)
check("enGB")
check(nil)
print("OK: deDE, enUS, enGB, frFR and missing locale, cross-language layout import and Gazette history")
