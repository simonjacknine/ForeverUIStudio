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
    if item.id=="actions" then
        -- Missing Blizzard panels reproduce a hidden or replaced HUD.
        assert(not MicroMenu and not BagsBar and not KeyRingButton)
        local testScene=S.newScene(canvas,item,demo)
        testScene.modules={}
        local ids={"mainSlot1","microProfession","keyringIcon","bag5Icon","xpTrack",
            "leftGryphon","rightGryphon","bar2Slot1","bar3Slot1","pageUp"}
        assert(#ids==#S.actionModules)
        local widths={}
        for mask=0,2^#ids-1 do
            for i,module in ipairs(S.actionModules) do
                testScene.modules[module.id]=math.floor(mask/2^(i-1))%2==1
            end
            S.buildActionBar(testScene)
            for i,module in ipairs(S.actionModules) do
                assert((testScene.nodes[ids[i]]~=nil)==testScene.modules[module.id],module.label)
            end
            assert((#testScene.parts==0)==(mask==0))
            if testScene.nodes.xpTrack then
                local m=testScene.modules
                local full=m.main and m.micro and m.keyring and m.bags
                near(testScene.nodes.xpTrack:GetWidth(),(full and 1192 or testScene.root:GetWidth())-3)
            end
            if mask==1 or mask==3 then widths[mask]=testScene.root:GetWidth() end
        end
        assert(widths[3]>widths[1])
        testScene.modules=S.defaultActionModules()
        testScene.modules.bar2,testScene.modules.bar3=true,true
        ActionButton1,MultiBarBottomLeftButton1,MultiBarBottomRightButton1={action=1},{action=1},{action=1}
        C_ActionBar={GetActionTexture=function(slot) return 100000+slot end}
        C_Container={ContainerIDToInventoryID=function(bag) return 19+bag end,
            CalculateTotalNumberOfFreeBagSlots=function() return 13 end}
        GetInventoryItemTexture=function(_,slot) if slot==20 then return 123456 end end
        S.buildActionBar(testScene)
        local n=testScene.nodes
        local main=G.rect(n.mainSlot1)
        local unit=testScene.root:GetEffectiveScale()
        near((G.rect(n.bar2Slot1).left-main.left)/unit,22)
        near((G.rect(n.bar3Slot1).left-main.left)/unit,606)
        near(G.rect(n.bar2Slot1).bottom,G.rect(n.bar3Slot1).bottom)
        near(n.bar2Slot1Rim:GetWidth(),51)
        assert(not n.bar2Frame and not n.bar3Frame and n.mainSlot2Divider)
        near((G.rect(n.leftGryphon).right-main.left)/unit,30)
        near((G.rect(n.leftGryphon).bottom-main.bottom)/unit,20)
        near((G.rect(n.rightGryphon).bottom-G.rect(n.backpackRim).bottom)/unit,20)
        -- Native art may sit at a different height on each side of the dock.
        local originalCaps=MainActionBar.EndCaps
        local originalBackpack=MainMenuBarBackpackButton
        local function nativeCap(button,y)
            local cap=CreateFrame("Frame",nil,UIParent)
            cap:SetSize(154,95)
            cap:SetPoint("BOTTOM",button,"BOTTOM",0,y+3)
            cap.Texture=cap:CreateTexture()
            cap.Texture:SetSize(154,95)
            cap.Texture:SetPoint("BOTTOM",cap,"BOTTOM",0,-3)
            return cap
        end
        ActionButton1=CreateFrame("Button",nil,UIParent)
        ActionButton1.action=1
        ActionButton1:SetSize(45,45)
        ActionButton1:SetPoint("CENTER",UIParent,"CENTER")
        MainMenuBarBackpackButton=CreateFrame("Button",nil,UIParent)
        MainMenuBarBackpackButton:SetSize(45,45)
        MainMenuBarBackpackButton:SetPoint("CENTER",UIParent,"CENTER",400,12)
        MainActionBar.EndCaps={LeftEndCap=nativeCap(ActionButton1,-24),
            RightEndCap=nativeCap(MainMenuBarBackpackButton,-28)}
        S.buildActionBar(testScene)
        n=testScene.nodes
        near((G.rect(n.leftGryphon).bottom-G.rect(n.mainSlot1).bottom)/unit,24)
        near((G.rect(n.rightGryphon).bottom-G.rect(n.backpackRim).bottom)/unit,28)
        MainActionBar.EndCaps=originalCaps
        MainMenuBarBackpackButton=originalBackpack
        near(n.xpFrame:GetWidth(),1192)
        near(n.xpFrame:GetHeight(),17)
        near((G.rect(n.microProfession).left-G.rect(n.microCharacter).left)/unit,27)
        testScene.modules.page=true
        S.buildActionBar(testScene)
        near((main.left-G.rect(testScene.nodes.pageUp).right)/unit,4)
        assert(n.microCharacter and n.microPortrait and n.microProfession and n.microMainMenu)
        assert(n.mainSlot1Icon.file==100001 and n.bar2Slot1Icon.file==100061 and n.bar3Slot1Icon.file==100049)
        assert(n.bag1Icon.file==123456 and n.bag2Icon.atlas=="UI-HUD-ActionBar-IconFrame-Slot")
        assert(n.backpackIcon.file==[[Interface\Icons\ui-hud-actionbar-bag]] and n.backpackCount.text=="(13)")
        ActionButton1,MultiBarBottomLeftButton1,MultiBarBottomRightButton1=nil,nil,nil
        C_ActionBar,C_Container,GetInventoryItemTexture=nil,nil,nil
        testScene.root:Hide()
    end
    for _,v in ipairs(item.variants) do
        local s=S.newScene(canvas,item,v)
        local render=v.capture or item.build
        render(s,v)
        if v.id=="native" then
            if item.id=="player" then
                -- A drained power bar can keep its frame bounds while the engine has no fill rectangle.
                local mana=native.nodes.mana
                local value=mana:GetValue()
                mana:SetValue(0)
                api.emptyBarFill=true
                render(s,v)
                s:center()
                local p=S.profile(s,canvas)
                local clonedBar
                for i,region in ipairs(p.regions) do
                    if region.role=="statusbar" and region.resource==mana:GetStatusBarTexture():GetAtlas() then
                        clonedBar=s.parts[i].obj
                        near(region.localUI.right-region.localUI.left,124)
                        near(region.localUI.bottom-region.localUI.top,10)
                    end
                end
                assert(clonedBar and clonedBar:GetValue()==0 and not G.rect(clonedBar:GetStatusBarTexture()))
                mana:SetValue(value)
                api.emptyBarFill=nil
                render(s,v)
            end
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
assert(#examples==16 and checks==96)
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
local bar=byId["actions.modular"]
assert(region(bar,"mainSlot12") and region(bar,"xpDivider19"))
local function left(id) return region(bar,id).localUI.left end
assert(left("leftGryphon")<left("mainSlot1") and left("mainSlot12")<left("microProfession"))
assert(left("microProfession")<left("keyringIcon") and left("keyringIcon")<left("bag5Icon"))
assert(left("bag5Icon")<left("rightGryphon"))
assert(region(bar,"xpTrack").localUI.bottom<region(bar,"mainSlot1").localUI.top)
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
api.click("Action Bars  ·  Nicht verifiziert")
assert(border.parent:IsShown() and api.findButton("› Action Bars"):IsVisible())
local switches={}
MenuResponse={Refresh=1}
MenuUtil={CreateContextMenu=function(owner,build)
    build(owner,{CreateCheckbox=function(_,label,checked,toggle)
        switches[label]={checked=checked,toggle=toggle}
        return {SetResponse=function(_,r) assert(r==MenuResponse.Refresh) end}
    end})
end}
api.click("ActionBar-Module")
for _,module in ipairs(S.actionModules) do assert(switches[module.label].checked()==module.default) end
local function toggleModule(label)
    local switch=switches[label]
    local before=switch.checked()
    switch.toggle()
    api.flush()
    assert(switch.checked()~=before)
end
local function visibleAtlas(atlas)
    for _,obj in ipairs(api.objects) do
        if obj.atlas==atlas and obj:IsVisible() then
            local parent=obj.parent
            while parent and parent~=win do parent=parent.parent end
            if parent then return obj end
        end
    end
end
toggleModule("Greif links")
assert(not visibleAtlas("ui-hud-actionbar-gryphon-left") and visibleAtlas("ui-hud-actionbar-gryphon-right"))
for _,m in ipairs(S.actionModules) do if switches[m.label].checked() then toggleModule(m.label) end end
assert(not ruler:IsShown())
toggleModule("ActionBar 3")
assert(ruler:IsShown() and visibleAtlas("UI-HUD-ActionBar-IconFrame-AddRow"))
toggleModule("ActionBar 2")
toggleModule("Seitenumschaltung")
for _,m in ipairs(S.actionModules) do if switches[m.label].checked()~=m.default then toggleModule(m.label) end end
local poolSize=#api.objects
toggleModule("Mikromenü")
toggleModule("Mikromenü")
assert(#api.objects==poolSize,"Modulwechsel muss bestehende Widgets wiederverwenden")
local function removeRow(name)
    local row=api.findButton(name):GetParent()
    for _,obj in ipairs(api.objects) do
        if obj.parent==row and obj.text=="×" then
            obj.scripts.OnClick(obj)
            api.flush()
            assert(not row:IsShown() or row.select:GetText()~=name)
            return
        end
    end
    error("Fehlendes × bei "..name)
end
local preview=border.parent:GetParent()
local x,y,shift
IsShiftKeyDown=function() return shift end
GetCursorPosition=function() return x,y end
IsMouseButtonDown=function() return true end
-- Separate the two previews before testing direct selection of the player frame.
local menuRect=G.rect(assert(atlasObject("UI-HUD-MicroMenu-GameMenu-Up")))
x,y=(menuRect.left+menuRect.right)/2,-(menuRect.top+menuRect.bottom)/2
preview.scripts.OnMouseDown(preview,"LeftButton")
y=y+180
preview.scripts.OnUpdate(preview)
api.flush()
preview.scripts.OnMouseUp(preview)
x,y=before.left+1,-before.top-1
preview.scripts.OnMouseDown(preview,"LeftButton")
preview.scripts.OnMouseUp(preview)
api.flush()
assert(api.findButton("› PlayerFrame"):IsVisible())
removeRow("Action Bars")
assert(api.findButton("› PlayerFrame"):IsVisible() and border.parent:IsShown())
local viewport=G.rect(preview)
local screen=G.rect(UIParent)
for key,value in pairs(screen) do near(viewport[key],value) end
x,y=(before.left+before.right)/2,-(before.top+before.bottom)/2
preview.scripts.OnMouseDown(preview,"LeftButton")
x,y=x+50,y+25
preview.scripts.OnUpdate(preview)
api.flush()
preview.scripts.OnMouseUp(preview)
near(G.rect(border).left-before.left,50)
near(G.rect(border).top-before.top,-25)
local sliders={}
for _,o in ipairs(api.objects) do if o.kind=="Slider" then sliders[#sliders+1]=o end end
near(chrome:GetAlpha(),.7)
shift=true
preview.scripts.OnMouseDown(preview,"LeftButton")
x=x+80
preview.scripts.OnUpdate(preview)
api.flush()
preview.scripts.OnMouseUp(preview)
near(border.parent:GetScale(),1.5)
shift=false
sliders[2]:SetValue(65)
sliders[3]:SetValue(40)
near(chrome:GetAlpha(),.35)
near(win.back:GetAlpha(),.6)
near(border:GetAlpha(),1)
-- Exercise the resolution buttons and the exact profile consumed by the rulers and export.
local drawn
local draw=ruler.draw
ruler.draw=function(self,p,...)
    drawn=p
    return draw(self,p,...)
end
for _,display in ipairs({{1920,1080,1},{3440,1440,.72},{1280,1024,.8}}) do
    api.screen[1],api.screen[2]=display[1],display[2]
    api.screenLayout(display[3])
    win.scripts.OnEvent(win,"DISPLAY_SIZE_CHANGED")
    local baseline
    for _,mode in ipairs({{"1080p",1920,1080},{"1440p",2560,1440},{"4K",3840,2160}}) do
        api.click(mode[1])
        assert(drawn.simulation.mode==mode[1])
        assert(drawn.previewResolution.width==mode[2] and drawn.previewResolution.height==mode[3])
        assert(drawn.screenResolution.width==display[1] and drawn.screenResolution.height==display[2])
        local view,physical=G.rect(preview),G.rect(UIParent)
        center(view,physical)
        near((view.right-view.left)/(view.bottom-view.top),16/9)
        assert(view.left>=physical.left-1e-8 and view.top>=physical.top-1e-8)
        local ref=drawn.reference.previewPx
        baseline=baseline or ref
        near(ref.left,baseline.left*mode[3]/1080)
        near(ref.bottom,baseline.bottom*mode[3]/1080)
        near(ref.right-ref.left,drawn.widthUI*drawn.effectiveScale*mode[3]/768)
        near(drawn.baseUnitToPixels,mode[3]/768)
    end
    api.click("Nativ")
    assert(not drawn.simulation)
    near(drawn.previewResolution.width,display[1])
    near(drawn.previewResolution.height,display[2])
end
api.screen[1],api.screen[2]=1920,1080
api.screenLayout(1)
win.scripts.OnEvent(win,"DISPLAY_SIZE_CHANGED")
api.flush()
ruler.draw=draw
api.missing="UI-HUD-Minimap-Frame"
api.click("Minimap  ·  Nicht verifiziert")
assert(not ruler:IsShown() and border.parent:IsShown())
api.build="99999"
api.click("✓ PlayerFrame  ·  Nicht verifiziert")
assert(not ruler:IsShown())
-- Overflow and shrinkage of the persistent list, including removal of its last row.
local scroll=api.findButton("› PlayerFrame"):GetParent():GetParent():GetParent()
for i=1,S.catalogStart-1 do
    local item=S.items[i]
    for _,obj in ipairs(api.objects) do
        if obj.kind=="Button" and obj.text and obj.text:find(item.label.."  ·  ",1,true) then
            obj.scripts.OnClick(obj)
            api.flush()
            break
        end
    end
end
local selected=api.findButton("› XP-Leiste")
local content=selected:GetParent():GetParent()
assert(content:GetHeight()>scroll:GetHeight())
scroll:SetVerticalScroll(content:GetHeight()-scroll:GetHeight())
for i=1,S.catalogStart-2 do removeRow(S.items[i].label) end
assert(scroll:GetVerticalScroll()==0 and api.findButton("› XP-Leiste"):IsVisible())
removeRow("› XP-Leiste")
local hasEmptyState=false
for _,obj in ipairs(api.objects) do
    if obj.text=="Keine aktiven Elemente" and obj:IsVisible() then hasEmptyState=true end
end
assert(hasEmptyState)
api.build="71346"
api.missing=nil
local catalog={}
for _,item in ipairs(S.items) do
    if item.catalog then
        assert(not catalog[item.native],"Doppelter Frame: "..item.native)
        catalog[item.native]=item
    end
end
for _,path in ipairs({"CharacterFrame","ContainerFrame1","PlayerSpellsFrame.SpellBookFrame",
    "PlayerSpellsFrame.TalentsFrame","ProfessionsFrame","WorldMapFrame","SettingsPanel"}) do
    assert(catalog[path] and catalog[path].sources.frameXML:find("/Interface/AddOns/Blizzard_",1,true),path)
end
local function searchFor(query)
    for _,obj in ipairs(api.objects) do
        if obj.kind=="EditBox" and obj.scripts.OnTextChanged then
            obj:SetText(query)
            obj.scripts.OnTextChanged(obj)
            return
        end
    end
    error("Suchfeld fehlt")
end
local function panelText()
    for _,obj in ipairs(api.objects) do
        if obj.kind=="EditBox" and obj.scripts.OnEscapePressed and obj:IsVisible() and obj:GetText():len()>50 then
            return obj:GetText()
        end
    end
end
api.click("›")
api.click("‹")
searchFor("Charakterfenster")
local loads,opens=0,0
C_AddOns={
    IsAddOnLoadOnDemand=function(addon) return addon==catalog.CharacterFrame.addon end,
    IsAddOnLoaded=function() return CharacterFrame~=nil end,
    LoadAddOn=function()
        loads=loads+1
        local frame=CreateFrame("Frame","CharacterFrame",UIParent)
        frame:SetSize(250,300)
        frame:SetPoint("CENTER",UIParent,"CENTER")
        local icon=frame:CreateTexture()
        icon:SetTexture(1234)
        icon:SetAllPoints(frame)
        frame:Hide()
        return true
    end,
}
ToggleCharacter=function(tab,show)
    assert(tab=="PaperDollFrame" and show)
    opens=opens+1
    CharacterFrame:Show()
end
api.click("Charakterfenster")
assert(loads==1 and not CharacterFrame:IsShown())
api.click("Frame und Quelldatei")
assert(panelText():find(catalog.CharacterFrame.sources.frameXML,1,true))
api.click("Schließen")
api.click("Original im Spiel")
assert(not win:IsShown() and opens==1 and CharacterFrame:IsVisible())
api.click("Zurück ins Studio")
assert(win:IsShown() and CharacterFrame:IsVisible())
api.click("JSON kopieren")
assert(panelText():find("file:1234",1,true))
api.click("Schließen")
local spells=CreateFrame("Frame","PlayerSpellsFrame",UIParent)
local tab=CreateFrame("Frame",nil,spells)
tab.key="SpellBookFrame"
spells.SpellBookFrame=tab
GetMouseFoci=function() return {tab} end
assert(S.resolveCatalogFrame(catalog["PlayerSpellsFrame.SpellBookFrame"],false)==tab)
assert(S.items[S.frameUnderMouse()].label=="Zauberbuch")
local dynamic=CreateFrame("Frame","BlizzardRuntimeFixture",UIParent)
GetMouseFoci=function() return {dynamic} end
local dynamicID=S.frameUnderMouse()
assert(dynamicID and S.items[dynamicID].reference==dynamic)
S.refreshRuntimeCatalog()
assert(S.frameUnderMouse()==dynamicID)
print("OK: Katalog, Quelldateien, Modulladen, Fensterwechsel, erneute Erfassung und Frame unter dem Mauszeiger")
print(("OK: %d Varianten, %d Geometriefälle, 1024 ActionBar-Schaltzustände, JSON, Farbwechsel, Screenshot, Kampf, Ressourcenfehler und Build-Sperre"):format(#examples,checks))
