local _,S=...
local L=S.L
local addon="FlareUI"
if not (C_AddOns and C_AddOns.IsAddOnLoaded and C_AddOns.IsAddOnLoaded(addon) and FlareUI) then return end

local ns=FlareUI
local version=C_AddOns.GetAddOnMetadata(addon,"Version")
local flare={query="flareui"}
S.flare=flare

local fields={"Health","Power","Mana","Name","Level","HealthText","PowerText","Portrait","Tex","RingFrame",
    "PlateFrame","Background","Border","Overlay","Cast","Bar","Icon","Text","Timer","Label","Count","Status"}
local function childKey(child)
    local parent=child:GetParent()
    if parent then
        for _,name in ipairs(fields) do if parent[name]==child then return name end end
    end
end

local function stamp(s,v,mode)
    local sample=s.sample
    sample.addon,sample.addonVersion,sample.mode=addon,version,mode
    sample.unit,sample.style=s.item.unitToken,v.id
end

local function live(s,v)
    S.captureNative(s)
    stamp(s,v,"live")
end

-- FlareUI 7.4.7 supplies neutral sample widgets. Render one privately at
-- native scale and keep only Studio's measured copy in the visible scene.
local host
local samples={}
local function unitSample(item,v)
    local uf=ns.UnitFrames
    local unit=item.unitToken
    local f=samples[unit]
    if not f then
        f=uf.CreateSample(host,unit)
        if not f then return end
        samples[unit]=f
        f:SetPoint("CENTER",host,"CENTER")
    end
    f:Show()
    local style=v.style
    local opts
    if style=="current" then
        style=ns.UFRing and ns.UFRing.Style and ns.UFRing.Style() or "addon"
        local settings=ns.Settings
        local simple=unit=="pet" and "simplePet" or
            (unit=="targettarget" or unit=="focustarget") and "simpleTargetOf"
        if simple and settings and settings:GetPath("unitframes."..simple)~=false then style="addon" end
    else
        opts={preset=true}
    end
    if uf.DrawSample(f,style,opts) then return f end
end

local function preview(s,v)
    if InCombatLockdown() then error(L("Paused in combat"),0) end
    if not host then
        host=CreateFrame("Frame",nil,UIParent)
        host:SetSize(256,256)
        host:SetPoint("TOPRIGHT",UIParent,"BOTTOMLEFT",-4096,-4096)
        host:EnableMouse(false)
        host:Hide()
    end
    host:Show()
    local ok,err=pcall(function()
        local f=v.draw(s.item,v)
        if not f then error(L("FlareUI could not render this preview."),0) end
        S.captureNative(s,v,f)
        stamp(s,v,"preview")
    end)
    host:Hide()
    -- Showing a common parent again must not restart other modules' samples.
    for _,child in ipairs({host:GetChildren()}) do child:Hide() end
    if not ok then error(err,0) end
end

local function card(key,label,root,module)
    local item={id="flare."..key,label="Flare · "..label,native=root,addon=addon,provider=flare,
        templates={},variants={},sources={addon=addon,version=version,files={"FlareUI/Modules/"..module..".lua",
            "FlareUI/Settings/Preview.lua","FlareUI/Settings/PreviewSamples.lua"}}}
    flare[key]=#S.items+1
    S.items[flare[key]]=item
    return item
end

local function addPreview(item,id,label,draw,spec)
    local v=spec or {}
    v.id,v.label,v.exportLabel=id,L("Preview").." · "..label,"FlareUI · "..id
    v.capture,v.draw,v.includeAddon,v.childKey=preview,draw,addon,childKey
    v.guide=L("FlareUI could not render this preview.")
    v.customTarget=item.native..".Preview"
    item.variants[#item.variants+1]=v
end
local function addLive(item)
    S.nativeRoots[item.id]=item.native
    item.variants[#item.variants+1]={id="native",label="Live · FlareUI",exportLabel="Live · FlareUI",
        isNative=true,capture=live,includeAddon=addon,childKey=childKey,
        guide=L("Enable the module in FlareUI and show the original element.")}
end

function flare.variant(i,style)
    local item=S.items[i]
    if style and style~="" then
        if style=="live" then style="native" end
        if style=="addon" then style="modern" end
        for j,v in ipairs(item.variants) do if v.id==style then return j end end
        return
    end
    local last=item.variants[#item.variants]
    if last and last.isNative then
        local ok,visible=pcall(function()
            local f=_G[item.native]
            return f and not f:IsForbidden() and f:IsVisible() and true
        end)
        if ok and visible then return #item.variants end
    end
    return 1
end

if ns.UnitFrames and ns.UnitFrames.CreateSample and ns.UnitFrames.DrawSample then
    for _,def in ipairs({
        {"player","Player","PlayerFrame"},{"target","Target","TargetFrame"},{"focus","Focus","FocusFrame"},
        {"pet","Pet","PetFrame"},{"targettarget","TargetOfTarget",L("Target of target")},
        {"focustarget","TargetOfFocus",L("Target of focus")},
    }) do
        local item=card(def[1],def[3],"FlareUI_UF_"..def[2],"UnitFrames")
        item.unitToken=def[1]
        item.sources.files[#item.sources.files+1]="FlareUI/Modules/UnitFramesRing.lua"
        addPreview(item,"flareui","FlareUI",unitSample,{style="flareui"})
        addPreview(item,"forever","Forever",unitSample,{style="forever"})
        addPreview(item,"modern","Modern",unitSample,{style="addon"})
        addPreview(item,"current",L("Current settings"),unitSample,{style="current"})
        addLive(item)
    end
end

-- FlareUI's own SettingsPreview draws the same specimens as its option pages.
-- Prefer the actual sample frame over its scaled settings thumbnail. A few
-- renderers (auras, loot and cooldowns) draw directly into the canvas instead.
local P=ns.SettingsPreview
local canvases={}
local function settingSample(item,v)
    local c=canvases[item.id]
    if not c then
        c=P.Create(host,256,256)
        c.quiet=true
        c.frame:SetPoint("TOPLEFT",host,"TOPLEFT")
        canvases[item.id]=c
    end
    local spec={kind=v.kind,key=v.key,path=v.path,value=v.value}
    if not P.Show(c,spec) then return end
    if v.object then
        local f=c.objects[v.object]
        if f and f:IsShown() then return f end
        return
    end
    if c.objects.heading then c.objects.heading:Hide() end
    return c.frame
end
local function setting(item,kind,key,object,id,label,path,value)
    addPreview(item,id or "preview",label or L("Current settings"),settingSample,
        {kind=kind,key=key,object=object,path=path,value=value})
end

if P and P.Create and P.Show then
    -- Library key, caption, live root (if any), module, renderer, setting, specimen.
    local definitions={
        {"actions","Action Bars","FlareUI_ActionBar1","ActionBars","actions","ab.buttonScale","actionRow"},
        {"xp","XP bar","FlareUI_XPBar","XPBar","xp","ab.xpBar","xpSample"},
        {"party","Party","FlareUI_Party","PartyFrames","frames","uf.party","tiles:party"},
        {"raid","Raid","FlareUI_Raid","RaidFrames","frames","uf.raid","tiles:raid"},
        {"boss","Boss frames","FlareUI_Boss","BossFrames","frames","uf.boss","tiles:boss"},
        {"castbar","Cast bar","FlareUI_UF_PlayerCastBar","UnitFrames","frames","uf.castbar","castSample"},
        {"auras","Buffs","FlareUI_Buffs","Auras","auras","au.overview"},
        {"unitauras","Unit auras",nil,"UnitFrames","unitAuras","uf.auraShape"},
        {"reminders","Buff reminders","FlareUI_BuffReminders","BuffReminders","reminders","br.overview","BuffReminders:reminders"},
        {"cooldowns","Cooldown manager",nil,"CooldownManager","cdm","cdm.overview"},
        {"minimap","Minimap","MinimapCluster","Minimap","minimap","mm.overview","Minimap:map"},
        {"drawer","Minimap drawer","FlareUI_MinimapBag","MinimapBag","minimapDrawer","mm.drawerStyle","Minimap:drawer"},
        {"menu","Micro menu","FlareUI_MinimapMenu","Minimap","minimap","mm.microMenu","Minimap:menu"},
        {"tracker","Quest Tracker","FlareUI_ObjectiveTracker","ObjectiveTracker","tracker","qt.overview","ObjectiveTracker:full"},
        {"bags","Bags","ContainerFrameCombinedBags","Bags","bags","bl.bagView","Bags:bags"},
        {"feed","Loot feed","FlareUI_LootFeed","LootFeed","lootFeed","bl.lootFeedShow"},
        {"rolls","Loot rolls","FlareUI_LootRollWindow","LootRolls","lootRolls","bl.lootRolls",nil,"tweaks.lootRolls",true},
        {"loot","Loot window","FlareUI_LootWindow","LootWindow","lootWindow","bl.lootWindow",nil,nil,"down"},
        {"chat","Chat",nil,"Chat","chat","ch.overview","Chat:chat"},
        {"meter","Damage meter",nil,"DamageMeter","meter","dm.overview","DamageMeter:damage"},
        {"threat","Threat meter","FlareUI_ThreatMeter","DamageMeter","meter","dm.threatOverview","DamageMeter:threat"},
        {"tooltip","Tooltip",nil,"Tooltips","tooltip","tt.overview","Tooltips:unit"},
        {"radial","Radial menu","FlareUI_Radial","RadialMenu","radial","rm.overview","RadialMenu:radial"},
    }
    for _,def in ipairs(definitions) do
        local key,label,root,module,kind,row,object,path,value=unpack(def,1,9)
        if not P.renderers or P.renderers[kind] then
            local item=card(key,L(label),root or "FlareUI."..module,module)
            setting(item,kind,row,object,nil,nil,path,value)
            if key=="actions" and (not P.renderers or P.renderers.actionSkin) then
                setting(item,"actionSkin","ab.flareBorders","actionSkinRows","skins",L("Button borders"))
            elseif key=="tracker" then
                setting(item,kind,"qt.minimizeButton","ObjectiveTracker:header","header",L("Header"))
            elseif key=="tooltip" then
                setting(item,kind,"tt.ids","Tooltips:item","item",L("Item"))
                setting(item,kind,"tt.compareShift","Tooltips:compare","compare",L("Compare"))
            elseif key=="loot" then
                setting(item,kind,row,nil,"up",L("Grow upwards"),nil,"up")
            end
            if root then addLive(item) end
        end
    end
    if not P.renderers or P.renderers.resources then
        for _,def in ipairs({{"health","Health bar"},{"power","Power bar"},{"mana","Druid mana"},{"combo","Combo points"},
            {"swingMain","Main-hand swing"},{"swingOff","Off-hand swing"},{"swingRanged","Ranged swing"},
            {"seal","Paladin seals"},{"flight","Flight timer"},{"timer","Duration bars"}}) do
            local key=def[1]
            local item=card(key:lower(),L(def[2]),"FlareUI_Resource_"..key,"ResourceBars")
            setting(item,"resources","rb."..key,"rb:"..key)
            addLive(item)
        end
    end
end

-- The nameplate page owns a pinned preview. Use an independent specimen
-- instead of changing the selected state of that page.
local np=ns.Nameplates
if np and np.CreateSample and np.DrawSample then
    local item=card("nameplates",L("Nameplates"),"FlareUI.Nameplates","Nameplates")
    local function plate(_,v)
        local f=samples.nameplate
        if not f then
            f=np.CreateSample(host,"pinned")
            f:SetPoint("CENTER",host,"CENTER")
            samples.nameplate=f
        end
        f.kind="enemyNpc"
        f:Show()
        local w,h=np.DrawSample(f,v.id)
        if w and h and w>0 and h>0 then return f end
    end
    for _,def in ipairs({{"enemy","Enemy"},{"target","Target"},{"cast","Casting"},{"nokick","Uninterruptible"},
        {"kick","Interrupted"},{"threat","Threat"},{"execute","Execute"}}) do
        addPreview(item,def[1],L(def[2]),plate)
    end
end

-- Modules without a sample create their global frames after addon loading.
-- Register only actual instances before the Blizzard catalog is indexed.
function flare.registerLive()
    local function register(key,label,root,module)
        if _G[root] and not flare[key] then addLive(card(key,label,root,module)) end
    end
    for i=2,8 do
        register("bar"..i,L("Action bar").." "..i,"FlareUI_ActionBar"..i,"ActionBarsOwn")
    end
    for _,def in ipairs({
        {"data","Data bar","DataBar","DataBar"},{"debuffs","Debuffs","Debuffs","Auras"},
        {"petbar","Pet bar","PetBar","ActionBarsSmall"},{"stance","Stance bar","StanceBar","ActionBarsSmall"},
        {"possess","Possess bar","PossessBar","ActionBarsSmall"},{"totems","Totems","Totems","Totems"},
        {"totembar","Totem bar","TotemBar","ActionBarsSmall"},
        {"left","Left gryphon","GryphonLeft","ActionBarsOwn"},{"right","Right gryphon","GryphonRight","ActionBarsOwn"},
        {"tanks","Raid tanks","RaidTanks","RaidFrames"},{"flags","Flag carriers","FlagCarriers","FlagCarriers"},
    }) do register(def[1],L(def[2]),"FlareUI_"..def[3],def[4]) end
end
