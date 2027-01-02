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
    ["classic-hd-large"]=L("Classic HD · Big health bar"), xl=L("Forever · XL health bar"),
    ["portraitless-big"]=L("No portrait · Big health bar"),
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
    "Texture","Background","BgMask","HDLevelCircle"}
function B.childKey(child)
    local owner=child:GetParent()
    if type(owner)~="table" or owner:IsForbidden() then return end
    for _,key in ipairs(keys) do
        local obj=rawget(owner,key)
        if not (issecretvalue and issecretvalue(obj)) and obj==child then return key end
    end
end

-- Earlier Studio projects and shortcuts use camel-case BBF style names.
local aliases={classichd="classic-hd",classicbig="classic-big",classichdlarge="classic-hd-large",
    nomana="no-mana",noportrait="portraitless",noportraitbig="portraitless-big",live="native"}
function B.styleId(id)
    if type(id)~="string" then return id end
    return aliases[id:lower()] or id:lower()
end

function B.variant(index,style)
    local item=S.items[index]
    if not style or style=="" then return B.initialVariant(item) end
    local id=B.styleId(style)
    for i,v in ipairs(item.variants) do if v.id==id then return i end end
end

local function metadata(s,flags)
    local data=s.sample
    data.betterBlizzFrames=flags
    data.addon,data.addonVersion,data.unit=addon,s.item.sources.version,flags.unit
    data.mode,data.style=flags.live and "live" or "preview",flags.style
    data.bigHealthbar=flags.bigHealthbar
end

local function live(scene)
    assert(loaded(),L("Enable BetterBlizzFrames and reload the UI."))
    local unit=scene.item.bbfUnit
    if unit=="target" and not InCombatLockdown() and TargetFrame and not TargetFrame:IsForbidden()
        and not TargetFrame:IsVisible() then error(L("Select a target or choose a BBF sample."),0) end
    S.captureNative(scene)
    metadata(scene,current(unit))
    scene.variant.label=L("Live · ")..labels[scene.sample.betterBlizzFrames.style]
end

function B.initialVariant(item)
    -- A fixed sample is useful even with no target. Explicit Live selections
    -- never silently replace the requested measurement with a sample.
    if item.bbfUnit and not InCombatLockdown() then
        local ok,visible=pcall(function()
            local frame=_G[item.native]
            return frame and not frame:IsForbidden() and frame:IsVisible()
        end)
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

local layoutMask
local function portrait(s,x,y,size,mask)
    local t=s.root:CreateTexture(nil,"BACKGROUND")
    t:SetSize(size,size)
    SetPortraitTextureFromCreatureDisplayID(t,892)
    s.resources.portrait={type="creatureDisplayID",id=892,verification="Nicht verifiziert"}
    s.sample.displayID=892
    s:place("portrait",t,"portrait","texture","TOPLEFT",nil,"TOPLEFT",x,-y,true)
    if mask then layoutMask(s,"portrait",t,mask)
    else s:mask("portraitMask",t,"CircleMask",size,size,"portrait","CENTER",0,0) end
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

local function fileMask(s,id,fill,path,relative,w,h,x,y)
    local mask=s.root:CreateMaskTexture()
    assert(mask:SetTexture(path,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")~=false,L("Missing BBF texture: ")..path)
    mask:SetSize(w,h)
    local asset="path:"..path
    s.resources[asset]={type="filePath",path=path}
    s:place(id.."Mask",mask,asset,"mask","TOPLEFT",relative,"TOPLEFT",x or 0,-(y or 0))
    s.parts[#s.parts].maskOwner=id
    fill:AddMaskTexture(mask)
end

local function name(s,x,y,w)
    local text=s.item.bbfUnit=="player" and "Feron" or L("Shadowclaw")
    s.sample.name=text
    s:font("name","GameFontNormalSmall",text,w,12,"CENTER","TOPLEFT",nil,"TOPLEFT",x,-y,true)
end

local hud="UI-HUD-UnitFrame-"
local hpMask=hud.."Player-PortraitOn-Bar-Health-Mask"
local frameMask=media.."masks\\frameMask.png"
-- Rectangles are x, y (down from the top left), width, height. Mask
-- rectangles can be relative to a different region, e.g. the retail art.
local function classic(player,v)
    local file="classicTextures\\"
    if v.hd then file=file.."MoTextures\\UI-TargetingFrame-NoLevel"
    elseif v.big then file=file.."UI-TargetingFrame"
    else file=file.."Original\\UI-TargetingFrame"..(v.dragon and "-"..v.dragon or "") end
    local x=player and 87 or 26
    local h=v.big and 29 or 10
    return {
        art=media..file..(v.big and "-Retail" or "")..".png",
        border={player and -19 or 20,8,232,100},
        uv=player and {1,.09375,0,.78125} or {.09375,1,0,.78125},
        portrait={player and 26 or 147,player and 23 or 22,62,62},
        portraitMask={"Interface\\CHARACTERFRAME\\TempPortraitAlphaMask",0,0,62,62},
        health={x,60-h,120,h},healthMask={frameMask,0,0,120,h},
        mana={player and 87 or 19,60,player and 122 or 132,12},
        manaMask={frameMask,player and 0 or 1,0,player and 120 or 132,12},
        level={player and 34.5 or 199.5,74.5},hd=v.hd,
    }
end

local function forever(player,v)
    local small=v.id=="big"
    local noMana=v.id=="no-mana"
    local suffix=noMana and "-NoMana" or (small and "-BigHealthbar-Reduced" or "-BigHealthbar")
    local hp,mask
    if noMana then
        hp=player and {87,40,124,38} or {20,38,128,38}
        mask={hpMask,-2,-11,player and 128 or 131,60}
    elseif small then
        hp=player and {87,36,124,24} or {21,34,126,25}
        mask={hpMask,player and -2 or -1,player and -18 or -17.5,player and 129 or 129.5,60}
    else
        hp=player and {87,28.5,124,32} or {21,26,126,32.5}
        mask={hpMask,player and -2 or -1,player and -23.5 or -23,player and 129 or 129.5,79}
    end
    return {
        art=media.."foreverTextures\\Player-PortraitOn"..suffix..".png",
        border={player and 17 or 18,player and 14.5 or 12.5,198,71},
        uv=not player and {1,0,0,1},
        portrait=player and {24,19,60,60} or {148,16.5,60,60},
        portraitMask={hud.."Player-Portrait-Mask",0,0,60,60},
        health=hp,healthMask=mask,
        mana=not noMana and (player and {86,61.5,125.5,11} or {16,59,136,11}),
        manaMask=player and {hud.."Player-PortraitOn-Bar-Mana-Mask",-2,-3,129.5,17}
            or {hud.."Target-PortraitOn-Bar-Mana-Mask",-61.5,-3,259.5,17},
    }
end

local function compact(player,v)
    if v.id=="pixel" then
        local main=BBF and BBF.PixelBorderDefaults and BBF.PixelBorderDefaults.Main
        local w,h,m=main and main.HealthWidth or 130,main and main.HealthHeight or 22,main and main.ManaHeight or 8
        local x=player and 86 or 146-w
        return {health={x,41,w,h},mana={x,42+h,w,m},pixel=true,compact=true}
    end
    local mask="interface/hud/uipartyframeportraitoff"
    local hm=player and {mask.."healthmask",-33,-9,190,36} or {mask.."healthmask",-35,-5,193,30}
    if v.big then hm=player and {hpMask,-3,-21,132,73} or {hpMask,-2,-19,130.5,70} end
    return {
        art=media.."foreverTextures\\PortraitOff-Large"..(v.big and "-Unified" or "")..".png",
        border={player and 20 or -42,38,254,46},uv=not player and {1,0,0,1},
        health={player and 85 or 23,40,player and 124 or 126,v.big and (player and 30 or 31) or 20},
        healthMask=hm,mana=not v.big and (player and {83,60,127,11} or {16,60,137,11}),
        manaMask={mask.."manamask",-31,-7,190,28},compact=true,
    }
end

layoutMask=function(s,id,owner,r)
    if not r then return end
    local path,x,y,w,h=unpack(r)
    if path:sub(1,#hud)==hud then
        s:mask(id.."Mask",owner,path,w,h,id,"TOPLEFT",x,-y,id)
    else
        fileMask(s,id,owner,path,id,w,h,x,y)
    end
end

local function framed(s,v,player)
    local layout=v.layout(player,v)
    if layout.portrait then
        local p=layout.portrait
        portrait(s,p[1],p[2],p[3],layout.portraitMask)
    end
    if layout.art then
        local r=layout.border
        local t=art(s,layout.art,r[3],r[4],r[1],r[2],layout.uv)
        if layout.hd then t:SetDesaturation(1) end
    end
    for _,key in ipairs({"health","mana"}) do
        local r=layout[key]
        if r then
            local fill=bar(s,key,r[1],r[2],r[3],r[4])
            layoutMask(s,key,fill,layout[key.."Mask"])
        end
    end
    local hp=layout.health
    if layout.pixel then
        local bg=s.root:CreateTexture(nil,"BACKGROUND")
        bg:SetColorTexture(0,0,0,1)
        s.resources.black={type="color",value="Color-000000ff"}
        s:place("border",bg,"black","texture","CENTER","health","CENTER",0,-(layout.mana[4]+1)/2)
        function s:onScale()
            local pad=2*PixelUtil.GetPixelToUIUnitFactor()/self.root:GetEffectiveScale()
            self.nodes.border:SetSize(hp[3]+pad,hp[4]+layout.mana[4]+1+pad)
        end
        s:onScale()
    end
    local cx,cy
    if layout.compact then
        cx,cy=player and 201 or 29,33
    elseif layout.level then
        cx,cy=unpack(layout.level)
        if layout.hd then
            local w=player and 33.5 or 33
            art(s,media.."classicTextures\\MoTextures\\lvlring.png",w,31,cx-w/2-(player and 0 or .5),cy-16,nil,"levelCircle")
        end
    else
        cx,cy=player and 32.5 or 199.5,73.5
        s:texture("levelCircle",hud.."SmallCircle","ARTWORK",1,39,39,"CENTER",nil,"TOPLEFT",cx,-cy)
    end
    local width=layout.compact and 94 or 116
    name(s,hp[1]+(hp[3]-width)/2,hp[2]-13,width)
    s.sample.level=30
    s:font("level",layout.compact and "GameFontNormalSmall" or "WhiteLargeNumberFont","30",25,14,
        "CENTER","CENTER",nil,"TOPLEFT",cx,-cy,true)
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
    s.sample={}
    metadata(s,{unit=unit,live=false,style=id})
    if id=="mini" then
        portrait(s,player and 24 or 148,19,58)
        s:texture("border","Map_Faction_Ring","ARTWORK",1,71,70,"CENTER","portrait","CENTER",player and 0 or 1,-2)
        name(s,player and 8 or 132,2,90)
    elseif v.layout then framed(s,v,player)
    else retail(s,id,player) end
    -- Child status bars draw above the root's artwork. Keep trim and labels
    -- in front of them, but leave the solid pixel background behind the bars.
    local front=CreateFrame("Frame",nil,s.root)
    front:SetAllPoints(s.root)
    front:SetFrameLevel(s.root:GetFrameLevel()+2)
    for _,key in ipairs({"border","name","level","levelCircle"}) do
        local obj=s.nodes[key]
        if obj and (key~="border" or id~="pixel") then obj:SetParent(front) end
    end
end

local function makeItem(unit,version)
    local player=unit=="player"
    local native=player and "PlayerFrame" or "TargetFrame"
    local id=player and "bbfPlayer" or "bbfTarget"
    local liveLabel=L("Live · ")..labels[current(unit).style]
    local variants={{id="native",label=liveLabel,exportLabel="BBF · Live",isNative=true,capture=live,
        includeAddon=addon,childKey=B.childKey,guide=player and L("Show the player frame in WoW for the live view or choose a preview style.")
            or L("Select a target or choose a BBF sample.")}}
    local function add(key,layout,opts)
        local text=labels[key]
        local v=opts or {}
        v.id,v.layout=key,layout
        v.label,v.exportLabel=L("Sample · ")..text,"BBF · Beispiel · "..S.schemaText(text)
        variants[#variants+1]=v
    end
    add("classic",classic)
    add("classic-hd",classic,{hd=true})
    add("classic-big",classic,{big=true})
    add("classic-hd-large",classic,{big=true,hd=true})
    add("elite",classic,{dragon="Elite"})
    add("rare",classic,{dragon="Rare"})
    add("rareelite",classic,{dragon="Rare-Elite"})
    add("portraitless",compact)
    add("portraitless-big",compact,{big=true})
    add("pixel",compact)
    add("mini")
    add("big",forever)
    add("xl",forever)
    add("no-mana",forever)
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
    return {id=id,native=native,label="BBF · "..native,addon=addon,bbfUnit=unit,unitToken=unit,provider=B,hud=true,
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
