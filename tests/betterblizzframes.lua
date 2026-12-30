-- Simulate the Forever client and BBF's public data. No BBF scripts or assets are bundled.
local function boot(enabled,locale)
    local api=dofile("tests/client.lua")
    function GetLocale() return locale end
    ForeverUIStudioDB,ForeverUIStudioWindow,PlayerFrame,TargetFrame=nil,nil,nil,nil
    C_AddOns={
        IsAddOnLoaded=function(key) return enabled and key=="BetterBlizzFrames" end,
        GetAddOnMetadata=function(key,field)
            if key=="BetterBlizzFrames" and field=="Version" then return "2.2.5" end
        end,
        IsAddOnLoadOnDemand=function() return false end,
        LoadAddOn=function() error("Should not load any addon") end
    }
    local S={}
    for file in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
        if file:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..file))("ForeverUIStudio",S) end
    end
    S.initializeCatalog()
    return api,S
end

BetterBlizzFramesDB={classicFrames=true,classicFramesHDTextures=true,privateData="never export me"}
BBF={isForever=true}
local _,absent=boot(false,"deDE")
assert(not absent.bbf.filter and #absent.searchItems("BBF",1)==0 and absent.catalogStart==7)
local oldPrint,notice=print
print=function(msg) notice=msg end
SlashCmdList.FOREVERUISTUDIO("bbf player")
print=oldPrint
assert(not ForeverUIStudioWindow and notice:find("Aktiviere BetterBlizzFrames",1,true))

local function unit(path)
    local root=CreateFrame("Frame",path,UIParent)
    root:SetSize(232,100)
    root:SetPoint("CENTER")
    local function add(p,k,src,asset)
        local tex=p:CreateTexture()
        tex:SetSize(90,30)
        tex:SetPoint("TOPLEFT",p,"TOPLEFT",2,-4)
        tex.key,tex.sourceLocation=k,src
        tex:SetTexture(asset)
        return tex
    end
    add(root,"Base",nil,12)
    local src="Interface\\AddOns\\BetterBlizzFrames\\forever\\modules\\classicFrames.lua"
    local layer=CreateFrame("Frame",nil,root)
    layer.sourceLocation=src
    layer:SetAllPoints(root)
    root.ClassicFrame=layer
    layer.Texture=add(layer,nil,src,"Interface\\AddOns\\BetterBlizzFrames\\media\\classicTextures\\Original\\UI-TargetingFrame.png")
    add(layer,"Unused",src,45):Hide()
    add(root,"Unrelated","Interface/AddOns/OtherAddon/Unit.lua",34)
    add(root,"Impostor","Interface/AddOns/BetterBlizzFramesExtra/X.lua",35)
    local portrait=add(root,"PlayerPortrait",nil,nil)
    if path=="TargetFrame" then
        local container=CreateFrame("Frame",nil,root)
        container:SetAllPoints(root)
        container.key="TargetFrameContainer"
        portrait:SetParent(container)
        portrait.key="Portrait"
    end
    return root
end

local function capture(S,canvas,item,variant)
    local scene=S.newScene(canvas,item,variant)
    scene.inspect=true
    (variant.capture or item.build)(scene,variant)
    scene:center()
    return scene,S.profile(scene,canvas)
end

-- Older builds lacking retail slot tables still support live captures.
local _,legacy=boot(true,"deDE")
for _,variant in ipairs(legacy.items[legacy.bbf.player].variants) do assert(variant.id~="retail") end
assert(legacy.items[legacy.bbf.player].variants[1].label=="Live · Klassisch HD")
assert(legacy.items[legacy.bbf.target].variants[2].label=="Beispiel · Klassisch")

local function makeSlots()
    local slots={}
    for _,kind in ipairs({"Player","Target"}) do
        for _,suffix in ipairs({"","-BigHealthbar","-NoMana"}) do
            local player=kind=="Player"
            local slot={width=player and 198 or 192,height=player and 71 or 67,
                health={player and 68 or 2.5,26,124,suffix=="" and 20 or 32},
                masks={health="base\\"..kind.."-HM",healthF="base\\Target-HMF"}}
            if suffix~="-NoMana" then slot.mana={player and 68 or 2,47,124,10} end
            slots[kind..suffix]=slot
        end
    end
    return slots
end
BBF.RetailSlots,BBF.PrepatchSlots=makeSlots(),makeSlots()
BBF.RetailArtCoords={["Player-PortraitOn"]={123,198,71,.1,.4,.1,.3},["Target-PortraitOn"]={123,192,67,.1,.4,.5,.7}}
BBF.PrepatchSlots.Player.masks.health="retail:base\\Player-HM"
BBF.PrepatchSlots.Target.masks.health="retail:base\\Target-HM"
BBF.PixelBorderDefaults={Main={HealthWidth=130,HealthHeight=22,ManaHeight=8}}
local api,S=boot(true,"enUS")
local B=S.bbf
local player,target=S.items[B.player],S.items[B.target]
local playerFrame,targetFrame=unit("PlayerFrame"),unit("TargetFrame")
local canvas=CreateFrame("Frame",nil,UIParent)
canvas:SetSize(970,550)
canvas:SetPoint("CENTER")
assert(S.filters[B.filter]=="BetterBlizzFrames" and #S.searchItems("",B.filter)==2)
assert(#S.searchItems("bbf",1)==2 and S.searchItems("BBF spieler",1)[1]==B.player)
assert(S.searchItems("BetterBlizzFrames ziel",1)[1]==B.target)
assert(#S.libraryRows(S.searchItems("",B.filter),"")==2)
assert(S.items[S.searchItems("PlayerFrame",1)[1]].id=="player")
assert(S.catalogItem("frame.PlayerFrame").id=="frame.PlayerFrame")
S.initializeCatalog()
S.refreshRuntimeCatalog()
assert(#S.searchItems("BBF",1)==2 and S.catalogStart==9)
local base=capture(S,canvas,S.items[1],S.items[1].variants[#S.items[1].variants])
assert(#base.parts==2 and not base.nodes["PlayerFrame.ClassicFrame.Texture"])
local live,p=capture(S,canvas,player,player.variants[1])
assert(#live.parts==3 and live.nodes["PlayerFrame.ClassicFrame.Texture"])
assert(not live.nodes["PlayerFrame.Unrelated"] and not live.nodes["PlayerFrame.Impostor"])
assert(p.profileId=="bbfPlayer.native" and p.nativeFrame=="PlayerFrame")
assert(p.sources.addon=="BetterBlizzFrames" and p.sources.version=="2.2.5")
assert(p.sample.betterBlizzFrames.style=="classic-hd" and p.sample.betterBlizzFrames.live)
assert(not S.json(p):find("never export",1,true))
local tree=S.inspection.tree(live,p)
assert(tree.byId["PlayerFrame.ClassicFrame.Texture"].parent=="PlayerFrame.ClassicFrame")
assert(tree.byId["PlayerFrame.ClassicFrame.Unused"].status=="muted")
assert(live.resources["portrait:player"].unit=="player")
local original=playerFrame.ClassicFrame.Texture
original.forbidden=true
player.variants[1].capture(live)
assert(live.partial and not live.nodes["PlayerFrame.ClassicFrame.Texture"])
original.forbidden=false
api.combat=true
assert(not pcall(player.variants[1].capture,live))
api.combat=false
local dbBefore=S.json(BetterBlizzFramesDB)
local profiles={}
for _,item in ipairs({player,target}) do
    for _,variant in ipairs(item.variants) do
        local scene,profile=capture(S,canvas,item,variant)
        local meta=profile.sample.betterBlizzFrames
        assert(meta.unit==item.bbfUnit and profile.widthUI>0 and profile.heightUI>0)
        assert(not profiles[profile.profileId] and profile.nativeFrame==item.native)
        profiles[profile.profileId]=true
        if not variant.isNative then
            assert(not meta.live and meta.style==variant.id and not profile.nativeHierarchy)
            assert(scene.nodes.border and scene.nodes.name)
            if variant.id=="mini" then assert(not scene.nodes.health and scene.nodes.portrait)
            else assert(scene.nodes.health and scene.nodes.health:GetValue()==64) end
            if variant.id=="pixel" or variant.id=="portraitless" then assert(not scene.nodes.portrait) end
            if variant.id:find("no-mana",1,true) then assert(not scene.nodes.mana) end
            if variant.id=="symmetric" then assert(scene.nodes.border.texCoord[1]>.3) end
            if variant.id=="prepatch" then assert(scene.nodes.healthMask.file:find("retailTextures",1,true)) end
        end
        assert(S.design.decodeJSON(S.json(profile)).profileId==profile.profileId)
        scene.root:Hide()
    end
end
assert(profiles["bbfPlayer.symmetric"] and profiles["bbfTarget.rareelite"] and not profiles["bbfTarget.symmetric"])
assert(S.json(BetterBlizzFramesDB)==dbBefore and playerFrame.ClassicFrame.Texture==original)
assert(original:IsShown() and original:GetParent()==playerFrame.ClassicFrame)
local stage=S.design.new(canvas)
stage:addNode({itemId=player.id,variantId="classic-hd"})
stage:addNode({itemId=target.id,variantId="pixel"})
stage:addNode({itemId=target.id,variantId="native",subElement="TargetFrame.ClassicFrame.Texture"})
local json=stage:exportJSON()
assert(stage:importJSON(json)==3 and stage.nodes[1].source.variantId=="classic-hd")
assert(stage.nodes[3].source.subElement=="TargetFrame.ClassicFrame.Texture")

local function open(args)
    SlashCmdList.FOREVERUISTUDIO(args)
    api.flush()
end
local function active()
    api.click("Copy JSON")
    local out
    for _,o in ipairs(api.objects) do if o.box and o:IsVisible() then out=o.box:GetText() break end end
    local profile=S.design.decodeJSON(assert(out))
    api.click("Close")
    return profile
end
open("bbf")
assert(api.findButton("BetterBlizzFrames"):IsVisible())
open("bbf player")
assert(active().profileId=="bbfPlayer.native")
api.click("Live · Classic HD")
for _,v in ipairs(api.lastMenu.items) do
    if v.text=="Sample · Mini" then v.click() api.flush() break end
end
assert(active().profileId=="bbfPlayer.mini")
targetFrame:Hide()
open("bbf target")
assert(active().profileId=="bbfTarget.classic")
open("bbf target live")
local hint=false
for _,o in ipairs(api.objects) do
    if o:IsVisible() and (o:GetText() or ""):find("Select a target",1,true) then hint=true end
end
assert(hint,"A missing target must not be exported as a live sample")
targetFrame:Show()
ForeverUIStudioWindow.scripts.OnEvent(ForeverUIStudioWindow,"PLAYER_TARGET_CHANGED")
api.flush()
assert(active().profileId=="bbfTarget.native")
BetterBlizzFramesDB={noPortraitModes=true,noPortraitPlayer=false,noPortraitPixelBorder=true,retailTextures=true}
open("bbf ziel live")
assert(active().sample.betterBlizzFrames.style=="pixel")
open("bbf spieler live")
assert(active().sample.betterBlizzFrames.style=="retail")
open("bbf target rareelite")
assert(active().profileId=="bbfTarget.rareelite")
assert(S.storage.loadSettings({item=1,variant=1}).item==B.target)
api.combat=true
open("bbf player")
assert(S.storage.db().settings.itemId==target.id)
print("OK: BetterBlizzFrames · optional loading, both live trees, samples, design and target changes")
