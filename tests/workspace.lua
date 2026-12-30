-- End-to-end regressions for the Studio workspace. No renderer is implied.
local api=dofile("tests/client.lua")
function GetLocale() return "deDE" end
local S={}
for line in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
    if line:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..line))("ForeverUIStudio",S) end
end
local G=S.geometry
local function near(a,b) assert(math.abs(a-b)<.00001,tostring(a).." vs "..tostring(b)) end
local function find(predicate)
    for _,o in ipairs(api.objects) do if predicate(o) then return o end end
    error("Missing test object")
end
local function variant(label)
    for _,e in ipairs(api.lastMenu.items) do if e.text==label then e.click() api.flush() return end end
    error(label)
end

S.initializeCatalog()
-- A static XML name alone never makes a frame selectable. Browsing the
-- entire static index in the empty client also must not allocate UI objects.
local objectCount=#api.objects
for i=S.catalogStart,#S.items do
    local action,status=S.catalogAction(S.items[i])
    assert((action=="blocked" or action=="original") and #status>0,S.items[i].native)
end
assert(#api.objects==objectCount)
-- Preserve the 0.2.0 native selection after inserting more variants.
ForeverUIStudioDB={settings={item=1,variant=3}}
assert(S.storage.loadSettings({item=1,variant=1}).variant==#S.items[1].variants)
ForeverUIStudioDB={settings={mode="design",itemId="frame.MerchantFrame",variantId="native"}}
SlashCmdList.FOREVERUISTUDIO("")
api.flush()
assert(ForeverUIStudioDB.settings.mode=="inspect" and ForeverUIStudioDB.settings.itemId=="player")
local win=ForeverUIStudioWindow
local canvas=find(function(o) return o.inspectHover end)
local keys=find(function(o) return o.parent==win and o.keyboard end)
local export=find(function(o) return o.box end)
local ruler=find(function(o) return o.draw end)
local reveal=api.findButton("Studio · Esc")
local function key(k,pass)
    keys.scripts.OnKeyDown(keys,k)
    api.flush()
    assert(keys.propagate==(pass==true),k)
end
local function profile()
    api.click("JSON kopieren")
    local data=S.design.decodeJSON(export.box:GetText())
    api.click("Schließen")
    return data
end
local function player()
    return find(function(o) return o.atlas=="UI-HUD-UnitFrame-Player-Portrait-Mask" and o:IsVisible() end)
end
local before=G.rect(player())
assert(api.findButton("[x] Inspektor"):IsVisible())
api.click("Aus")
assert(not pcall(player))
api.click("Ein")
assert(player())
api.click("Fixieren")
assert(api.findButton("Lösen"):IsVisible())
api.click("Lösen")
assert(api.findButton("Fixieren"):IsVisible())
key("W",true)
key("F8")
assert(win:IsShown() and reveal:IsVisible() and reveal:GetAlpha()==.5)
reveal.scripts.OnEnter(reveal) near(reveal:GetAlpha(),1)
reveal.scripts.OnLeave(reveal) near(reveal:GetAlpha(),.5)
assert(not ruler:IsVisible() and not api.findButton("Screenshot"):IsVisible())
near(before.left,G.rect(player()).left)
key("ESCAPE")
assert(win:IsShown() and not reveal:IsVisible() and ruler:IsVisible())
key("F8") api.click("Studio · Esc")
assert(not reveal:IsVisible() and ruler:IsVisible())
key("F8") key("F8")
assert(ruler:IsVisible())
api.focus={ClearFocus=function() error("External text input must retain focus") end}
api.click("GUI · F8")
assert(reveal:IsVisible())
api.focus=nil
key("ESCAPE")
local opacity=find(function(o) return o.kind=="Slider" and o:IsVisible() and o.maxVal==100 end)
opacity:SetValue(100)
assert(reveal:IsVisible() and not ruler:IsVisible())
key("ESCAPE")
assert(opacity:GetValue()==0 and ruler:IsVisible() and not reveal:IsVisible())
-- Nothing should reach Screenshot when a second action interrupts the countdown.
local unplanned=0
function Screenshot() unplanned=unplanned+1 end
local shot=api.findButton("Screenshot")
shot.scripts.OnClick(shot)
api.click("Bibliothek")
assert(unplanned==0 and ruler:IsVisible() and shot:GetText()=="Screenshot")
api.click("Details")
api.click("Bibliothek")
api.click("Bibliothek")
api.click("Details")
api.click("Favorit")
assert(S.searchItems("player",2)[1]==1)
assert(#S.searchItems("",6)>=7)
api.click("Weiß") assert(ruler.lightBackground)
api.click("Grau") assert(not ruler.lightBackground)
local function centerAt(o)
    local r=G.rect(o)
    return (r.left+r.right)/2,(r.top+r.bottom)/2
end
for _,w in ipairs({1280,1920,3440,3840}) do
    api.screen={w,({[1280]=720,[1920]=1080,[3440]=1440,[3840]=2160})[w]}
    for _,scale in ipairs({1,.72}) do
        api.screenLayout(scale)
        win.scripts.OnEvent(win,"DISPLAY_SIZE_CHANGED")
        api.flush()
        for _,mode in ipairs({"Nativ","1080p","1440p","4K"}) do
            api.click(mode)
            local prof=profile()
            local obj=player()
            local x,y=centerAt(obj)
            canvas.inspectHover(x,y)
            local line=find(function(o) return o.color and o.color[1]==.25 and o.color[2]==.95 and o:IsVisible() end)
            local r=G.rect(obj)
            local k=prof.baseUnitToPixels/canvas:GetScale()
            assert(math.abs(G.rect(line).left-r.left)*k<1.01)
            assert(math.abs(G.rect(line).top-r.top)*k<1.01)
            if prof.simulation then
                local actual=G.map(r,G.rect(UIParent),api.screen[2]/768,api.screen[2]/768)
                local region=prof.regions[1]
                assert(region.id=="portrait")
                near(math.floor(actual.left),region.captureRange.left)
                near(math.ceil(actual.bottom),region.captureRange.bottom)
            end
        end
    end
end
api.screen={1920,1080}
api.screenLayout(1)
api.click("Nativ")
api.click("XP-Leiste  ·  Nicht verifiziert")
assert(profile().clipped)
api.click("Einpassen") assert(not profile().clipped)
api.click("100 %") assert(profile().clipped)
api.click("Solo")
assert(not pcall(player))
api.click("[x] Solo") assert(player())
api.click("TargetFrame  ·  Nicht verifiziert")
local captures=0
function Screenshot()
    assert(not reveal:IsVisible() and not ruler:IsVisible())
    assert(not pcall(player),"alpha pair must isolate the selection")
    captures=captures+1
    win.scripts.OnEvent(win,"SCREENSHOT_SUCCEEDED")
end
api.click("Alpha-Paar S/W")
api.click("Diese Aufnahme erlauben")
assert(captures==2 and player())
local item=S.items[2]
local original=S.newScene(UIParent,item,item.variants[1])
item.build(original,item.variants[1])
TargetFrame=original.root
api.click("Normal · angetappt") variant("Nativer Gesamtzustand")
function Screenshot() end
api.click("Alpha-Paar S/W")
api.click("Diese Aufnahme erlauben")
win.scripts.OnEvent(win,"PLAYER_TARGET_CHANGED")
win.scripts.OnEvent(win,"SCREENSHOT_SUCCEEDED")
api.flush()
assert(api.findButton("Screenshot"):IsVisible() and player())
api.click("Design-Modus")
local d=canvas.designStage
key("F8") key("ESCAPE") assert(d.root:IsVisible())
api.click("PlayerFrame · Volle Balken")
assert(#api.lastMenu.items<100)
api.click("+ Element")
api.control=true
api.focus=true key("Z",true) api.focus=nil
assert(#d.nodes==1)
key("Z") assert(#d.nodes==0)
key("Y") assert(#d.nodes==1)
api.control=false
local root=d.nodes[1]
local previous=d:exportJSON()
for _,invalid in ipairs({
    '{"type":"ForeverUIStudioDesign","nodes":[null]}',
    '{"type":"ForeverUIStudioDesign","nodes":{},"nodes":[]}',
}) do
    assert(not pcall(d.importJSON,d,invalid) and d:exportJSON()==previous)
end
for _,invalid in ipairs({"missingItem","variant","anchor","cycle","duplicate","hidden","part"}) do
    local bad=d:serialize()
    local n=bad.nodes[1]
    if invalid=="missingItem" then n.source.itemId="missing"
    elseif invalid=="variant" then n.source.variantId="missing"
    elseif invalid=="anchor" then n.anchor.targetNode="missing"
    elseif invalid=="cycle" then n.anchor.targetNode=n.id
    elseif invalid=="duplicate" then bad.nodes[2]=n bad.nodeCount=2
    elseif invalid=="hidden" then n.hiddenParts={portrait=true}
    else n.source.subElement="missing" end
    assert(not pcall(d.importJSON,d,S.json(bad)))
    assert(d.nodes[1]==root and d:exportJSON()==previous and root.frame:IsVisible())
end
local child=d:addNode({itemId="target",variantId="elite",subElement="elite"})
assert(d:connect(child.id,"CENTER",root.id,"portrait","CENTER",12,34))
local detached=d:extractSubElement(root.id,"portrait",true)
assert(not root.partMap.portrait and child.anchor.targetNode==detached.id)
d.name="Bühne\nZwei"
local code=d:exportLua()
local apply=assert(loadstring(code))()
local parts={}
local frames=apply(canvas,function(spec)
    if spec.parentFrame then return parts[spec.id] end
    local frame=CreateFrame("Frame",nil,canvas)
    frame:SetSize(64,64)
    parts[spec.id]=frame:CreateTexture()
    return frame
end)
assert(not parts[root.id]:IsShown() and frames[root.id]:GetFrameLevel()<frames[child.id]:GetFrameLevel())
d:importJSON(d:exportJSON())
assert(d.byId[child.id].anchor.targetNode==detached.id and d.byId[child.id].anchor.dx==12)
assert(S.design.decodeJSON([["Gr\u00fc\u00dfe"]])=="Grüße")
d:select(root.id)
local other=d:addNode({itemId="player",variantId="energy",scale=.75})
d:pick(root.id,true)
d:groupSelection()
assert(d.byId[root.id].group==other.group and other.group)
local function pos(id) return G.rect(d.byId[id].frame).left end
local x1,x2,x3=pos(root.id),pos(other.id),pos(child.id)
d:dragMove(d:dragStart(),50,22)
near(pos(root.id)-x1,50)
near(pos(other.id)-x2,50)
near(pos(child.id)-x3,50)
d:saveComponent("Zwei")
d:insertComponent("Zwei")
assert(#d.nodes==6)
local saved=d:exportJSON()
assert(d:compareSaved(saved)=="Identische Ebenen und Verbindungen")
d:nudge(d.nodes[1].id,4,0)
assert(d:compareSaved(saved):find("Anker"))
d:checkpoint()
assert(S.storage.db().draft)
api.click("Bühne leeren")
api.click("Entwurf laden")
assert(#d.nodes==6)
api.combat=true win.scripts.OnEvent(win,"PLAYER_REGEN_DISABLED")
api.click("+ Element")
assert(#d.nodes==6 and not d.root:IsVisible() and not keys:IsVisible())
api.combat=false win.scripts.OnEvent(win,"PLAYER_REGEN_ENABLED") api.flush()
assert(d.root:IsVisible())
local simple=S.design.new(canvas)
local n=simple:addNode({itemId="player",variantId="full"})
simple.magnet=true
simple:dragMove(simple:dragStart(),3,-3)
near(n.anchor.dx,0) near(n.anchor.dy,0)
local actions=S.items[5]
local bar=S.newScene(canvas,actions,actions.variants[6])
C_ActionBar={
    GetActionTexture=function() return 123 end,
    IsEquippedAction=function(i) return i==1 end,
    GetActionDisplayCount=function(i) return i==1 and "3" or "" end,
    UsesActionText=function(i) return i==1 end,
    GetActionText=function() return "Test" end,
    IsCurrentAction=function(i) return i==1 end,
    IsUsableAction=function(i) return false,true end,
    GetActionCooldown=function(i) return {isActive=i==1,startTime=30,duration=15,modRate=1} end,
}
S.buildActionBar(bar)
assert(bar.nodes.mainSlot1Name:GetText()=="Test" and bar.nodes.mainSlot1Count:GetText()=="3")
assert(bar.nodes.mainSlot1Equipped and not bar.nodes.mainSlot2Name)
assert(bar.nodes.mainSlot1Checked and bar.nodes.mainSlot1Cooldown.cooldown[2]==15 and bar.sample.dynamic)
C_ActionBar.GetActionCooldown=function() error("unreadable") end
S.buildActionBar(bar)
assert(bar.partial and bar.sample.omissions and not bar.nodes.mainSlot1Cooldown)
C_ActionBar=nil
local nativeId=S.items[1].variants[#S.items[1].variants].id
local function failedCapture()
    assert(#simple:listSubElements("player",nativeId)==0)
    assert(not pcall(simple.addNode,simple,{itemId="player",variantId=nativeId}))
end
failedCapture()
local beforeRetry=#api.objects
failedCapture()
assert(#api.objects==beforeRetry)
local batch=S.storage.exportAll(canvas,1)
local count=#api.objects
local second=S.storage.exportAll(canvas,1)
assert(#batch.saved==#second.saved and #api.objects==count,"batch must reuse scenes")
-- Exercise the user path from the inspector, not a separately initialized stage.
api.click("Inspektor")
api.click("Aktionsleisten  ·  Nicht verifiziert")
api.click("Horizontal · 6") variant("ActionBar-Module")
api.click("ActionBar-Module") variant("ActionBar 2")
assert(profile().sample.modules.bar2)
api.click("Alle Varianten exportieren")
assert(export.box:GetText():find('"bar2":true',1,true))
api.click("Schließen")
api.click("Design-Modus")
api.click("Bühne leeren")
api.click("PlayerFrame · Volle Balken") variant("Aktionsleisten · ActionBar-Module")
api.click("+ Element")
assert(#d.nodes==1 and d.nodes[1].source.modules.bar2 and d.nodes[1].partMap.bar2Slot1)
local first=d:exportJSON()
api.click("Module") variant("ActionBar 3")
assert(d.nodes[1].source.modules.bar3 and d.nodes[1].partMap.bar3Slot1)
assert(d:compareSaved(first):find("Quelle"))
api.control=true
key("Z") assert(not d.nodes[1].source.modules.bar3 and d.nodes[1].source.modules.bar2)
key("Y") assert(d.nodes[1].source.modules.bar3)
api.control=false
local text=d:exportJSON()
assert(d:importJSON(text)==1 and d.nodes[1].partMap.bar2Slot1 and d.nodes[1].partMap.bar3Slot1)
assert(d:exportLua():find("bar3 = true",1,true))
local id=d.nodes[1].id
local follower=d:addNode({itemId="player",variantId="partial"})
assert(d:connect(follower.id,"TOP",id,"bar3Slot1","BOTTOM",0,0))
local flags=S.copyActionModules(d.nodes[1].source.modules)
flags.bar3=false
assert(not pcall(d.setActionModules,d,id,flags))
assert(d.byId[id].partMap.bar3Slot1 and d.byId[follower.id].anchor.targetPart=="bar3Slot1")

-- Dynamically named children are indexed only when a real owner exposes them.
assert(not S.catalogItem("frame.ActionButton1"))
MainActionBar=CreateFrame("Frame","MainActionBar",UIParent)
MainActionBar.actionButtons={CreateFrame("Button","ActionButton1",MainActionBar)}
TargetFrame.spellbar=CreateFrame("StatusBar","TargetFrameSpellBar",TargetFrame)
TargetFrame.totFrame=CreateFrame("Frame","TargetFrameToT",TargetFrame)
S.refreshRuntimeCatalog()
local current=#S.items
S.refreshRuntimeCatalog()
assert(#S.items==current)
for _,name in ipairs({"TargetFrameToT","TargetFrameSpellBar","ActionButton1","ChatFrame1EditBox","BarberShopFrame"}) do
    local entry=assert(S.catalogItem("frame."..name))
    assert(S.items[S.searchItems(name,1)[1]]==entry)
end
local group=assert(S.catalogItem("frame.LFGParentFrame"))
assert(S.items[S.searchItems("Gruppensuche",1)[1]]==group)
assert(S.catalogItem("frame.QueueStatusButton").hud)
assert(not S.catalogItem("frame.PVEFrame") and not S.catalogItem("frame.EncounterJournal"))
local capture=group.variants[1].capture
local preview=S.newScene(canvas,group,group.variants[1])
assert(not pcall(capture,preview) and S.previewStatus(group)=="Original öffnen")
local window=CreateFrame("Frame","LFGParentFrame",UIParent)
window:SetSize(250,300)
window:SetPoint("CENTER")
window:Hide()
LFGVanilla_ShowFrame=function() window:Show() end
assert(S.openCatalogOriginal(group))
assert(not pcall(capture,preview) and S.previewStatus(group)=="Kein lesbarer Inhalt")
window.forbidden=true
assert(not pcall(capture,preview) and S.previewStatus(group)=="Geschützt")
window.forbidden=false
local bg=window:CreateTexture()
bg:SetAllPoints()
bg:SetTexture(1234)
capture(preview)
assert(S.previewStatus(group)=="Bereit")
local model=CreateFrame("DressUpModel",nil,window)
model:SetAllPoints()
capture(preview)
assert(preview.partial and S.previewStatus(group)=="Unvollständig")

-- A LoadOnDemand panel has dimensions before the UIPanel manager places it.
-- Its children may only expose relative anchors, including stretched rectangles.
local profession=assert(S.catalogItem("frame.ProfessionsFrame"))
local panel=CreateFrame("Frame","ProfessionsFrame",UIParent)
panel:SetSize(673,594)
panel:Hide()
local function noRect(o)
    o.GetRect=function() return nil end
    o.GetWidth=function(self) return self.w or 0 end
    o.GetHeight=function(self) return self.h or 0 end
end
noRect(panel)
local page=CreateFrame("Frame",nil,panel)
page:SetPoint("TOPLEFT",panel,"TOPLEFT",10,-30)
page:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",-12,20)
page:SetClipsChildren(true)
noRect(page)
local art=page:CreateTexture()
art:SetTexture(101)
art:SetPoint("TOPLEFT",page,"TOPLEFT",0,0)
art:SetPoint("BOTTOMRIGHT",page,"BOTTOMRIGHT",0,0)
noRect(art)
local badge=page:CreateTexture()
badge:SetTexture(102)
badge:SetSize(40,20)
badge:SetScale(.5)
badge:SetPoint("RIGHT",art,"RIGHT",-4,0)
noRect(badge)
local layout=S.newScene(canvas,profession,profession.variants[1])
capture(layout)
assert(layout.sample.geometrySource=="anchors" and S.previewStatus(profession)=="Nur Layout")
assert(#layout.parts==2 and panel:GetNumPoints()==0 and not panel:IsShown())
local box,rects=layout:bounds()
near(box.right-box.left,651*layout.root:GetEffectiveScale())
near(box.bottom-box.top,544*layout.root:GetEffectiveScale())
near(rects[1].right-rects[2].right,2*layout.root:GetEffectiveScale())
near(rects[2].bottom-rects[2].top,10*layout.root:GetEffectiveScale())
-- A zero-sized container can still have independently positioned content.
panel:SetSize(0,0)
page:Hide()
local external=panel:CreateTexture()
external:SetSize(90,35)
external:SetPoint("CENTER",UIParent)
external:SetTexture(103)
capture(layout)
assert(layout.sample.geometrySource=="children" and #layout.parts==1)
near(layout.root:GetWidth(),90)
near(layout.root:GetHeight(),35)
-- A protected coordinate must never be treated as an ordinary missing value.
local secret={}
local originalSecret=issecretvalue
issecretvalue=function(value) return value==secret end
panel.GetRect=function() return secret,0,673,594 end
local ok,why=pcall(capture,layout)
assert(not ok and S.restrictedCapture(why))
issecretvalue=originalSecret
noRect(panel)
-- Cyclic references are skipped while independent regions remain usable.
page:Show()
panel:SetSize(673,594)
badge:ClearAllPoints()
badge:SetPoint("TOPLEFT",badge)
capture(layout)
assert(layout.partial and #layout.parts==2)
-- The common Blizzard_ module prefix must not make every entry match "d".
assert(#S.searchItems("d",1)<#S.items*.8)
assert(#S.searchItems("Blizzard_Professions",1)>=1)
print("OK: Modulwahl vom Inspektor bis zum Reimport, geschützte Anker, dynamische Kinder und Katalogstatus")
print("OK: 1.0 Arbeitsfläche, Tastatur, 32 Anzeigekombinationen, Aufnahme, Import, Gruppen, Verlauf, Cooldowns und Wiederverwendung")
