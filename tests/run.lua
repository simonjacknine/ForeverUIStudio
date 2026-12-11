-- From the checkout: lua5.1 tests/run.lua [--examples]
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
assert(not G.rect(nil))
assert(not G.calibrate(0,1080,G.rect(UIParent)))
assert(not G.calibrate(500,1080,G.rect(UIParent)))
assert(S.json({s='"\n\\'})=='{"s":"\\"\\n\\\\"}')
assert(S.json(nil)=="null")
assert(S.json(-0.0)=="0")
assert(S.json(S.array())=="[]")
assert(S.json({[2]="b"})=='{"2":"b"}')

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

-- Verify 0%-filled StatusBar, ColorTexture, string path, unsliced/sliced texture, StatusBar overlay Z-order, and pool reset.
do
    local barHost=CreateFrame("Frame",nil,UIParent)
    barHost:SetSize(200,80)
    barHost:SetPoint("CENTER",UIParent,"CENTER",0,0)
    local portrait=barHost:CreateTexture(nil,"BACKGROUND")
    portrait.key="PlayerPortrait"
    portrait:SetSize(50,50)
    portrait:SetPoint("TOPLEFT",barHost,"TOPLEFT",4,-4)
    portrait:SetDesaturation(1)
    portrait:SetTexCoord(0.1,0.9,0.1,0.9)
    local solid=barHost:CreateTexture(nil,"BACKGROUND")
    solid.key="SolidBg"
    solid:SetSize(100,20)
    solid:SetPoint("TOPLEFT",barHost,"TOPLEFT",60,-4)
    solid:SetColorTexture(0.2,0.4,0.6,0.8)
    local pathTex=barHost:CreateTexture(nil,"ARTWORK")
    pathTex.key="CustomPath"
    pathTex:SetSize(24,24)
    pathTex:SetPoint("TOPLEFT",barHost,"TOPLEFT",60,-28)
    pathTex:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
    pathTex:SetTextureSliceMargins(4,4,4,4)
    local zeroBar=CreateFrame("StatusBar",nil,barHost)
    zeroBar.key="ZeroBar"
    zeroBar:SetSize(120,16)
    zeroBar:SetPoint("TOPLEFT",barHost,"TOPLEFT",60,-56)
    zeroBar:SetStatusBarTexture("UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health")
    zeroBar:SetMinMaxValues(0,100)
    zeroBar:SetValue(0)
    local barText=zeroBar:CreateFontString(nil,"OVERLAY")
    barText.key="ValueText"
    barText:SetText("0 / 100")
    barText:SetPoint("CENTER",zeroBar,"CENTER",0,0)

    local prevPlayer=PlayerFrame
    PlayerFrame=barHost
    local playerItem=S.items[1]
    local nativeVariant=playerItem.variants[#playerItem.variants]
    local s=S.newScene(canvas,playerItem,nativeVariant)
    nativeVariant.capture(s,nativeVariant)
    assert(not s.partial, s.sample.omissions and s.sample.omissions[1].reason)
    local prof=S.profile(s,canvas)
    local barCount,barId,barObj,textObj,solidObj,pathObj=0
    for _,part in ipairs(s.parts) do
        if part.role=="statusbar" then barCount=barCount+1 barId=part.id barObj=part.obj end
        if part.id:match("ValueText$") then textObj=part.obj end
        if part.id:match("SolidBg$") then solidObj=part.obj end
        if part.id:match("CustomPath$") then pathObj=part.obj end
    end
    assert(barCount==1,"0%-StatusBar muss genau einmal ohne Duplikat erfasst werden")
    assert(solidObj and not solidObj.sliced,"Ungeslicte Textur darf kein Slicing aktivieren")
    assert(pathObj and pathObj.sliced,"Geslicte Textur muss Slicing behalten")
    assert(textObj:GetParent():GetFrameLevel()>barObj:GetFrameLevel(),"StatusBar-OVERLAY muss über der Balkenfüllung liegen")
    local barProtection=0
    for _,pr in ipairs(prof.protection) do
        if pr.region==barId then barProtection=barProtection+1 end
    end
    assert(barProtection==1,"Keine doppelten protection-Einträge für StatusBars")
    -- Re-capture after portrait pool reuse must reset stale texture state.
    nativeVariant.capture(s,nativeVariant)
    local copiedPortrait=assert(s.nodes["PlayerFrame.PlayerPortrait"])
    assert(copiedPortrait:GetDesaturation()==0 and copiedPortrait:GetBlendMode()=="BLEND" and not copiedPortrait.sliced)
    s.root:Hide()
    PlayerFrame=prevPlayer
end

-- Verify Minimap fallback & FileID mask.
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
near(byId["xp.keyboard"].widthUI,1192)
near(byId["xp.gamepad"].widthUI,596)

if arg[1]=="--examples" then
    local file=assert(io.open("examples/profiles.json","w"))
    file:write("[\n")
    for i,p in ipairs(examples) do file:write(S.json(p),i<#examples and ",\n" or "\n") end
    file:write("]\n")
    file:close()
end

-- Enter via the slash command, switch color, toggle rulers, open export panel, take a clean screenshot, enter combat.
SlashCmdList.FOREVERUISTUDIO()
api.flush()
local win=ForeverUIStudioWindow
assert(win:IsShown())
local chrome=api.findButton("Screenshot")
while chrome and chrome:GetParent()~=win do chrome=chrome:GetParent() end
assert(chrome,"Controls-Container nicht gefunden")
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

-- Hex input trims whitespace.
local hexBox
for _,obj in ipairs(api.objects) do
    if obj.kind=="EditBox" and obj.text=="FF00FF" then hexBox=obj break end
end
assert(hexBox)
hexBox:SetText("  #00ff00  ")
hexBox.scripts.OnEnterPressed(hexBox)
assert(win.back.color[1]==0 and win.back.color[2]==1 and win.back.color[3]==0)

-- JSON export panel refreshes even when already open and rejects user edits.
api.click("JSON kopieren")
local exportFrame
for _,obj in ipairs(api.objects) do if obj.load and obj.box then exportFrame=obj break end end
assert(exportFrame and exportFrame:IsShown())
local firstJson=exportFrame.box:GetText()
assert(firstJson:find('"profileId":"player.full"',1,true))
exportFrame.box:SetText("tampered")
exportFrame.box.scripts.OnTextChanged(exportFrame.box,true)
assert(exportFrame.box:GetText()==firstJson,"Export-EditBox muss schreibgeschützt bleiben")
api.click("150")
api.click("JSON kopieren")
assert(exportFrame.box:GetText():find('"previewScale":1.5',1,true),"Offenes Export-Panel muss bei erneutem Klick aktualisieren")
api.click("Schließen")
assert(not exportFrame:IsShown())
api.click("100")

-- Region menu configures scroll mode and radio entries.
api.click("Gesamtes Element")
assert(api.lastMenu and api.lastMenu.scrollHeight==320 and #api.lastMenu.items>1)

-- Canvas direct hover & click region selection.
local previewCanvas
for _,obj in ipairs(api.objects) do if obj.inspectClick and obj.inspectHover then previewCanvas=obj break end end
assert(previewCanvas)
local portraitObj=assert(atlasObject("UI-HUD-UnitFrame-Player-Portrait-Mask"))
local pr=G.rect(portraitObj)
local px,py=(pr.left+pr.right)/2,(pr.top+pr.bottom)/2
previewCanvas.inspectHover(px,py)
previewCanvas.inspectClick(px,py)
assert(api.findButton("portrait"),"Klick auf Canvas muss Teilregion direkt auswählen")
local function shiftDrag(x,y,dx,dy)
    api.cursor={x,-y}
    previewCanvas.scripts.OnMouseDown(previewCanvas,"LeftButton")
    previewCanvas.inspectHover(x+dx,y+dy)
    previewCanvas.scripts.OnMouseUp(previewCanvas,"LeftButton")
end
api.shift=true
shiftDrag(px,py,19,-13)
local movedPortrait=G.rect(portraitObj)
near(movedPortrait.left,pr.left+19)
near(movedPortrait.top,pr.top-13)
assert(api.findButton("Gesamtes Element"),"Umschalt-Ziehen muss die Gesamtansicht wählen")
shiftDrag(px+19,py-13,-19,13)
api.shift=false
local hotkeys
for _,obj in ipairs(api.objects) do
    if obj.kind=="FontString" and obj:GetText():find("Umschalt",1,true) then hotkeys=obj break end
end
assert(hotkeys and hotkeys:IsVisible() and hotkeys:GetAlpha()<1)
local cr=G.rect(previewCanvas)
previewCanvas.inspectClick(cr.left+2,cr.top+2)
assert(api.findButton("Gesamtes Element"),"Klick auf freien Hintergrund setzt auf Gesamtes Element zurück")

-- Soll/Ist comparison toggle runs diff and embeds comparison in JSON export.
api.click("Soll/Ist")
api.click("JSON kopieren")
assert(exportFrame.box:GetText():find('"comparison":{',1,true),"Soll/Ist-Abgleich muss comparison ins JSON schreiben")
assert(exportFrame.box:GetText():find('"status":"Abgeglichen"',1,true))
api.click("Schließen")
api.click("✓ Soll/Ist")

api.click("✓ Pixelmessung")
api.click("Pixelmessung")
local ruler
for _,obj in ipairs(api.objects) do if obj.draw then ruler=obj end end
assert(ruler and ruler:IsShown())
assert(chrome:GetFrameLevel()>ruler:GetFrameLevel(),"Controls müssen über dem Mess-Overlay liegen")
assert(exportFrame:GetFrameLevel()>chrome:GetFrameLevel(),"Export-Panel muss über den Controls liegen")

-- Single screenshot test.
local shots,shotBgs=0,{}
function Screenshot()
    assert(not chrome:IsShown() and not ruler:IsShown())
    assert(not hotkeys:IsVisible())
    center(before,G.rect(border))
    shots=shots+1
    shotBgs[shots]={win.back.color[1],win.back.color[2],win.back.color[3]}
    win.scripts.OnEvent(win,"SCREENSHOT_SUCCEEDED")
end
api.click("Screenshot")
assert(shots==1 and chrome:IsShown() and ruler:IsShown())

-- Alpha-Pair (Black + White) screenshot test restores original color (#00FF00) and records DB entry.
shots,shotBgs=0,{}
api.click("Alpha-Paar S/W")
assert(shots==2,"Alpha-Paar muss genau zwei Aufnahmen auslösen")
assert(shotBgs[1][1]==0 and shotBgs[1][2]==0 and shotBgs[1][3]==0,"Erste Alpha-Aufnahme muss auf Schwarz liegen")
assert(shotBgs[2][1]==1 and shotBgs[2][2]==1 and shotBgs[2][3]==1,"Zweite Alpha-Aufnahme muss auf Weiß liegen")
assert(win.back.color[1]==0 and win.back.color[2]==1 and win.back.color[3]==0,"Ursprüngliche Hintergrundfarbe muss wiederhergestellt werden")
assert(ForeverUIStudioDB and ForeverUIStudioDB.alphaPairs["player.full"],"Alpha-Paar muss in SavedVariables vermerkt sein")

-- Single DB save & Batch export all variants.
api.click("In DB (1)")
assert(ForeverUIStudioDB.profiles["player.full"] and ForeverUIStudioDB.profiles["player.full"].json:find('"profileId":"player.full"',1,true))
api.click("Alle Varianten exportieren")
assert(exportFrame:IsShown() and exportFrame.box:GetText():find('"profileId":"xp.gamepad"',1,true))
assert(S.storage.countProfiles()==21,"Sammel-Export muss alle 21 Varianten in SavedVariables sichern")
api.click("Schließen")

-- Free-frame inspector via slash command and via mouse picker.
local castBar=CreateFrame("StatusBar","PlayerCastingBarFrame",UIParent)
castBar:SetSize(208,16)
castBar:SetPoint("CENTER",UIParent,"CENTER",0,-120)
castBar:SetStatusBarTexture("UI-HUD-ExperienceBar-Fill-Experience")
castBar:SetMinMaxValues(0,100)
castBar:SetValue(50)
local castText=castBar:CreateFontString(nil,"OVERLAY")
castText.key="Text"
castText:SetText("Frostblitz")
castText:SetPoint("CENTER",castBar,"CENTER",0,0)
SlashCmdList.FOREVERUISTUDIO("inspect PlayerCastingBarFrame")
api.flush()
assert(ruler:IsShown(),"Freier Frame per /foreverui inspect muss messbar sein")
api.click("JSON kopieren")
assert(exportFrame.box:GetText():find('"profileId":"custom.frame_PlayerCastingBarFrame"',1,true))
api.click("Schließen")

api.mouseFoci={castBar}
api.click("Picken")
assert(not win:IsShown(),"Frame-Picker blendet Studio vorübergehend aus")
local picker
for _,obj in ipairs(api.objects) do if obj.resolve and obj.info then picker=obj break end end
assert(picker and picker:IsShown())
picker.scripts.OnUpdate(picker)
picker.scripts.OnMouseDown(picker,"LeftButton")
api.flush()
assert(win:IsShown() and ruler:IsShown(),"Ausgewählter Frame aus Picker muss im Studio geöffnet werden")

-- Return to PlayerFrame for combat, retry, build-warning and interface-lock tests.
api.click("PlayerFrame  ·  Nicht verifiziert")
api.combat=true
win.scripts.OnEvent(win,"PLAYER_REGEN_DISABLED")
assert(not ruler:IsShown() and not border.parent:IsShown())
api.combat=false
win.scripts.OnEvent(win,"PLAYER_REGEN_ENABLED")
api.flush()
assert(ruler:IsShown())

-- Transient failure recovers on explicit "Neu vermessen".
api.missing="UI-HUD-Minimap-Frame"
api.click("Minimap  ·  Nicht verifiziert")
assert(not ruler:IsShown() and not border.parent:IsShown())
api.missing=nil
api.click("Neu vermessen")
assert(ruler:IsShown(),"Neu vermessen muss nach behobenem Ressourcenfehler wiederherstellen")

-- Unknown Forever 1.60.1 build remains usable with warning; wrong interface hard-blocks.
api.build="99999"
api.click("PlayerFrame  ·  Nicht verifiziert")
assert(ruler:IsShown(),"Unbekannter Forever-Build darf nicht hart sperren")
api.interface=15000
api.click("› PlayerFrame  ·  Nicht verifiziert")
assert(not ruler:IsShown(),"Falsche Interface-Version muss hart sperren")
api.interface=16001
api.build="71139"

-- Design Mode end-to-end UI test: switch via /foreverui design, add element & sub-element, connect to sub-element, export JSON & Lua, save to DB, import JSON, combat pause, switch back.
SlashCmdList.FOREVERUISTUDIO("design")
api.flush()
assert(previewCanvas.designStage and previewCanvas.designStage.root:IsShown(),"Design-Modus muss Bühne anzeigen")
api.click("+ Element")
assert(#previewCanvas.designStage.nodes==1,"+ Element muss Baustein auf die Bühne legen")
local firstNode=previewCanvas.designStage.nodes[1]
api.click("Sub-Element auskoppeln")
assert(api.lastMenu and #api.lastMenu.items>0)
local pickedSub
for _,entry in ipairs(api.lastMenu.items) do
    if entry.text:find("^health ",1) then pickedSub=entry break end
end
assert(pickedSub,"health Sub-Element muss im Auskoppeln-Menü erscheinen")
pickedSub.click()
assert(#previewCanvas.designStage.nodes==2,"Ausgekoppeltes Sub-Element muss als eigener Baustein erscheinen")
local detachedNode=previewCanvas.designStage.nodes[2]
assert(detachedNode.source.subElement=="health" and detachedNode.anchor.targetNode==firstNode.id)
local whole=G.rect(firstNode.frame)
local detached=G.rect(detachedNode.frame)
local x,y=(detached.left+detached.right)/2,(detached.top+detached.bottom)/2
assert(x>=whole.left and x<=whole.right and y>=whole.top and y<=whole.bottom)
api.shift=true
shiftDrag(x,y,15,0)
api.shift=false
assert(previewCanvas.designStage.selectedId==firstNode.id)
near(G.rect(firstNode.frame).left,whole.left+15)
near(G.rect(detachedNode.frame).left,detached.left+15)

-- Add another standalone sub-element (target elite dragon) and connect it directly to firstNode.portrait!
local eliteNode=previewCanvas.designStage:addNode({itemId="target",variantId="elite",subElement="elite"})
local okConn=previewCanvas.designStage:connect(eliteNode.id,"TOPRIGHT",firstNode.id,"portrait","TOPRIGHT",4,-2)
assert(okConn,"Sub-Element muss sich direkt an Sub-Element eines anderen Elements verbinden lassen")

-- Canvas click & drag with grid snap.
previewCanvas.designStage.gridSnap=8
local er=G.rect(eliteNode.frame)
previewCanvas.inspectClick((er.left+er.right)/2,(er.top+er.bottom)/2)
assert(previewCanvas.designStage.selectedId==eliteNode.id)
previewCanvas.inspectHover((er.left+er.right)/2+17,(er.top+er.bottom)/2)
previewCanvas.scripts.OnMouseUp(previewCanvas,"LeftButton")
assert((eliteNode.anchor.dx % 8)==0,"Raster-Snap muss beim Ziehen auf 8-UI-Schritte einrasten")

-- Export Design JSON, Export Lua code, Save to SavedVariables, clear & re-import JSON.
api.click("In DB speichern")
assert(S.storage.countDesigns()==1,"Design-Layout muss in SavedVariables gespeichert werden")
api.click("Design JSON")
local designJson=exportFrame.box:GetText()
assert(designJson:find('"type":"ForeverUIStudioDesign"',1,true) and designJson:find('"toSubElement":"portrait"',1,true))
api.click("Schließen")
api.click("Lua-Code")
assert(exportFrame.box:GetText():find("ApplyForeverUIDesign",1,true) and exportFrame.box:GetText():find('SetPoint("TOPRIGHT"',1,true))
api.click("Schließen")
api.click("Bühne leeren")
assert(#previewCanvas.designStage.nodes==0)
api.click("JSON importieren")
exportFrame.box:SetText(designJson)
exportFrame.applyButton.scripts.OnClick(exportFrame.applyButton)
assert(#previewCanvas.designStage.nodes==3,"JSON-Import muss alle 3 Bausteine und Verbindungen wiederherstellen")

-- Combat pauses Design Mode cleanly and restores on exit.
api.combat=true
win.scripts.OnEvent(win,"PLAYER_REGEN_DISABLED")
assert(not previewCanvas.designStage.root:IsShown())
api.combat=false
win.scripts.OnEvent(win,"PLAYER_REGEN_ENABLED")
assert(previewCanvas.designStage.root:IsShown())

-- Switch back to Inspector mode cleanly.
api.click("Inspektor")
api.flush()
assert(not previewCanvas.designStage.root:IsShown() and ruler:IsShown())

print(("OK: %d Varianten, %d Geometriefälle, JSON, Native-Edgecases, Canvas-Inspektor, Soll/Ist, Alpha-Paar, SavedVariables, Freier Frame/Picker, Design-Modus, Kampf und Interface-Sperre"):format(#examples,checks))
