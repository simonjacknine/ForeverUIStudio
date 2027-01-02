local api=dofile("tests/client.lua")
function GetLocale() return "enUS" end
C_AddOns={
    IsAddOnLoaded=function(name) return name=="BetterBlizzFrames" end,
    IsAddOnLoadOnDemand=function() return false end,
    GetAddOnMetadata=function(name,key) if name=="BetterBlizzFrames" and key=="Version" then return "v2.2.5" end end,
}
local db={classicFrames=true}
BetterBlizzFramesDB=db
-- A small slice of BBF's public retail slot definitions. The test only supplies
-- art, never runs BBF's setup scripts or applies a profile to a live frame.
BBF={
    RetailArtCoords={
        ["Player-PortraitOn"]={4642466,198,71,0.0004882812,0.1938476562,0.1669921875,0.3056640625},
        ["Target-PortraitOn"]={4642466,192,67,0.0004882812,0.1879882812,0.4404296875,0.5712890625},
    },
    RetailSlots={
        Player={width=198,height=71,health={68,26,124,20},mana={68,47,124,10},masks={health="base\\Player-HM",mana="base\\Player-MM"}},
        Target={width=192,height=67,health={2.5,23.5,127,20},mana={2.5,44.5,134,10},masks={health="base\\Target-HM",mana="base\\Target-MM"}},
    },
    PixelBorderDefaults={Main={HealthWidth=130,HealthHeight=22,ManaHeight=8}},
}
local slots=BBF.RetailSlots
slots.Target.masks.healthF,slots.Target.masks.manaF="base\\Target-HMF","base\\Target-MMF"
BBF.PrepatchSlots={}
for _,kind in ipairs({"Player","Target"}) do
    local base=slots[kind]
    local pre={health="retail:"..base.masks.health,mana="retail:"..base.masks.mana}
    BBF.PrepatchSlots[kind]={width=base.width,height=base.height,health=base.health,mana=base.mana,masks=pre}
    slots[kind.."-BigHealthbar"]={width=base.width,height=base.height,mana=base.mana,
        health=kind=="Player" and {60.5,14,131.5,32} or {2.5,11.5,131,32},
        masks={health=kind.."-BigHealthbar-HM",mana=base.masks.mana}}
    slots[kind.."-NoMana"]={width=base.width,height=base.height,masks={health=kind.."-NoMana-HM"},
        health=kind=="Player" and {68,26,124,31} or {2.5,23.5,134,31}}
end
local S={}
for line in io.lines("ForeverUIStudio/ForeverUIStudio.toc") do
    if line:match("%.lua$") then assert(loadfile("ForeverUIStudio/"..line))("ForeverUIStudio",S) end
end
local function makeUnit(name)
    local f=CreateFrame("Frame",name,UIParent)
    f:SetSize(232,100)
    f:SetPoint("CENTER")
    local function texture(parent,key,asset)
        local t=parent:CreateTexture()
        t.key=key
        t:SetAllPoints(parent)
        t:SetTexture(asset)
        return t
    end
    texture(f,"Base",901)
    f.ClassicFrame=CreateFrame("Frame",nil,f)
    f.ClassicFrame.sourceLocation="@Interface\\AddOns\\BetterBlizzFrames\\forever\\modules\\classicFrames.lua:571"
    f.ClassicFrame:SetAllPoints(f)
    f.ClassicFrame.Texture=texture(f.ClassicFrame,"Texture","Interface\\AddOns\\BetterBlizzFrames\\media\\classicTextures\\Original\\UI-TargetingFrame.png")
    f.ClassicFrame.Texture.sourceLocation="Interface/AddOns/BetterBlizzFrames/forever/modules/classicFrames.lua:580"
    texture(f,"Other",902).sourceLocation="Interface/AddOns/BetterBlizzFramesExtra/plugin.lua:1"
    texture(f.ClassicFrame,"Foreign",903).sourceLocation="Interface/AddOns/OtherAddon/test.lua:3"
    return f
end
local player,target=makeUnit("PlayerFrame"),makeUnit("TargetFrame")
S.initializeCatalog()
local results=S.searchItems("betterblizzframes",1)
assert(#results==2,"Studio should list both BBF unit frames")
local function lookup(unit)
    local found=S.searchItems("bbf "..unit,1)
    assert(#found==1,unit)
    return S.items[found[1]]
end
local function variant(item,id)
    if item.bbfUnit then id=S.bbf.styleId(id) end
    for _,v in ipairs(item.variants) do if v.id==id then return v end end
    error("Missing "..item.label.." variant "..id)
end
local function build(item,id)
    local v=variant(item,id)
    local scene=S.newScene(UIParent,item,v)
    scene.inspect=true
    local render=v.capture or item.build
    render(scene,v)
    scene:center()
    return scene,S.profile(scene,UIParent)
end
local function live()
    local _,stock=build(S.items[1],"native")
    assert(#stock.regions==1 and stock.resources["file:901"])
    for _,unit in ipairs({"player","target"}) do
        local item=lookup(unit)
        local _,p=build(item,"native")
        assert(p.nativeFrame==(unit=="player" and "PlayerFrame" or "TargetFrame"))
        assert(#p.regions==2 and p.resources["file:901"])
        assert(not p.resources["file:902"] and not p.resources["file:903"])
        assert(p.resources["path:"..player.ClassicFrame.Texture:GetTexture()])
        assert(p.sample.addon=="BetterBlizzFrames" and p.sample.addonVersion=="v2.2.5")
        assert(p.sample.mode=="live" and p.sample.style=="classic")
        local ids={}
        for _,n in ipairs(p.nativeHierarchy) do ids[n.id]=n end
        assert(ids[p.nativeFrame..".ClassicFrame.Texture"].parent==p.nativeFrame..".ClassicFrame")
    end
    target.ClassicFrame.Texture:SetTexture(904)
    local container=CreateFrame("Frame",nil,target)
    container.key="TargetFrameContainer"
    container:SetAllPoints(target)
    local portrait=container:CreateTexture()
    portrait.key="Portrait"
    portrait:SetAllPoints(container)
    portrait:SetTexCoord(1,0,1,1,0,0,0,1)
    local s,p=build(lookup("target"),"native")
    assert(p.resources["file:904"])
    local cloned=s.nodes["TargetFrame.TargetFrameContainer.Portrait"]
    assert(cloned:GetTexCoord()==1,"BBF's flipped target portrait lost its orientation")
    assert(player.ClassicFrame:GetParent()==player and target.ClassicFrame:GetParent()==target)
    assert(BetterBlizzFramesDB==db and db.classicFrames)
end
live()
print("OK: BetterBlizzFrames live imports and addon isolation")

local function presets()
    target:Hide()
    for _,unit in ipairs({"player","target"}) do
        local item=lookup(unit)
        assert(#item.variants==(unit=="player" and 20 or 19))
        local classic,profile=build(item,"classic")
        assert(profile.sample.mode=="preview" and profile.sample.style=="classic")
        assert(classic.nodes.border:GetTexture():find("classicTextures\\Original\\UI-TargetingFrame.png",1,true))
        assert(classic.nodes.health:GetHeight()==10 and classic.nodes.health:GetWidth()==120)
        local a,b=classic.nodes.border:GetTexCoord()
        assert((a>b)==(unit=="player"),"BBF classic frame orientation")
        assert(build(item,"classicHD").nodes.levelCircle:GetTexture():find("lvlring.png",1,true))
        assert(build(item,"classicBig").nodes.health:GetHeight()==29)
        assert(build(item,"classicHDLarge").nodes.health:GetHeight()==29)
        assert(build(item,"rareElite").nodes.border:GetTexture():find("Rare-Elite.png",1,true))
        assert(build(item,"big").nodes.health:GetHeight()==(unit=="player" and 24 or 25))
        assert(build(item,"xl").nodes.health:GetHeight()==(unit=="player" and 32 or 32.5))
        assert(not build(item,"noMana").nodes.mana)
        assert(not build(item,"noPortrait").nodes.portrait)
        assert(not build(item,"noPortraitBig").nodes.mana)
        local pixel=build(item,"pixel")
        assert(pixel.nodes.health:GetWidth()==130)
        pixel.root:SetScale(2)
        pixel:center()
        assert(pixel.nodes.border:GetWidth()==131,"The pixel outline should remain one physical pixel thick")
        assert(build(item,"retail").nodes.border:GetTexture()==4642466)
        assert(build(item,"prepatch").nodes.border:GetTexture():find("prepatchTextures",1,true))
        for _,v in ipairs(item.variants) do
            if not v.isNative then
                local s,p=build(item,v.id)
                assert(p.widthUI>0 and p.heightUI>0 and #p.regions>=(v.id=="mini" and 4 or 5))
                assert(p.profileId==item.id.."."..v.id and p.sample.unit==unit)
                assert(S.design.decodeJSON(S.json(p)).sample.mode=="preview")
                if arg[1]=="--media" then
                    for _,r in pairs(s.resources) do
                        if r.path and r.path:find("BetterBlizzFrames",1,true) then
                            local f=assert(io.open(arg[2]..r.path:match("BetterBlizzFrames(.*)"),"rb"))
                            assert(f:read(8)=="\137PNG\r\n\26\n")
                            f:close()
                        end
                    end
                end
            end
        end
    end
    assert(not target:IsShown() and db.classicFrames and not db.noPortraitModes)
end
presets()
print("OK: BBF style previews for both units without a target")

local function command(args)
    SlashCmdList.FOREVERUISTUDIO(args)
    api.flush()
end
local function profile()
    api.click("Copy JSON")
    for _,obj in ipairs(api.objects) do
        if obj.box and obj:IsVisible() then
            local p=S.design.decodeJSON(obj.box:GetText())
            api.click("Close")
            return p
        end
    end
    error("Missing inspector export")
end
local function choose(current,nextLabel)
    api.click(current)
    for _,choice in ipairs(api.lastMenu.items) do
        if choice.text==nextLabel then choice.click() api.flush() return end
    end
    error(nextLabel)
end
local function workflow()
    api.combat=true
    command("bbf")
    assert(not ForeverUIStudioWindow)
    api.combat=false
    command("bbf")
    local p=profile()
    assert(p.profileId=="bbfPlayer.native",p.profileId)
    command("bbf target")
    local t=profile()
    assert(t.profileId=="bbfTarget.classic","No target should offer a labeled preset")
    assert(t.reference.pixelRange.left>=p.reference.pixelRange.right,"Both unit frames should be visible side by side")
    local classic="Sample · Classic"
    local native="Live · Classic"
    choose(classic,native)
    assert(profile().profileId=="bbfTarget.classic","Failed live capture should preserve the preset")
    target:Show()
    choose(classic,native)
    assert(profile().resources["file:904"])
    target:Hide()
    api.click("Measure again")
    assert(profile().stale)
    choose(native,"Sample · Classic HD")
    assert(profile().profileId=="bbfTarget.classic-hd")
    command("BBF PLAYER XL")
    assert(profile().profileId=="bbfPlayer.xl")
    command("bbf target rareelite")
    assert(profile().profileId=="bbfTarget.rareelite")
    assert(S.storage.db().settings.variantId=="rareelite")
    local index,j=S.workflows.resolve({id="bbfTarget",variant="classicHDLarge"},{bbfTarget=S.bbf.target})
    assert(index==S.bbf.target and S.items[index].variants[j].id=="classic-hd-large")
    S.storage.db().settings.variantId="rareElite"
    local saved=S.storage.loadSettings({item=1,variant=1})
    assert(saved.item==S.bbf.target and S.items[saved.item].variants[saved.variant].id=="rareelite")
    local designer=S.design.new(UIParent)
    designer:addNode({itemId="bbfTarget",variantId="rareElite"})
    designer:addNode({itemId="bbfPlayer",variantId="classicHD",subElement="health"})
    assert(designer:importJSON(designer:exportJSON())==2)
    assert(designer.nodes[1].partMap.border and designer.nodes[2].partMap.health)
    assert(designer.nodes[2].scene.variant.id=="classic-hd")
    assert(designer.nodes[1].partMap.border.obj:GetParent():GetFrameLevel()>designer.nodes[1].partMap.health.obj:GetFrameLevel())
    choose("BetterBlizzFrames","All")
    for _,obj in ipairs(api.objects) do
        if obj.item==1 and obj.stripe and obj:IsVisible() then obj:Click() api.flush() break end
    end
    assert(profile().profileId=="player.full")
    choose("Full bars","BBF · PlayerFrame")
    assert(profile().profileId=="bbfPlayer.xl","Open the selected BBF style directly from PlayerFrame")
    assert(db.classicFrames and not db.classicFramesHDTextures and not target:IsShown())
end
workflow()
print("OK: BBF inspector commands, fallback, live updates and presets")
