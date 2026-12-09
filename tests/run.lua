-- From the checkout: texlua tests/run.lua [--examples]
local api=dofile("tests/client.lua")
local S={}
for line in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
    if line:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..line))("ForeverUIStudio",S) end
end
local G=S.geometry
local function near(a,b) assert(math.abs(a-b)<1e-8,("%g vs %g"):format(a,b)) end
local function center(a,b)
    near(a.left+a.right,b.left+b.right)
    near(a.top+a.bottom,b.top+b.bottom)
end
local covered=G.cover({left=-.25,top=64,right=10.01,bottom=70})
assert(covered.left==-1 and covered.right==11 and covered.width==12 and covered.height==6)
assert(not G.calibrate(0,1080,G.rect(UIParent)))
assert(not G.calibrate(500,1080,G.rect(UIParent)))
local escape=S.json({s='"\n\\'})
assert(escape=='{"s":"\\"\\n\\\\"}')
local examples,byId,checks={},{},0
local canvas=CreateFrame("Frame",nil,UIParent)
canvas:SetSize(800,500)
canvas:SetPoint("CENTER",UIParent,"CENTER",21,12)
local globals={player="PlayerFrame",target="TargetFrame",minimap="MinimapCluster",
    quests="ObjectiveTrackerFrame",actions="MainActionBar",xp="MainStatusTrackingBarContainer"}
for _,item in ipairs(S.items) do
    local native=S.newScene(UIParent,item,item.variants[1])
    local demo=item.variants[item.id=="quests" and 2 or 1]
    local prepare=demo.capture or item.build
    prepare(native,demo)
    for id,obj in pairs(native.nodes) do obj.key=id end
    if item.id=="player" then native.nodes.portrait.key="PlayerPortrait" end
    if item.id=="target" then
        local c=CreateFrame("Frame",nil,native.root)
        c.key="TargetFrameContainer"
        c:SetAllPoints(native.root)
        native.nodes.portrait:SetParent(c)
        native.nodes.portrait.key="Portrait"
    end
    _G[globals[item.id]]=native.root
    native.root.GetShownBar=function() return {isExpBar=true} end
    for _,v in ipairs(item.variants) do
        local s=S.newScene(canvas,item,v)
        local render=v.capture or item.build
        render(s,v)
        if v.id=="native" then
            local poolSize=#api.objects
            render(s,v)
            assert(poolSize==#api.objects,"Wiederholte Aufnahme muss private Widgets wiederverwenden")
            assert(s.native==globals[item.id] and #s.parts>0)
            assert(not s.partial, s.sample.omissions and s.sample.omissions[1].reason)
            -- A restricted child is reported separately while all readable siblings survive.
            local child=native.parts[1].obj
            local parent=child:GetParent()
            child.forbidden=true
            render(s,v)
            assert(s.partial and #s.sample.omissions>0 and child:GetParent()==parent and child:IsShown())
            child.forbidden=false
            render(s,v)
        end
        local baseline
        for _,global in ipairs({1,.72}) do
            api.screenLayout(global)
            for _,scale in ipairs({1,.75,1.5}) do
                s.root:SetScale(scale)
                s:center()
                local p=S.profile(s,canvas)
                local ref=s:bounds()
                center(ref,G.rect(canvas))
                near(p.effectiveScale,global*scale)
                near(p.reference.previewPx.right-p.reference.previewPx.left,p.widthUI*global*scale*1080/768)
                if not baseline then
                    baseline=p
                    p.evidence="Synthetisches Rechenbeispiel (Mock-Layout, Testschriftmaße); kein Client-Messwert"
                    if p.resources["spell:6603"] then
                        p.resources["spell:6603"].fileID={status="Nicht verifiziert",reason="FileDataID im Client abrufen"}
                    end
                    examples[#examples+1]=p
                    byId[p.profileId]=p
                end
                for i,r in ipairs(p.regions) do
                    local orig=baseline.regions[i]
                    for key,n in pairs(r.normalized) do near(n,orig.normalized[key]) end
                    local raw=r.previewPx
                    assert(r.pixelRange.left==math.floor(raw.left) and r.pixelRange.bottom==math.ceil(raw.bottom))
                end
                checks=checks+1
                canvas:SetPoint("CENTER",UIParent,"CENTER",21+checks%9,12-checks%7)
            end
        end
        api.screenLayout(1)
        api.screen[2]=0
        local uncal=S.profile(s,canvas)
        assert(uncal.regions[1].pixelRange.status=="Nicht verifiziert" and uncal.widthUI>0)
        api.screen[2]=1080
        s.root:Hide()
    end
end
assert(#examples==21 and checks==126)
api.denyMap=true
local mi=S.items[3]
local isolated=S.newScene(canvas,mi,mi.variants[1])
mi.variants[1].capture(isolated,mi.variants[1])
assert(isolated.partial and isolated.sample.omissions[1].region=="mapViewport")
assert(isolated.nodes.mapViewport.kind=="Frame" and not isolated.nodes.mapViewport.atlas)
api.denyMap=false
isolated.root:Hide()
local function region(p,id)
    for _,r in ipairs(p.regions) do if r.id==id then return r end end
    error(id)
end
near(region(byId["player.full"],"portrait").localUI.right-region(byId["player.full"],"portrait").localUI.left,60)
assert(byId["player.full"].sample.health==100 and byId["player.partial"].sample.health==64)
assert(region(byId["target.elite"],"elite") and byId["minimap.fixed"].widthUI==253)
near(byId["actions.h6"].widthUI,286) -- 6 x 45, 5 gaps of 2, normal texture extends 6 beyond last slot
near(byId["actions.v6"].heightUI,286)
if arg[1]=="--examples" then
    local file=assert(io.open("examples/profiles.json","w"))
    file:write("[\n")
    for i,p in ipairs(examples) do file:write(S.json(p),i<#examples and ",\n" or "\n") end
    file:write("]\n")
    file:close()
end

-- Enter via the slash command, switch color, toggle rulers, take a clean screenshot, enter combat.
SlashCmdList.FOREVERUISTUDIO()
api.flush()
local win=ForeverUIStudioWindow
assert(win:IsShown())
local chrome=api.findButton("Screenshot"):GetParent():GetParent()
local function atlasObject(name)
    for _,o in ipairs(api.objects) do if o.atlas==name and o.parent:IsShown() then
            local p=o.parent
            while p and p~=win do p=p.parent end
            if p==win then return o end
        end end
end
local border=assert(atlasObject("UI-HUD-UnitFrame-Player-PortraitOn"))
local before=G.rect(border)
api.click("Mag.")
assert(win.back.color[1]==1 and win.back.color[2]==0 and win.back.color[3]==1)
center(before,G.rect(border))
assert(not border.vertex)
api.click("✓ Pixelmessung anzeigen")
api.click("Pixelmessung anzeigen")
local ruler
for _,obj in ipairs(api.objects) do if obj.draw then ruler=obj end end
assert(ruler and ruler:IsShown())
local shots=0
function Screenshot()
    assert(not chrome:IsShown() and not ruler:IsShown())
    center(before,G.rect(border))
    shots=shots+1
    win.scripts.OnEvent(win,"SCREENSHOT_SUCCEEDED")
end
api.click("Screenshot")
assert(shots==1 and chrome:IsShown() and ruler:IsShown())
api.combat=true
win.scripts.OnEvent(win,"PLAYER_REGEN_DISABLED")
assert(not ruler:IsShown() and not border.parent:IsShown())
api.combat=false
win.scripts.OnEvent(win,"PLAYER_REGEN_ENABLED")
api.flush()
assert(ruler:IsShown())
api.missing="UI-HUD-Minimap-Frame"
api.click("Minimap  ·  Nicht verifiziert")
assert(not ruler:IsShown() and not border.parent:IsShown())
api.build="99999"
api.click("PlayerFrame  ·  Nicht verifiziert")
assert(not ruler:IsShown())
print(("OK: %d Varianten, %d Geometriefälle, JSON, Farbwechsel, Screenshot, Kampf, Ressourcenfehler und Build-Sperre"):format(#examples,checks))
