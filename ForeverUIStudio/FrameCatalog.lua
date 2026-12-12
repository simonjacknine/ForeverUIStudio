local _,S=...
local sourceBase="https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/"
local names={
    CharacterFrame="Charakterfenster",ContainerFrame1="Inventar · Rucksack",ContainerFrameCombinedBags="Inventar · kombinierte Taschen",
    ["PlayerSpellsFrame.SpellBookFrame"]="Zauberbuch",["PlayerSpellsFrame.TalentsFrame"]="Talente",
    ["PlayerSpellsFrame.SpecFrame"]="Spezialisierungen",PlayerSpellsFrame="Zauber und Talente",
    ProfessionsFrame="Berufe",WorldMapFrame="Weltkarte",SettingsPanel="Einstellungen",
    GameMenuFrame="Spielmenü",PlayerCastingBarFrame="Zauberleiste",PetFrame="Begleiter",
    FocusFrame="Fokus",TargetFrameToT="Ziel des Ziels",PartyFrame="Gruppe",
    CompactRaidFrameContainer="Schlachtzug",BuffFrame="Buffs",DebuffFrame="Debuffs",
    LootFrame="Beutefenster",ChatFrame1="Chat",AuctionHouseFrame="Auktionshaus",BankFrame="Bank",
    MerchantFrame="Händler",TradeFrame="Handel",MailFrame="Post",GossipFrame="NPC-Dialog",
    QuestFrame="Questdialog",FriendsFrame="Freundesliste",PVEFrame="Gruppensuche",
    AchievementFrame="Erfolge",CollectionsJournal="Sammlungen",EncounterJournal="Abenteuerführer",
    GameTooltip="Tooltip",DressUpFrame="Anprobe",DamageMeter="Schadensanzeige",DurabilityFrame="Haltbarkeit",
}
local openers={
    CharacterFrame=function() ToggleCharacter("PaperDollFrame",true) end,
    ContainerFrame1=function() OpenAllBags() end,ContainerFrameCombinedBags=function() OpenAllBags() end,
    WorldMapFrame=function() OpenWorldMap() end,ProfessionsFrame=function() ShowProfessionsFrame() end,
    SettingsPanel=function() SettingsPanel:Open() end,
    FriendsFrame=function() ToggleFriendsFrame() end,
    AchievementFrame=function() ToggleAchievementFrame() end,
    CollectionsJournal=function() ToggleCollectionsJournal() end,
    EncounterJournal=function() ToggleEncounterJournal() end,
    GameMenuFrame=function() ToggleGameMenu() end,
    PlayerSpellsFrame=function() PlayerSpellsUtil.OpenToSpellBookTab() end,
    ["PlayerSpellsFrame.SpellBookFrame"]=function() PlayerSpellsUtil.OpenToSpellBookTab() end,
    ["PlayerSpellsFrame.TalentsFrame"]=function() PlayerSpellsUtil.OpenToClassTalentsTab() end,
    ["PlayerSpellsFrame.SpecFrame"]=function() PlayerSpellsUtil.OpenToClassSpecializationsTab() end,
}
local index={}
local function knownFrame(frame)
    if not frame or frame:IsForbidden() then return end
    local suffix=""
    while frame and frame~=UIParent and not frame:IsForbidden() do
        local name=frame:GetName()
        if name and _G[name]==frame and index[name..suffix] then return index[name..suffix] end
        local key=frame:GetParentKey()
        if type(key)~="string" or key=="" then return end
        suffix="."..key..suffix
        frame=frame:GetParent()
    end
end
local function resolve(path)
    local obj=_G
    for key in path:gmatch("[%w_]+") do
        obj=obj[key]
        if not obj then return end
    end
    return obj
end

function S.resolveCatalogFrame(item,load)
    local obj=item.reference or resolve(item.native)
    if not obj and load and C_AddOns and C_AddOns.IsAddOnLoadOnDemand(item.addon)
        and not C_AddOns.IsAddOnLoaded(item.addon) then
        local ok,reason=C_AddOns.LoadAddOn(item.addon)
        if not ok then error(item.addon.." konnte nicht geladen werden ("..tostring(reason)..")",0) end
        obj=resolve(item.native)
    end
    return obj
end

-- Follow the live hierarchy so a selected control can open its owning window or tab.
function S.openCatalogOriginal(item)
    local frame=S.resolveCatalogFrame(item,true)
    local owner=frame
    local route=item
    while route do
        if owner and owner:IsForbidden() then error("Dieses Fenster ist geschützt.",0) end
        if route.opener then
            if not (owner and owner:IsVisible()) then route.opener() end
            break
        end
        repeat
            owner=owner and owner:GetParent()
            local id=knownFrame(owner)
            route=id and S.items[id]
        until route or not owner or owner==UIParent or owner:IsForbidden()
    end
    frame=S.resolveCatalogFrame(item,false)
    return frame and not frame:IsForbidden() and frame:IsVisible()
end

local function makeItem(path,addon,source,reference)
    local filename=source:match("Interface/AddOns/(.*)") or source
    local item={id="frame."..path,label=names[path] or path,native=path,addon=addon,
        reference=reference,templates={},opener=openers[path],catalog=true,
        sources={frameXML=sourceBase..filename,files={filename}},
        variants={{id="native",label="Original vermessen",capture=S.captureOriginal}}}
    item.search=(item.label.." "..path.." "..addon):lower()
    return item
end

function S.initializeCatalog()
    if S.catalogStart then return end
    S.catalogStart=#S.items+1
    local extra={}
    for _,group in ipairs(S.frameSources) do
        for path in group[3]:gmatch("%S+") do
            extra[#extra+1]=makeItem(path,group[1],group[2])
        end
    end
    table.sort(extra,function(a,b)
        if (names[a.native]~=nil)~=(names[b.native]~=nil) then return names[a.native]~=nil end
        return a.label<b.label
    end)
    for _,item in ipairs(extra) do
        S.items[#S.items+1]=item
        index[item.native]=#S.items
    end
end

-- Add client-created windows that have no static XML name (pooled dialogs, chat tabs, etc.).
local function registerRuntime(frame)
    if not frame or frame:IsForbidden() or not frame.GetChildren then return end
    local known=knownFrame(frame)
    if known then return known end
    local name=frame:GetName()
    local location=frame.GetSourceLocation and frame:GetSourceLocation()
    if type(location)~="string" then return end
    local source=location:gsub("\\","/"):match("([Bb]lizzard_[%w_]+/.-%.[%a]+)")
    if not source or not name or _G[name]~=frame then return end
    local addon=source:match("^[^/]+")
    S.items[#S.items+1]=makeItem(name,addon,source,frame)
    index[name]=#S.items
    return #S.items
end

function S.refreshRuntimeCatalog()
    for _,frame in ipairs({UIParent:GetChildren()}) do pcall(registerRuntime,frame) end
    for name in pairs(UIPanelWindows or {}) do
        if not index[name] and _G[name] then pcall(registerRuntime,_G[name]) end
    end
end

function S.frameUnderMouse()
    local focus=GetMouseFoci()
    local frame=focus and focus[1]
    while frame and frame~=UIParent do
        if frame:IsForbidden() then return end
        local id=registerRuntime(frame)
        if id then return id end
        frame=frame:GetParent()
    end
end
