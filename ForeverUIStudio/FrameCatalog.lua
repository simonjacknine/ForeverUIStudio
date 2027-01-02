local _,S=...
local L = S.L
local sourceBase="https://github.com/Gethe/wow-ui-source/blob/733304ddcbc8d5253be566457fd2e95f59985d76/Interface/AddOns/"
local hud={}
for path in ([[
    MainActionBar MultiBarBottomLeft MultiBarBottomRight PetActionBar StanceBar
    PossessActionBar PlayerCastingBarFrame OverlayPlayerCastingBarFrame PetCastingBarFrame MinimapCluster
    Minimap MinimapBackdrop PlayerFrame TargetFrame FocusFrame
    PetFrame PartyFrame CompactPartyFrame CompactRaidFrameContainer BossTargetFrameContainer
    Boss1TargetFrame EncounterBar PlayerPowerBarAlt TargetFramePowerBarAlt ExtraAbilityContainer
    ExtraActionBarFrame ZoneAbilityFrame BuffFrame DebuffFrame TalkingHeadFrame
    ChatFrame1 ChatFrame2 ChatFrame1Tab MainMenuBarVehicleLeaveButton LootFrame
    GroupLootContainer GroupLootFrame1 GameTooltipDefaultContainer GameTooltip ShoppingTooltip1
    ObjectiveTrackerFrame QuestObjectiveTracker AchievementObjectiveTracker ScenarioObjectiveTracker MicroMenuContainer
    MicroMenu CharacterMicroButton BagsBar KeyRingButton MainMenuBarBackpackButton
    MainStatusTrackingBarContainer SecondaryStatusTrackingBarContainer DurabilityFrame MirrorTimerContainer VehicleSeatIndicator
    ArcheologyDigsiteProgressBar EssentialCooldownViewer UtilityCooldownViewer BuffIconCooldownViewer BuffBarCooldownViewer
    PersonalResourceDisplayFrame PlayerFrameAlternatePowerBarArea ComboFrame DamageMeter RaidWarningFrame
    MultiCastActionBarFrame TotemFrame MainActionBar.EndCaps QueueStatusButton QueueStatusFrame
    LossOfControlFrame SwingTimerMainHandFrame SwingTimerOffHandFrame SwingTimerRangedFrame GamepadMainActionBarFrame
    FocusFrameToT TargetFrameToT FocusFrameSpellBar TargetFrameSpellBar
]]):gmatch("%S+") do hud[path]=true end
local names={
    CompactPartyFrame=L("Compact party"),PlayerFrameAlternatePowerBarArea=L("Alternate class resource"),
    CharacterFrame=L("Character"),ContainerFrame1=L("Bags · Backpack"),ContainerFrameCombinedBags=L("Bags · Combined bags"),
    ["PlayerSpellsFrame.SpellBookFrame"]=L("Spellbook"),["PlayerSpellsFrame.TalentsFrame"]=L("Talents"),
    ["PlayerSpellsFrame.SpecFrame"]=L("Specializations"),PlayerSpellsFrame=L("Spells and talents"),
    ProfessionsFrame=L("Professions"),WorldMapFrame=L("World map"),SettingsPanel=L("Settings"),
    GameMenuFrame=L("Game menu"),PlayerCastingBarFrame=L("Cast bar"),PetFrame=L("Pet"),
    FocusFrame=L("Focus"),TargetFrameToT=L("Target of target"),PartyFrame=L("Group"),
    CompactRaidFrameContainer=L("Raid"),BuffFrame="Buffs",DebuffFrame="Debuffs",
    LootFrame=L("Loot window"),ChatFrame1="Chat",AuctionHouseFrame=L("Auction house"),BankFrame="Bank",
    MerchantFrame=L("Merchant"),TradeFrame=L("Trade"),MailFrame=L("Mail"),GossipFrame=L("NPC dialog"),
    QuestFrame=L("Quest dialog"),FriendsFrame=L("Friends list"),LFGParentFrame=L("Group finder"),
    QueueStatusButton=L("Queue icon"),QueueStatusFrame=L("Queue status"),BarberShopFrame=L("Barber shop"),
    FocusFrameToT=L("Target of focus"),TargetFrameSpellBar=L("Cast bar · Target"),FocusFrameSpellBar=L("Cast bar · Focus"),
    PetCastingBarFrame=L("Cast bar · Pet"),ChatFrame1EditBox=L("Chat · Input box"),
    PetActionBar=L("Pet bar"),StanceBar=L("Stance bar"),PossessActionBar=L("Possess bar"),
    BagsBar=L("Bag bar"),MicroMenuContainer=L("Micro menu"),KeyRingButton=L("Keyring"),
    MainStatusTrackingBarContainer=L("Status bar · Primary"),SecondaryStatusTrackingBarContainer=L("Status bar · Secondary"),
    SwingTimerMainHandFrame=L("Swing timer · Main hand"),SwingTimerOffHandFrame=L("Swing timer · Off hand"),
    SwingTimerRangedFrame=L("Swing timer · Ranged"),GamepadMainActionBarFrame=L("Gamepad action bar"),
    MirrorTimerContainer=L("Environmental timers"),TotemFrame="Totems",LossOfControlFrame=L("Loss of control"),
    PersonalResourceDisplayFrame=L("Personal resources"),GroupLootContainer=L("Group loot"),
    AchievementFrame=L("Achievements"),CollectionsJournal=L("Collections"),
    GameTooltip="Tooltip",DressUpFrame=L("Dressing room"),DamageMeter=L("Damage meter"),DurabilityFrame=L("Durability"),
}
local openers={
    CharacterFrame=function() ToggleCharacter("PaperDollFrame",true) end,
    ContainerFrame1=function() OpenAllBags() end,ContainerFrameCombinedBags=function() OpenAllBags() end,
    WorldMapFrame=function() OpenWorldMap() end,ProfessionsFrame=function() ShowProfessionsFrame() end,
    SettingsPanel=function() SettingsPanel:Open() end,
    FriendsFrame=function() ToggleFriendsFrame() end,
    AchievementFrame=function() ToggleAchievementFrame() end,
    CollectionsJournal=function() ToggleCollectionsJournal() end,
    LFGParentFrame=function() LFGVanilla_ShowFrame() end,
    GameMenuFrame=function() ToggleGameMenu() end,
    PlayerSpellsFrame=function() PlayerSpellsUtil.OpenToSpellBookTab() end,
    ["PlayerSpellsFrame.SpellBookFrame"]=function() PlayerSpellsUtil.OpenToSpellBookTab() end,
    ["PlayerSpellsFrame.TalentsFrame"]=function() PlayerSpellsUtil.OpenToClassTalentsTab() end,
    ["PlayerSpellsFrame.SpecFrame"]=function() PlayerSpellsUtil.OpenToClassSpecializationsTab() end,
}
local index={}
function S.catalogItem(id)
    local i=type(id)=="string" and index[id:match("^frame%.(.+)$")]
    return i and S.items[i]
end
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
        if obj~=_G and obj.IsForbidden and obj:IsForbidden() then error(L("Region is restricted"),0) end
        obj=obj[key]
        if issecretvalue and issecretvalue(obj) then error(L("Protected client value"),0) end
        if not obj then return end
    end
    return obj
end

local function runtimeSource(frame,name)
    if not name or (issecretvalue and issecretvalue(frame)) then return end
    if type(frame)~="table" and type(frame)~="userdata" then return end
    if _G[name]~=frame or not frame.IsForbidden or frame:IsForbidden() or not frame.GetChildren
        or not frame.GetName or frame:GetName()~=name then return end
    local location=frame.GetSourceLocation and frame:GetSourceLocation()
    if type(location)=="string" then
        return location:gsub("\\","/"):match("([Bb]lizzard_[%w_]+/.-%.[%a]+)")
    end
end

local function canLoad(item)
    return C_AddOns and C_AddOns.IsAddOnLoadOnDemand(item.addon) and not C_AddOns.IsAddOnLoaded(item.addon)
end

function S.resolveCatalogFrame(item,load)
    if item.runtime then
        local frame=_G[item.native]
        local source=runtimeSource(frame,item.native)
        if source and source==item.sources.files[1] then return frame end
        return nil
    end
    local obj=resolve(item.native)
    if not obj and load and canLoad(item) then
        local ok,reason=C_AddOns.LoadAddOn(item.addon)
        if not ok then error(item.addon..L(" could not be loaded (")..tostring(reason)..")",0) end
        obj=resolve(item.native)
    end
    return obj
end

-- Follow the live hierarchy so a selected control can open its owning window or tab.
function S.catalogParent(item)
    local path=item.native
    while path do
        path=path:match("^(.+)%.[^.]+$")
        if path and index[path] then
            local parent=S.items[index[path]]
            local ok,frame=pcall(S.resolveCatalogFrame,parent,false)
            if ok and frame then return index[path] end
        end
    end
end

function S.openCatalogOriginal(item)
    local frame=S.resolveCatalogFrame(item,true)
    local owner=frame
    local route=item
    -- Some subframes are only created when their window/tab is opened.
    if not owner then
        local path=item.native
        while path and not route.opener do
            path=path:match("^(.+)%.[^.]+$")
            if path and index[path] then
                route=S.items[index[path]]
                owner=S.resolveCatalogFrame(route,false)
                if owner then break end
            end
        end
    end
    while route do
        if owner and owner:IsForbidden() then error(L("This window is protected."),0) end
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

-- Cache only the most recent explicit capture. Browsing the catalog must not
-- load an addon, open a panel or read thousands of live frames.
function S.previewStatus(item)
    return item.previewStatus or L("Unchecked")
end

-- Probe just the current page. Loading a module and opening a Blizzard
-- window are separate, explicit actions, neither is a selection.
local checked=setmetatable({},{__mode="v"})
local function inspectRow(item,failed)
    local obj=S.resolveCatalogFrame(item,false)
    if item.previewStatus and (obj~=checked[item] or not obj and not item.captureFailed) then
        item.previewStatus,item.captureFailed,failed=nil,nil,false
    end
    if obj and obj.IsForbidden and obj:IsForbidden() then return "blocked",L("Protected") end
    if failed and item.previewStatus==L("Protected") then return "blocked",L("Protected") end
    if not obj and canLoad(item) then
        if failed then return "blocked",L("Module unavailable") end
        return "load",L("Load preview")
    end
    if failed or not obj or not obj.GetObjectType or not S.hasCatalogContent(obj) then
        local root=item.native:match("^[^.]+")
        if item.opener or openers[root] or names[root] or (UIPanelWindows and UIPanelWindows[root]) then
            return "original",L("Open original")
        end
        return "blocked",obj and L("No readable content") or L("Needs game state")
    end
    if item.captureFailed then return "preview",L("Retry preview") end
    if item.previewStatus==L("Ready") and (not obj:IsVisible() or not S.geometry.rect(obj)) then
        item.previewStatus=nil
    end
    return "preview",S.previewStatus(item)
end

function S.catalogAction(item,failed)
    if InCombatLockdown() then return "blocked",L("Paused") end
    local ok,action,status=pcall(inspectRow,item,failed)
    if ok then return action,status end
    return "blocked",S.restrictedCapture(action) and L("Protected") or L("No readable content")
end

local function captureCatalog(scene)
    local item=scene.item
    local ok,err=pcall(S.captureOriginal,scene)
    local resolved,obj=pcall(S.resolveCatalogFrame,item,false)
    checked[item]=resolved and obj or nil
    if ok then
        item.captureFailed=nil
        if scene.partial then item.previewStatus=L("Incomplete")
        elseif scene.sample.hidden or scene.sample.geometrySource then item.previewStatus=L("Layout only")
        else item.previewStatus=L("Ready") end
        return
    end
    item.captureFailed=true
    if S.restrictedCapture(err) then item.previewStatus=L("Protected")
    elseif err==L("Paused in combat") then item.previewStatus=L("Paused")
    elseif err==L("No readable visible regions") and not (scene.sample and scene.sample.hidden) then
        item.previewStatus=L("No readable content")
    else item.previewStatus=L("Open original") end
    error(err,0)
end

-- Applying locale-dependent Lua 5.1 lower() to UTF-8 bytes can corrupt umlauts.
local umlauts={["Ä"]="ä", ["Ö"]="ö", ["Ü"]="ü"}
local function fold(text)
    return (text:gsub("[A-Z]+",string.lower):gsub("\195[\132\150\156]",umlauts))
end

local aliases={
    PlayerFrame="spieler spielerfenster player health leben mana",
    TargetFrame="ziel zielrahmen target", FocusFrame="fokus", PetFrame="begleiter tier",
    AchievementFrame="erfolge achievements", MerchantFrame="haendler vendor verkaeufer merchant",
    ProfessionsFrame="berufe handwerk rezepte crafting professions", CharacterFrame="charakter ausruestung gear",
    MainActionBar="aktionsleiste hauptleiste actionbar action bar greifen", MultiBarBottomLeft="aktionsleiste 2",
    GamepadMainActionBarFrame="controller gamepad action bars actionbars aktionsleisten gesamtansicht",
    MultiBarBottomRight="aktionsleiste 3", MainStatusTrackingBarContainer="erfahrung xp leiste",
    MinimapCluster="minikarte minimap", Minimap="minikarte", WorldMapFrame="weltkarte world map",
    PlayerSpellsFrame="talente zauberbuch spells talents", PlayerCastingBarFrame="zauberleiste castbar",
    ObjectiveTrackerFrame="questziele questverfolgung tracker", QuestFrame="questdialog aufgaben",
    PartyFrame="gruppe party", CompactRaidFrameContainer="schlachtzug raid",
    ContainerFrame1="taschen rucksack bags backpack", BagsBar="taschenleiste",
    MailFrame="briefkasten post mail", AuctionHouseFrame="auktionshaus auction house",
    SettingsPanel="optionen einstellungen", MicroMenu="mikromenue menue", LootFrame="beute",
}
local function normalize(text)
    return (fold(text):gsub("ä","ae"):gsub("ö","oe"):gsub("ü","ue"):gsub("ß","ss"))
end
local function keywords(item)
    local root=item.native:match("^[^.]+")
    local terms=aliases[root] or ""
    if item.native:find("SearchResults",1,true) then
        terms=terms.." suchergebnisse search results"..(root=="AchievementFrame" and " erfolgssuche" or "")
    end
    if item.native:find("ScrollBox",1,true) then terms=terms.." liste scrollbox" end
    return normalize(item.label.." "..item.native.." "..(item.addon or ""):gsub("^Blizzard_","").." "..(names[root] or "").." "..terms)
end
local function makeItem(path,addon,source,runtime)
    local filename=source:match("Interface/AddOns/(.*)") or source
    local item={id="frame."..path,hud=hud[path],label=names[path] or path,native=path,addon=addon,
        runtime=runtime,templates={},opener=openers[path],catalog=true,
        sources={frameXML=sourceBase..filename,files={filename}},
        variants={{id="native",label=L("Measure original"),exportLabel="Original vermessen",capture=captureCatalog,isNative=true}}}
    item.search=keywords(item)
    return item
end

function S.initializeCatalog()
    if S.catalogStart then return end
    S.bbf.register()
    if S.flare then S.flare.registerLive() end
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
    local source=runtimeSource(frame,name)
    if not source then return end
    local addon=source:match("^[^/]+")
    S.items[#S.items+1]=makeItem(name,addon,source,true)
    index[name]=#S.items
    return #S.items
end

-- The client composes these globals at runtime. Check identity before indexing,
-- and resolve by name again when copying so a recycled child cannot go stale.
local function addChild(child,addon,source)
    if not child or child:IsForbidden() then return end
    local name=child:GetName()
    if not name or _G[name]~=child or index[name] then return end
    hud[name]=true
    S.items[#S.items+1]=makeItem(name,addon,addon.."/"..source)
    index[name]=#S.items
end

local function registerChildren(name)
    local owner=_G[name]
    if not owner or owner:IsForbidden() then return end
    if name=="TargetFrame" or name=="FocusFrame" then
        addChild(owner.spellbar,"Blizzard_UnitFrame","Mainline/TargetFrame.lua")
        addChild(owner.totFrame,"Blizzard_UnitFrame","Mainline/TargetFrame.lua")
    else
        for _,button in ipairs(owner.actionButtons or {}) do
            pcall(addChild,button,"Blizzard_ActionBar","Shared/ActionBar.lua")
        end
    end
end

function S.refreshRuntimeCatalog()
    S.initializeCatalog()
    for _,owner in ipairs({"TargetFrame","FocusFrame","MainActionBar","StanceBar","PetActionBar","PossessActionBar",
        "MultiBarBottomLeft","MultiBarBottomRight","MultiBarLeft","MultiBarRight","MultiBar5","MultiBar6","MultiBar7"}) do
        pcall(registerChildren,owner)
    end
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

-- Persist stable identifiers. The runtime catalog order depends on loaded panels.
local function library()
    local db=S.storage.db()
    db.favorites=type(db.favorites)=="table" and db.favorites or {}
    db.recent=type(db.recent)=="table" and db.recent or {}
    return db
end
function S.remember(item)
    local list=library().recent
    for i=#list,1,-1 do if list[i]==item.id then table.remove(list,i) end end
    table.insert(list,1,item.id)
    if #list>24 then table.remove(list) end
end
function S.favorite(item,toggle)
    local favorites=library().favorites
    if toggle then favorites[item.id]=not favorites[item.id] or nil end
    return favorites[item.id]
end
S.filters={L("All"),L("Favorites"),L("Recent"),L("Samples"),L("Native frames"),L("Live HUD")}
function S.searchItems(query,filter)
    local db=library()
    local recent,matches={},{}
    for rank,id in ipairs(db.recent) do recent[id]=rank end
    query=normalize(query or ""):match("^%s*(.-)%s*$")
    local tokens={}
    for token in query:gmatch("%S+") do tokens[#tokens+1]=token end
    for i,item in ipairs(S.items) do
        local include=filter==1 or (filter==2 and db.favorites[item.id]) or (filter==3 and recent[item.id])
            or (filter==4 and not item.catalog) or (filter==5 and item.catalog) or (filter==6 and item.hud)
            or (filter==S.bbf.filter and item.bbfUnit)
        if include and query~="" then
            item.search=item.search or keywords(item)
            for _,token in ipairs(tokens) do
                if not item.search:find(token,1,true) and not (token:sub(1,9)=="blizzard_" and item.addon
                    and item.addon:lower():find(token,1,true)) then include=false break end
            end
        end
        if include then
            matches[#matches+1]=i
        end
    end
    if filter==3 then
        table.sort(matches,function(i,j) return recent[S.items[i].id]<recent[S.items[j].id] end)
    elseif query~="" then
        -- A runtime ActionButton1 must stay reachable ahead of inherited children
        -- with names such as ExtraActionButton1.InterruptDisplay.
        for rank,i in ipairs(matches) do
            local item=S.items[i]
            if normalize(item.native)==query or normalize(item.label)==query or
                (query=="erfolgssuche" and item.native=="AchievementFrame.SearchResults.ScrollBox") then
                table.remove(matches,rank)
                table.insert(matches,1,i)
                break
            end
        end
    end
    return matches
end

-- A branch can also have its own selectable frame. Keep that row inside
-- the branch, and never manufacture a selectable frame for a path prefix.
function S.libraryRows(matches,parent)
    local rows,groups={},{}
    local prefix=parent=="" and "" or parent.."."
    for _,i in ipairs(matches) do
        local item=S.items[i]
        local path=item.native
        if not item.catalog then
            if parent=="" then rows[#rows+1]={index=i} end
        elseif path==parent then
            table.insert(rows,1,{index=i,title=L("This element")})
        elseif path:sub(1,#prefix)==prefix then
            local leaf=path:sub(#prefix+1):match("^[^.]+")
            local key=prefix..leaf
            local row=groups[key]
            if not row then
                row={title=names[key] or leaf,count=0}
                groups[key]=row
                rows[#rows+1]=row
            end
            row.count=row.count+1
            if key~=path then row.branch,row.index=key,nil
            elseif not row.branch then row.index=i end
        end
    end
    return rows
end

function S.guide(item)
    local root=item.native:match("^[^.]+")
    if root==S.gamepadBars.root then return S.gamepadBars.guide end
    if item.native:find("^AchievementFrame%.SearchResults") then
        return L("Achievements > Search. Find more than five matches, then click All results. Leave the list open.")
    end
    local tips={
        AchievementFrame=L("Open Achievements and select the matching category."),
        MerchantFrame=L("Talk to a merchant and leave the shop open."),
        ProfessionsFrame=L("Open Professions, choose a learned profession and select a recipe."),
        QuestFrame=L("Talk to a quest giver and leave the quest dialog open."),
        GossipFrame=L("Talk to an NPC and leave the conversation open."),
        BankFrame=L("Visit a banker and open your bank."),
        AuctionHouseFrame=L("Talk to an auctioneer and leave the auction house open."),
        MailFrame=L("Open a mailbox and leave the mail window open."),
        MainActionBar=L("Show the main action bar. Check the enabled modules under Action Bars."),
    }
    return tips[root] or L("Open %s in game and keep the requested control visible."):format(names[root] or root)
end
