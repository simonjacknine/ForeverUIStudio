local _,S=...
local L=S.L
local B={}
S.bbf=B

-- BBF changes the two Blizzard roots in place. Never switch its profile or
-- run its setup functions (some install hooks, reparent frames or reload).
local addon="BetterBlizzFrames"
local media="Interface\\AddOns\\BetterBlizzFrames\\media\\"
local labels={
    classic=L("Classic"), ["classic-hd"]=L("Classic HD"), ["classic-big"]=L("Classic · Big health bar"),
    elite=L("Classic · Elite"), rare=L("Classic · Rare"), rareelite=L("Classic · Rare elite"),
    portraitless=L("No portrait"), pixel=L("Pixel border"), mini=L("Mini"),
    big=L("Forever · Big health bar"), ["no-mana"]=L("Forever · No mana"),
    retail=L("Retail"), ["retail-big"]=L("Retail · Big health bar"), ["retail-no-mana"]=L("Retail · No mana"),
    prepatch=L("Retail · Prepatch"), symmetric=L("Retail · Symmetric"),
    default="Forever",
}

local function loaded()
    return C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon)
        and type(BBF)=="table" and BBF.isForever~=false
end

function B.query(text)
    local first=text:lower():match("^%s*(%S+)")
    return first=="bbf" or first=="betterblizzframes"
end

-- Keep only the presentation flags for this unit, never the player's BBF database.
local function current(unit)
    local db=type(BetterBlizzFramesDB)=="table" and BetterBlizzFramesDB or {}
    local key=unit=="player" and "Player" or "Target"
    local style="default"
    if db["useMini"..key.."Frame"] then style="mini"
    elseif db.classicFrames then style=db.classicFramesHDTextures and "classic-hd" or "classic"
    elseif (db.noPortraitModes or db.noPortraitPixelBorder) and db["noPortrait"..key]~=false then
        style=db.noPortraitPixelBorder and "pixel" or "portraitless"
    elseif db.retailTextures then style=db.retailTexturesPrepatch and "prepatch" or "retail" end
    local big=db.bigHealthbars and not db.noPortraitPixelBorder and style~="mini"
        and ((unit=="player" and db.bigHealthbarPlayer~=false) or (unit=="target" and db.bigHealthbarTarget))
    return {unit=unit,style=style,live=true,bigHealthbar=big==true,
        hideMana=db["hideUnitFrame"..key.."Mana"]==true,
        symmetric=unit=="player" and (style=="retail" or style=="prepatch") and db.symmetricPlayerFrame==true}
end

-- Give anonymous BBF children stable names in the tree when BBF stores
-- them on their direct parent. Do not iterate arbitrary addon fields.
local keys={"ClassicFrame","noPortraitMode","bbfOverlayFrame","bbfName","compactRing","BBFHealthTextFrame",
    "Texture","Background","BgMask"}
function B.childKey(child)
    local owner=child:GetParent()
    if type(owner)~="table" or owner:IsForbidden() then return end
    for _,key in ipairs(keys) do
        local obj=rawget(owner,key)
        if not (issecretvalue and issecretvalue(obj)) and obj==child then return key end
    end
end

local function live(scene)
    assert(loaded(),L("Enable BetterBlizzFrames and reload the UI."))
    local unit=scene.item.bbfUnit
    if unit=="target" and not InCombatLockdown() and TargetFrame and not TargetFrame:IsForbidden()
        and not TargetFrame:IsVisible() then error(L("Select a target or choose a BBF sample."),0) end
    S.captureNative(scene)
    scene.sample.betterBlizzFrames=current(unit)
    scene.variant.label=L("Live · ")..labels[scene.sample.betterBlizzFrames.style]
end

function B.initialVariant(item)
    -- A fixed sample is useful even with no target. Explicit Live selections
    -- never silently replace the requested measurement with a sample.
    if item.bbfUnit=="target" and not InCombatLockdown() then
        local ok,visible=pcall(function() return TargetFrame and not TargetFrame:IsForbidden() and TargetFrame:IsVisible() end)
        if not ok or not visible then return 2 end
    end
    return 1
end

-- All fixed samples use private Studio objects, never the actual unit frames.
-- Texture files are looked up in the player's installed copy of BBF.
local function art(s,path,w,h,x,y,coords,id)
    local t=s.root:CreateTexture(nil,"ARTWORK")
    local asset=type(path)=="number" and "file:"..path or "path:"..path
    assert(t:SetTexture(path)~=false,L("Missing BBF texture: ")..path)
    if coords then t:SetTexCoord(unpack(coords)) end
    t:SetSize(w,h)
    t:SetSnapToPixelGrid(false)
    t:SetTexelSnappingBias(0)
    s.resources[asset]=type(path)=="number" and {type="file",id=path} or {type="filePath",path=path}
    s.resources[asset].texCoords=coords
    return s:place(id or "border",t,asset,"texture","TOPLEFT",nil,"TOPLEFT",x,-y)
end

local function portrait(s,x,y,size)
    local t=s.root:CreateTexture(nil,"BACKGROUND")
    t:SetSize(size,size)
    SetPortraitTextureFromCreatureDisplayID(t,892)
    s.resources.portrait={type="creatureDisplayID",id=892,verification="Nicht verifiziert"}
    s.sample.displayID=892
    s:place("portrait",t,"portrait","texture","TOPLEFT",nil,"TOPLEFT",x,-y,true)
    s:mask("portraitMask",t,"CircleMask",size,size,"portrait","CENTER",0,0)
end

local function bar(s,id,x,y,w,h,relative)
    local player=s.item.bbfUnit=="player"
    local base="UI-HUD-UnitFrame-"..(player and "Player" or "Target").."-PortraitOn-Bar-"
    local value=id=="health" and 64 or 38
    s.sample[id]=value
    local fill=s:bar(id,base..(id=="health" and "Health" or "Mana"),w,h,value,
        "TOPLEFT",relative,"TOPLEFT",x,-y,true)
    fill:SetSnapToPixelGrid(false)
    return fill
end

local function fileMask(s,id,fill,path,relative,w,h)
    local mask=s.root:CreateMaskTexture()
    assert(mask:SetTexture(path,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")~=false,L("Missing BBF texture: ")..path)
    mask:SetSize(w,h)
    local asset="path:"..path
    s.resources[asset]={type="filePath",path=path}
    s:place(id.."Mask",mask,asset,"mask","TOPLEFT",relative,"TOPLEFT",0,0)
    s.parts[#s.parts].maskOwner=id
    fill:AddMaskTexture(mask)
end

local function name(s,x,y,w)
    local text=s.item.bbfUnit=="player" and "Feron" or L("Shadowclaw")
    s.sample.name=text
    s:font("name","GameFontNormalSmall",text,w,12,"CENTER","TOPLEFT",nil,"TOPLEFT",x,-y,true)
end

local function classic(s,id,player)
    local big=id=="classic-big"
    local file="Original\\UI-TargetingFrame"..(({elite="-Elite",rare="-Rare",rareelite="-Rare-Elite"})[id] or "")
    if big then file="UI-TargetingFrame-Retail"
    elseif id=="classic-hd" then file="MoTextures\\UI-TargetingFrame-NoLevel" end
    portrait(s,player and 26 or 147,player and 23 or 22,62)
    art(s,media.."classicTextures\\"..file..".png",232,100,player and -19 or 20,8,
        player and {1,.09375,0,.78125} or {.09375,1,0,.78125})
    local x=player and 87 or 26
    local hp=bar(s,"health",x,big and 31 or 50,120,big and 29 or 10)
    local mp=bar(s,"mana",player and 87 or 25,60,player and 122 or 120,12)
    fileMask(s,"health",hp,media.."masks\\frameMask.png","health",120,big and 29 or 10)
    fileMask(s,"mana",mp,media.."masks\\frameMask.png","mana",120,12)
    name(s,x,big and 17 or 34,120)
    local cx=player and 34.5 or 199.5
    if id=="classic-hd" then
        local w=player and 33.5 or 33
        art(s,media.."classicTextures\\MoTextures\\lvlring.png",w,31,cx-w/2-(player and 0 or .5),58.5,nil,"levelCircle")
    end
    s.sample.level=30
    s:font("level","GameFontNormalSmall","30",25,12,"CENTER","CENTER",nil,"TOPLEFT",cx,-74.5)
end

local function portraitless(s,pixel,player)
    local x=player and 85 or 23
    if pixel then
        local sizes=BBF.PixelBorderDefaults and BBF.PixelBorderDefaults.Main
        local width,height,mana=130,22,8
        if sizes then width,height,mana=sizes.HealthWidth,sizes.HealthHeight,sizes.ManaHeight end
        x=player and 86 or 232-86-width
        local t=s.root:CreateTexture(nil,"BACKGROUND")
        t:SetSize(width+2,height+mana+3)
        t:SetColorTexture(0,0,0,1)
        s.resources.black={type="color",value="Color-000000ff"}
        s:place("border",t,"black","texture","TOPLEFT",nil,"TOPLEFT",x-1,-40)
        bar(s,"health",x,41,width,height)
        bar(s,"mana",x,42+height,width,mana)
        name(s,x,26,width)
    else
        art(s,media.."foreverTextures\\PortraitOff-Large.png",254,46,player and 20 or -42,38,
            not player and {1,0,0,1} or nil)
        bar(s,"health",x,40,126,20)
        bar(s,"mana",player and 83 or 16,60,player and 127 or 137,11)
        name(s,x,25,126)
    end
end

local function forever(s,big,player)
    portrait(s,player and 24 or 148,player and 19 or 16.5,60)
    local suffix=big and "BigHealthbar" or "NoMana"
    art(s,media.."foreverTextures\\Player-PortraitOn-"..suffix..".png",198,71,player and 17 or 18,
        player and 14.5 or 12.5,not player and {1,0,0,1} or nil)
    local hp=bar(s,"health",player and 87 or (big and 21 or 20),player and (big and 28.5 or 40) or (big and 26 or 38),
        player and 124 or (big and 126 or 128),big and (player and 32 or 32.5) or 38)
    local mw=big and (player and 129 or 129.5) or (player and 128 or 131)
    s:mask("healthMask",hp,"UI-HUD-UnitFrame-Player-PortraitOn-Bar-Health-Mask",mw,big and 79 or 60,
        "health","TOPLEFT",big and not player and -1 or -2,big and (player and 23.5 or 23) or 11)
    if big then bar(s,"mana",player and 87 or 17,player and 61 or 60,player and 124 or 134,10) end
    name(s,player and 87 or 21,big and 12 or 24,120)
end

-- Use BBF's own slot geometry and mask names for the installed texture set.
-- These are plain data tables. Its UI setters also touch live bars and hooks.
local function retail(s,id,player)
    local flip=id=="symmetric"
    local kind=player and not flip and "Player" or "Target"
    local pre=id=="prepatch"
    local folder=pre and "prepatchTextures\\" or "retailTextures\\"
    local suffix=id=="retail-big" and "-BigHealthbar" or id=="retail-no-mana" and "-NoMana" or ""
    local slots=pre and BBF.PrepatchSlots or BBF.RetailSlots
    local slot=slots and slots[kind..suffix]
    assert(slot and slot.health and slot.masks,L("This sample requires a newer BetterBlizzFrames version."))
    local path,coords
    if suffix~="" then path=media..folder..kind..suffix..".png"
    elseif pre then path=media..folder..kind.."-PortraitOn.png"
    else
        local uv=BBF.RetailArtCoords and BBF.RetailArtCoords[kind.."-PortraitOn"]
        assert(uv,L("This sample requires a newer BetterBlizzFrames version."))
        path=uv[1]
        coords={uv[4],uv[5],uv[6],uv[7]}
        if flip then coords[1],coords[2]=coords[2],coords[1] end
    end
    local w,h=slot.width,slot.height
    local x,y=(232-w)/2,(100-h)/2
    portrait(s,player and 24 or 148,19,player and 60 or 58)
    art(s,path,w,h,x,y,coords)
    for _,key in ipairs({"health","mana"}) do
        local pt=slot[key]
        if pt then
            local dx=flip and w-pt[1]-pt[3] or pt[1]
            local fill
            -- Default mana fills bleed past the slot. The frame mask clips them.
            if key=="mana" and pt[1]==68 and pt[2]==47 and pt[3]==124 and pt[4]==10 then
                fill=bar(s,key,83,61,128,11)
            elseif key=="mana" and pt[1]==2.5 and pt[2]==44.5 and pt[3]==134 and pt[4]==10 then
                if flip then fill=bar(s,key,74,60,138,12) else fill=bar(s,key,15,60.5,149,11) end
            else
                fill=bar(s,key,dx,pt[2],pt[3],pt[4],"border")
            end
            local file=slot.masks[key..(flip and "F" or "")]
            if file then
                local shared=file:match("^retail:(.+)")
                local dir=shared and "retailTextures\\" or folder
                fileMask(s,key,fill,media..dir..(shared or file)..".png","border",w,h)
            end
        end
    end
    name(s,player and 87 or 21,y+slot.health[2]-14,120)
end

local function sample(s,v)
    assert(loaded(),L("Enable BetterBlizzFrames and reload the UI."))
    local unit,id=s.item.bbfUnit,v.id
    local player=unit=="player"
    s.root:SetSize(232,100)
    s.sample={betterBlizzFrames={unit=unit,live=false,style=id}}
    if id=="mini" then
        portrait(s,player and 24 or 148,19,58)
        s:texture("border","Map_Faction_Ring","ARTWORK",1,71,70,"CENTER","portrait","CENTER",player and 0 or 1,-2)
        name(s,player and 8 or 132,2,90)
    elseif id=="pixel" or id=="portraitless" then portraitless(s,id=="pixel",player)
    elseif id=="big" or id=="no-mana" then forever(s,id=="big",player)
    elseif id:match("^retail") or id=="symmetric" or id=="prepatch" then retail(s,id,player)
    else classic(s,id,player) end
end

local function makeItem(unit,version)
    local player=unit=="player"
    local native=player and "PlayerFrame" or "TargetFrame"
    local id=player and "bbfPlayer" or "bbfTarget"
    local liveLabel=L("Live · ")..labels[current(unit).style]
    local variants={{id="native",label=liveLabel,exportLabel="BBF · Live",isNative=true,capture=live}}
    local function add(key)
        local text=labels[key]
        variants[#variants+1]={id=key,label=L("Sample · ")..text,exportLabel="BBF · Beispiel · "..S.schemaText(text)}
    end
    add("classic")
    add("classic-hd")
    add("classic-big")
    if not player then add("elite") add("rare") add("rareelite") end
    add("portraitless")
    add("pixel")
    add("mini")
    add("big")
    add("no-mana")
    local kind=player and "Player" or "Target"
    local slots,coords=BBF.RetailSlots,BBF.RetailArtCoords
    if slots and coords then
        if slots[kind] and coords[kind.."-PortraitOn"] then add("retail") end
        if slots[kind.."-BigHealthbar"] then add("retail-big") end
        if slots[kind.."-NoMana"] then add("retail-no-mana") end
        if BBF.PrepatchSlots and BBF.PrepatchSlots[kind] then add("prepatch") end
        if player and slots.Target and coords["Target-PortraitOn"] then add("symmetric") end
    end
    S.nativeRoots[id]=native
    return {id=id,native=native,label="BBF · "..native,addon=addon,bbfUnit=unit,hud=true,
        templates={},variants=variants,build=sample,
        sources={addon=addon,version=version,repository="https://github.com/Bodify/BetterBlizzFrames",
            files={"forever/BetterBlizzFrames.lua","forever/modules/camelotFrames.lua","forever/modules/classicFrames.lua","forever/modules/noPortrait.lua",
                "forever/modules/retailTextures.lua","forever/modules/healthbarLayouts.lua",
                "forever/modules/bigPlayerHealthbar.lua","shared/pixelBorderLayout.lua"}}}
end

-- Register before the generated Blizzard catalog so design import, projects,
-- batch export and favorites resolve stable IDs without shadowing PlayerFrame.
function B.register()
    if B.filter then return end
    B.filterIndex=#S.filters+1
    if not loaded() then return end
    local version=C_AddOns.GetAddOnMetadata and C_AddOns.GetAddOnMetadata(addon,"Version")
    B.filter=B.filterIndex
    S.filters[B.filter]=addon
    for _,unit in ipairs({"player","target"}) do
        B[unit]=#S.items+1
        S.items[B[unit]]=makeItem(unit,version)
    end
end

-- A saved project remains usable after BBF has been disabled. Its missing
-- sources are handled by the normal project loader.
function B.restoreFilter(index)
    if not B.filter and index==B.filterIndex then return 1 end
    return index
end
