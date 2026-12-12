local _, S = ...
local L = S.L
local prefix="UI-HUD-UnitFrame-"
local function noSnap(texture)
    texture:SetSnapToPixelGrid(false)
    texture:SetTexelSnappingBias(0)
end

-- Fixed targets have no unit token. Native views read the client's actual vertex colors.
local exampleSelection={[2]={1,0,0},[4]={1,1,0},[5]={0,1,0}}

local function statusText(s,player)
    -- BOTH mode. Health text belongs to the 15-unit container, whose center
    -- is half a unit below the 20-unit fill. The text must draw over both bars.
    local front=CreateFrame("Frame",nil,s.root)
    front:SetAllPoints(s.root)
    front:SetFrameLevel(math.max(s.nodes.health:GetFrameLevel(),s.nodes.mana:GetFrameLevel())+1)
    local function number(bar,side,text,dx,dy)
        local f=s:font(bar..side,"TextStatusBarText",text,nil,nil,"CENTER",side,bar,side,dx,dy,true)
        f:SetParent(front)
        f:SetDrawLayer("OVERLAY",1)
    end
    s.sample.statusText="BOTH"
    number("health","LEFT",s.sample.health.."%",2,-.5)
    number("health","RIGHT",tostring(s.sample.health),player and -2 or -3,-.5)
    number("mana","LEFT",s.sample.mana.."%",player and 2 or 6,0)
    number("mana","RIGHT",tostring(s.sample.mana),player and -2 or -7,0)
end

local function unit(s,v)
    local player=s.item.id=="player"
    local kind=player and "Player" or "Target"
    local base=prefix..kind.."-PortraitOn"
    local p=player and "TOPLEFT" or "TOPRIGHT"
    s.root:SetSize(232,100)
    s.sample={displayID=892,name=player and "Feron" or "Schattenklaue",level=v.level or 30,
        health=v.id=="full" and 100 or 64,mana=v.id=="full" and 100 or 38,
        powerType=v.power or "Mana",pvp=v.pvp,combat=v.id=="combat",
        tapped=not player and not v.reaction,classification=v.classification or (v.id=="elite" and "elite" or "normal")}
    local portrait=s.root:CreateTexture(nil,"BACKGROUND",nil,1)
    local size=player and 60 or 58
    portrait:SetSize(size,size)
    assert(SetPortraitTextureFromCreatureDisplayID,L("Portrait API unavailable"))
    SetPortraitTextureFromCreatureDisplayID(portrait,s.sample.displayID)
    s.resources.portrait={type="creatureDisplayID",id=s.sample.displayID,verification="Nicht verifiziert"}
    s:place("portrait",portrait,"portrait","texture",p,nil,p,player and 24 or -26,-19,true)
    s:mask("portraitMask",portrait,player and prefix.."Player-Portrait-Mask" or "CircleMask",
        player and 60 or 57,player and 60 or 57,"portrait","TOPLEFT",0,player and 0 or -1)
    local border=base
    if v.classification=="rare" then border=prefix.."Target-Rare-PortraitOn"
    elseif v.classification=="minus" then border=prefix.."Target-MinusMob-PortraitOn" end
    noSnap(s:texture("border",border,"BACKGROUND",2,nil,nil,"CENTER"))
    if v.group then
        s.sample.groupIcon=v.group
        s:texture("groupIcon",prefix.."Player-Group-"..v.group.."Icon","OVERLAY",1,nil,nil,
            p,nil,p,player and 86 or -85,player and -10 or -8,true)
    end
    if v.pvp then
        local flag=s:texture("pvp",prefix.."SmallCircle-"..v.pvp,"OVERLAY",player and 4 or 0,nil,nil,
            "TOP",nil,p,player and 22 or -24,-65,true)
        flag:SetScale(.8)
    end
    if not player then
        local rep=s:texture("reaction",base.."-Type","BORDER",0,nil,nil,"TOPRIGHT",nil,"TOPRIGHT",-82,-26)
        if v.reaction then
            local c=assert(exampleSelection[v.reaction],L("Missing reaction color"))
            rep:SetVertexColor(c[1],c[2],c[3])
            s.sample.reaction=v.reaction
            s.sample.selectionRGB=c
            s.sample.reactionSource="Beispiel · Original abhängig von UnitSelectionColor"
        else
            rep:SetVertexColor(.5,.5,.5)
            portrait:SetVertexColor(.5,.5,.5)
        end
        if v.id=="elite" then
            s:texture("elite",base.."-Boss-Gold","ARTWORK",2,nil,nil,"TOPRIGHT",nil,"TOPRIGHT",0,1,true)
        elseif v.id=="rare" then
            s:texture("rare",base.."-Boss-Rare-Silver-Winged","ARTWORK",2,nil,nil,"TOPRIGHT",nil,"TOPRIGHT",8,-7,true)
        elseif v.id=="boss" then
            s:texture("boss",base.."-Boss-Gold-Winged","ARTWORK",2,nil,nil,"TOPRIGHT",nil,"TOPRIGHT",11,-4,true)
        end
    else
        local combat,threat,resting=v.id=="combat",v.id=="threat",v.id=="resting"
        s.sample.onHateList,s.sample.resting=threat,resting
        if combat then noSnap(s:texture("flash",base.."-InCombat","OVERLAY",0,nil,nil,"CENTER")) end
        if combat or resting then
            local status=s:texture("status",base.."-Status","OVERLAY",2,nil,nil,"TOPLEFT",nil,"TOPLEFT",17,-14)
            status:SetVertexColor(1,resting and .88 or 0,resting and .25 or 0)
        end
        if combat or threat then
            s:texture("attack",prefix.."Player-CombatIcon","OVERLAY",3,nil,nil,"TOPLEFT",nil,"TOPLEFT",64,-62,true)
        else
            s:texture("corner",base.."-CornerEmbellishment","OVERLAY",1,nil,nil,"TOPLEFT",nil,"TOPLEFT",58.5,-53.5,true)
        end
        if resting then
            local atlas=prefix.."Player-Rest-Flipbook"
            -- A 30x30 cell centered on the 20x20 PlayerRestLoop at (64,-6).
            local rest=s:texture("rest",atlas,"ARTWORK",0,30,30,"TOPLEFT",nil,"TOPLEFT",59,-1,true)
            local uv=s.resources[atlas].texCoords
            rest:SetTexCoord(uv.left,uv.left+(uv.right-uv.left)/6,uv.top,uv.top+(uv.bottom-uv.top)/7)
            s.sample.restAnimation={frame=1,frames=42,columns=6,rows=7}
        end
    end
    local hp=s:bar("health",base.."-Bar-Health",player and 124 or 126,20,s.sample.health,
        "TOPLEFT",nil,"TOPLEFT",player and 87 or 21,player and -43 or -41,true)
    s:mask("healthMask",hp,base.."-Bar-Health-Mask",nil,player and 32 or nil,"health","TOPLEFT",
        player and -2 or -1,6)
    if v.classification=="minus" then
        s.sample.mana,s.sample.powerType=nil,nil
    else
        local mp=s:bar("mana",base.."-Bar-"..(v.power or "Mana"),player and 124 or 134,10,s.sample.mana,
            "TOPLEFT",nil,"TOPLEFT",player and 87 or 17,player and -61 or -60,true)
        s:mask("manaMask",mp,base.."-Bar-Mana-Mask",nil,nil,"mana","TOPLEFT",player and -2 or -61,player and 2 or 3)
        noSnap(s.nodes.manaMask)
        if v.text then statusText(s,player) end
    end
    if player then
        s:font("name","GameFontNormalSmall",s.sample.name,116,12,"CENTER","CENTER",nil,"TOPLEFT",149,-37,true)
    else
        s:font("name","GameFontNormalSmall",L("Shadowclaw"),117,12,"CENTER","TOPLEFT","reaction","TOPRIGHT",-126,-4,true)
    end
    local edge=player and "BOTTOMLEFT" or "BOTTOMRIGHT"
    local circleTemplate=player and "PlayerLevelBackgroundCircleTemplate" or "LevelBackgroundCircleTemplate"
    s:atlasInfo(prefix.."SmallCircle")
    local circle=s.root:CreateTexture(nil,"OVERLAY",circleTemplate,3)
    s:place("levelCircle",circle,prefix.."SmallCircle","texture",edge,nil,edge,player and 13 or -13,7)
    if not player then
        s.sample.attackable=v.reaction~=5
        if s.sample.level<=0 then
            s:texture("highLevel",prefix.."Target-HighLevelTarget_Icon","OVERLAY",1,nil,nil,"CENTER","levelCircle","CENTER",0,0,true)
            return
        end
    end
    local template=player and "PlayerLevelTextTemplate" or "LevelTextTemplate"
    local level=s.root:CreateFontString(nil,"OVERLAY",template)
    level:SetText(tostring(s.sample.level))
    level:SetDrawLayer("OVERLAY",4)
    if player then
        level:SetTextColor(1,1,1)
    elseif not s.sample.attackable then
        level:SetTextColor(1,.82,0)
    else
        s.sample.difficulty=v.difficulty or "Fair"
        local c=GetDifficultyColor(Enum.RelativeContentDifficulty[s.sample.difficulty])
        level:SetTextColor(c.r,c.g,c.b)
    end
    s.resources[template]={type="fontTemplate",font="WhiteLargeNumberFont"}
    s:place("level",level,template,"font","CENTER","levelCircle","CENTER",0,-.5,true)
end

local function targetOfTarget(s)
    local base=prefix.."TargetofTarget-PortraitOn"
    s.native="TargetFrameToT"
    s.root:SetSize(120,49)
    s.sample={displayID=892,name="Feron",health=64,mana=38}
    local portrait=s.root:CreateTexture(nil,"BACKGROUND",nil,1)
    portrait:SetSize(37,37)
    SetPortraitTextureFromCreatureDisplayID(portrait,s.sample.displayID)
    s.resources.portrait={type="creatureDisplayID",id=s.sample.displayID,verification="Nicht verifiziert"}
    s:place("portrait",portrait,"portrait","texture","TOPLEFT",nil,"TOPLEFT",5,-5,true)
    s:mask("portraitMask",portrait,"CircleMask",37,37,"portrait","TOPLEFT",0,0)
    s:texture("border",base,"BACKGROUND",2,nil,nil,"CENTER")
    s:font("name","GameFontNormalSmall",s.sample.name,68,10,"CENTER","TOPLEFT","portrait","TOPRIGHT",2,-1,true)
    local hp=s:bar("health",base.."-Bar-Health",70,11,64,"BOTTOMRIGHT",nil,"RIGHT",-5,-4,true)
    s:mask("healthMask",hp,prefix.."Party-PortraitOn-Bar-Health-Mask",nil,nil,"health","TOPLEFT",-28,3)
    local mp=s:bar("mana",base.."-Bar-Mana",78,7,38,"TOPLEFT","health","BOTTOMLEFT",-3,-1,true)
    s:mask("manaMask",mp,prefix.."Party-PortraitOn-Bar-Mana-Mask",nil,nil,"mana","TOPLEFT",-27,4)
    noSnap(s.nodes.manaMask)
end

local function minimap(s)
    local frame="UI-HUD-Minimap-Frame"
    local info=s:atlasInfo(frame)
    s.root:SetSize(info.width,info.height)
    s:texture("compass",frame,"OVERLAY",2,nil,nil,"CENTER",nil,"CENTER",0,0,true)
    s:atlasInfo("ui-hud-minimap-frame-generic-mask")
    -- Cartographic content belongs to the engine. Only reserve its actual frame rectangle.
    local map=CreateFrame("Frame",nil,s.root)
    map:SetSize(198,198)
    s:place("mapViewport",map,"ui-hud-minimap-frame-generic-mask","layout","CENTER",nil,"CENTER",0,0,true)
    s.sample={mode="fixed",terrain=S.unavailable("Native Kartenprojektion"),shape="Runder Kompassrahmen"}
end

-- Camelot cluster at its default scale, with SetHeaderUnderneath overrides.
local function minimapCluster(s,v)
    s.native="MinimapCluster"
    s.root:SetSize(256,256)
    local frame="UI-HUD-Minimap-Frame"
    if v.rotated then
        s:texture("underlay",frame.."-Circle","OVERLAY",1,nil,nil,"TOP",nil,"TOP",10,-30,true)
        frame=frame.."-Pointer"
    end
    local edge=v.bottom and "BOTTOM" or "TOP"
    s:texture("compass",frame,"OVERLAY",2,nil,nil,edge,nil,edge,10,v.bottom and 30 or -30,true)
    local atlas="ui-hud-minimap-header-button"
    s:texture("header",atlas,"ARTWORK",0,nil,nil,edge,nil,edge,v.bottom and -1 or 10,v.bottom and 8 or 0,true)
    local zone=s:font("zone","GameFontHighlightSmall","Dun Morogh",110,12,"LEFT","LEFT","header","LEFT",8,-1,true)
    zone:SetTextColor(.1,1,.1)
    s:texture("trackingBack","ui-hud-minimap-button","BACKGROUND",0,17,17,"RIGHT","header","LEFT")
    s:texture("tracking","ui-hud-minimap-tracking-button","ARTWORK",0,nil,nil,"CENTER","trackingBack","CENTER",0,0,true)
    s:texture("calendar","ui-hud-minimap-calendar-button","ARTWORK",0,nil,nil,"TOPLEFT","header","TOPRIGHT",-4,0,true)
    s:texture("addons","ui-hud-minimap-addon-indicator","ARTWORK",0,nil,nil,edge,"calendar",
        v.bottom and "TOP" or "BOTTOM",0,v.bottom and -1 or 1,true)
    local count=s:font("addonCount","GameFontHighlightSmall","1",nil,nil,"CENTER","CENTER","addons","CENTER",0,0,true)
    count:SetScale(.9)
    s.sample={mode="fixed",headerUnderneath=v.bottom or false,zoneText="Dun Morogh",addonCount=1,coordinates=false,calendarAlarm=false,
        terrain="Natives Kartenwidget, Inhalt ortsabhängig"}
    if v.rotated then s.sample.mode="rotated" s.sample.heading=0 end
    if v.indicators then
        s:texture("mail","ui-hud-minimap-mail-icon","ARTWORK",0,nil,nil,"TOPLEFT","header","BOTTOMLEFT",0,0,true)
        s.sample.mail=true
        s.sample.coordinates={x=42,y=58}
    end
    local ok,map=pcall(S.privateMap,s,s.root)
    if ok then
        map:SetSize(198,198)
        s:place("mapViewport",map,"ui-hud-minimap-frame-generic-mask","nativeRenderer","CENTER","compass","CENTER",0,0,true)
        -- A child frame draws above the parent's regions. Layer compass above the map and cluster controls above compass.
        local front=CreateFrame("Frame",nil,s.root)
        front:SetAllPoints(s.root)
        front:SetFrameLevel(map:GetFrameLevel()+1)
        if s.nodes.underlay then s.nodes.underlay:SetParent(front) end
        s.nodes.compass:SetParent(front)
        local chrome=CreateFrame("Frame",nil,s.root)
        chrome:SetAllPoints(s.root)
        chrome:SetFrameLevel(front:GetFrameLevel()+1)
        for _,key in ipairs({"header","zone","trackingBack","tracking","calendar","addons","addonCount"}) do
            s.nodes[key]:SetParent(chrome)
        end
        if s.nodes.mail then s.nodes.mail:SetParent(chrome) end
        s.frontLevel=chrome:GetFrameLevel()+1
    else
        local viewport=CreateFrame("Frame",nil,s.root)
        viewport:SetSize(198,198)
        s:place("mapViewport",viewport,"ui-hud-minimap-frame-generic-mask","layout","CENTER","compass","CENTER",0,0,true)
        s.partial=true
        s.sample.omissions={{region="mapViewport",status="Nicht verfügbar",reason="Kein isolierter nativer Kartenrenderer"}}
        s.sample.terrain=S.unavailable("Kein isolierter nativer Kartenrenderer")
    end
    if v.zoom then
        s.sample.zoomControls=true
        local zoomIn=s:texture("zoomIn","ui-hud-minimap-zoom-in","ARTWORK",0,17,17,"CENTER","mapViewport","CENTER",88,-68,true)
        local zoomOut=s:texture("zoomOut","ui-hud-minimap-zoom-out","ARTWORK",0,17,9,"CENTER","mapViewport","CENTER",72,-84,true)
        zoomIn:SetParent(s.nodes.header:GetParent())
        zoomOut:SetParent(s.nodes.header:GetParent())
    end
    if v.indicators then
        local text=assert(MINIMAP_PLAYER_COORDS_INTEGER,L("Missing coordinate format")):format(42,58)
        local coords=s:font("coordinates","GameFontHighlightSmall",text,90,10,"CENTER","BOTTOM","mapViewport","BOTTOM",0,-18,true)
        coords:SetParent(s.nodes.header:GetParent())
    end
end

local function actions(s,v)
    local n=v.count
    local horizontal=v.axis=="x"
    local span=45+(n-1)*47
    s.root:SetSize(horizontal and span or 45,horizontal and 45 or span)
    s.sample={slots=n,axis=v.axis,padding=2,iconSize=45,firstSlotSpell=v.spell,barArt=false}
    if v.columns then
        s.root:SetSize(v.columns*47-2,math.ceil(n/v.columns)*47-2)
        s.sample.columns=v.columns
    end
    for i=1,n do
        local id="slot"..i
        local x=horizontal and (i-1)*47 or 0
        local y=horizontal and 0 or -(i-1)*47
        if v.columns then x=((i-1)%v.columns)*47 y=-math.floor((i-1)/v.columns)*47 end
        s:texture(id,"UI-HUD-ActionBar-IconFrame-Background","BACKGROUND",0,45,45,
            "TOPLEFT",nil,"TOPLEFT",x,y,true)
        if i==1 and v.spell then
            local file=C_Spell.GetSpellTexture(v.spell)
            assert(file and file>0,L("No Forever spell icon for ")..v.spell)
            local key="spell:"..v.spell
            s.resources[key]={type="spellIcon",spellID=v.spell,fileID=file}
            local icon=s.root:CreateTexture(nil,"BACKGROUND")
            icon:SetSize(45,45)
            icon:SetTexture(file)
            s:place(id.."Icon",icon,key,"texture","CENTER",id,"CENTER",0,0,true)
            s:mask(id.."Mask",icon,"UI-HUD-ActionBar-IconFrame-Mask",45,45,id,"CENTER",0,0,id.."Icon")
        end
        s:texture(id.."Border","UI-HUD-ActionBar-IconFrame-AddRow","OVERLAY",0,51,51,"TOPLEFT",id,"TOPLEFT")
    end
end

local function tracker(s,v)
    local full=v.id~="empty"
    s.native="ObjectiveTrackerFrame"
    local function track(id,obj,resource,p,relative,other,x,y,role)
        s:register(id,obj,resource,role or "texture",{point=p,relative=relative,relativePoint=other,dx=x,dy=y},true)
    end
    local function objective(id,obj,parent,dash)
        track(id,obj,"ObjectiveTrackerLineFont","TOP",parent,"TOP",0,0,"font")
        local part=s.parts[#s.parts]
        part.layoutAnchors={part.anchor,
            {point="LEFT",relative=dash,relativePoint="RIGHT",dx=0,dy=0},
            {point="RIGHT",relative=parent,relativePoint="RIGHT",dx=0,dy=0}}
    end
    s.root:SetSize(260,32)
    local primary=CreateFrame("Frame",nil,s.root,"ObjectiveTrackerContainerHeaderTemplate")
    primary:SetPoint("TOPLEFT",s.root,"TOPLEFT")
    primary.MinimizeButton:SetScript("OnClick",nil)
    primary.MinimizeButton:EnableMouse(false)
    if primary.FilterButton then primary.FilterButton:Hide() end
    primary:EnableMouse(false)
    primary:SetCollapsed(not full)
    primary.Text:SetText(assert(TRACKER_ALL_OBJECTIVES))
    local mainAtlas="ui-questtracker-primary-objective-header"
    local controlAtlas=full and "ui-questtrackerbutton-collapse-all" or "ui-questtrackerbutton-expand-all"
    s:atlasInfo(mainAtlas)
    s:atlasInfo(controlAtlas)
    track("primary",primary,"ObjectiveTrackerContainerHeaderTemplate","TOPLEFT","native","TOPLEFT",0,0,"layout")
    track("primaryArt",primary.Background,mainAtlas,"CENTER","primary","CENTER",0,0)
    track("primaryTitle",primary.Text,"ObjectiveTrackerHeaderFont","LEFT","primary","LEFT",7,0,"font")
    track("primaryToggle",primary.MinimizeButton:GetNormalTexture(),controlAtlas,"RIGHT","primary","RIGHT",-1,0)
    s.resources.ObjectiveTrackerHeaderFont={type="font"}
    s.sample={rows=full and 1 or 0,collapsed=not full,backgroundOpacity=0,poi=false,filter=false}
    if not full then return end
    local header=CreateFrame("Frame",nil,s.root,"ObjectiveTrackerModuleHeaderTemplate")
    header:SetPoint("TOPLEFT",s.root,"TOPLEFT",0,-38)
    header.Text:SetText(assert(TRACKER_HEADER_QUESTS))
    header.MinimizeButton:SetScript("OnClick",nil)
    header.MinimizeButton:EnableMouse(false)
    header:EnableMouse(false)
    track("nativeHeader",header,"ObjectiveTrackerModuleHeaderTemplate","TOPLEFT","native","TOPLEFT",0,-38,"layout")
    track("nativeToggle",header.MinimizeButton,"ObjectiveTrackerModuleMinimizeButtonTemplate","RIGHT","nativeHeader","RIGHT",1,0,"layout")
    local headerAtlas="UI-QuestTracker-Secondary-Objective-Header"
    local toggleAtlas="ui-questtrackerbutton-secondary-collapse"
    s:atlasInfo(headerAtlas)
    s:atlasInfo(toggleAtlas)
    track("header",header.Background,headerAtlas,"CENTER","nativeHeader","CENTER",0,0)
    track("headerTitle",header.Text,"ObjectiveTrackerHeaderFont","LEFT","nativeHeader","LEFT",7,0,"font")
    track("toggle",header.MinimizeButton:GetNormalTexture(),toggleAtlas,"CENTER","nativeToggle","CENTER",0,0)
    s.sample.questID=182
    s.sample.creatureID=706
    do
        local title=s:font("quest","ObjectiveTrackerLineFont",L("A Troll Cave"),240,nil,"LEFT","TOPLEFT",nil,"TOPLEFT",20,-74,true)
        local color=OBJECTIVE_TRACKER_COLOR.Header
        title:SetTextColor(color.r,color.g,color.b)
        local line=CreateFrame("Frame",nil,s.root,"ObjectiveTrackerLineTemplate")
        line:SetScript("OnHyperlinkClick",nil)
        line:EnableMouse(false)
        line:SetWidth(240)
        line:SetPoint("TOPLEFT",title,"BOTTOMLEFT",0,-4)
        line.Text:SetText(L("Frostmane Troll Whelp: 2/5"))
        local normal=OBJECTIVE_TRACKER_COLOR.Normal
        line.Text:SetTextColor(normal.r,normal.g,normal.b)
        line.Dash:SetTextColor(normal.r,normal.g,normal.b)
        line:SetHeight(math.max(12,math.ceil(line.Text:GetStringHeight())))
        track("nativeLine",line,"ObjectiveTrackerLineTemplate","TOPLEFT","quest","BOTTOMLEFT",0,-4,"layout")
        track("dash",line.Dash,"ObjectiveTrackerLineFont","TOPLEFT","nativeLine","TOPLEFT",0,1,"font")
        objective("objective",line.Text,"nativeLine","dash")
        s.root:SetHeight(74+title:GetHeight()+4+line:GetHeight())
        if v.id=="multi" then
            s.sample.rows=3
            s.sample.exampleText=true
            local nextTitle=s:font("secondQuest","ObjectiveTrackerLineFont",
                L("The Expedition's Lost Supplies in the Snowy Valley"),240,nil,"LEFT","TOPLEFT","nativeLine","BOTTOMLEFT",0,-8,true)
            nextTitle:SetTextColor(color.r,color.g,color.b)
            local extra=CreateFrame("Frame",nil,s.root,"ObjectiveTrackerLineTemplate")
            extra:SetScript("OnHyperlinkClick",nil)
            extra:EnableMouse(false)
            extra:SetWidth(240)
            extra.Text:SetText(L("Supply crates found · 3/5"))
            extra:SetHeight(math.max(12,math.ceil(extra.Text:GetStringHeight())))
            extra.Text:SetTextColor(normal.r,normal.g,normal.b)
            extra.Dash:SetTextColor(normal.r,normal.g,normal.b)
            s:place("secondLine",extra,"ObjectiveTrackerLineTemplate","layout","TOPLEFT","secondQuest","BOTTOMLEFT",0,-4)
            track("secondDash",extra.Dash,"ObjectiveTrackerLineFont","TOPLEFT","secondLine","TOPLEFT",0,1,"font")
            objective("secondObjective",extra.Text,"secondLine","secondDash")
            local block=CreateFrame("Frame",nil,s.root,"ObjectiveTrackerProgressBarTemplate")
            block:Show()
            s:place("progressBlock",block,"ObjectiveTrackerProgressBarTemplate","layout","TOPLEFT","secondLine","BOTTOMLEFT",0,-4)
            local bar=block.Bar
            bar:EnableMouse(false)
            bar:SetValue(60)
            bar.Label:SetText("60 %")
            s.resources.ObjectiveTrackerProgressBarTemplate={type="template",name="ObjectiveTrackerProgressBarTemplate"}
            track("progress",bar,"ObjectiveTrackerProgressBarTemplate","RIGHT","progressBlock","RIGHT",15,0,"statusbar")
            track("progressText",bar.Label,"GameFontHighlightMedium","CENTER","progress","CENTER",0,-1,"font")
            s.resources.GameFontHighlightMedium={type="font"}
            local template="ObjectiveTrackerProgressBarTemplate"
            track("progressBorderLeft",bar.BorderLeft,template,"LEFT","progress","LEFT",-3,0)
            track("progressBorderRight",bar.BorderRight,template,"RIGHT","progress","RIGHT",3,0)
            track("progressBorderMid",bar.BorderMid,template,"TOPLEFT","progressBorderLeft","TOPRIGHT",0,0)
            local mid=s.parts[#s.parts]
            mid.layoutAnchors={mid.anchor,{point="BOTTOMRIGHT",relative="progressBorderRight",relativePoint="BOTTOMLEFT",dx=0,dy=0}}
            s.root:SetHeight(s.root:GetHeight()+16+nextTitle:GetHeight()+extra:GetHeight()+25)
        end
    end
end

local function xp(s,v)
    local pad=v.id=="gamepad"
    local w,n=pad and 596 or 1192,pad and 10 or 20
    local stacked=v.id=="stacked"
    -- Secondary (XP) is below Main (reputation) with a -1 spacer in Camelot.
    s.root:SetSize(w,stacked and 33 or 17)
    local rested=v.id=="rested"
    local reputation=v.id=="reputation" or v.id=="max"
    s.sample={segments=n,rested=rested,gamepad=pad,maximumLevel=v.id=="max"}
    if stacked or reputation then
        s.sample.reputationPercent=42
        s.sample.trackedFaction=true
        s.native="MainStatusTrackingBarContainer"
    end
    if not reputation then s.sample.experiencePercent=42 end
    s.sample.example=true
    local dividers={}
    local function strip(isReputation,bottom)
        local first=#s.parts+1
        local key=stacked and isReputation and "rep_" or ""
        local mid=stacked and bottom-8 or 0
        local bgAtlas="UI-HUD-ExperienceBar-Background"
        s:atlasInfo(bgAtlas)
        local bg=CreateFrame("Frame",nil,s.root,"ForeverUIStudioXPBackgroundTemplate")
        bg:SetSize(w-3,14)
        bg:SetPoint("BOTTOMLEFT",s.root,"BOTTOMLEFT",1,bottom+2)
        s:register(key.."background",bg.Background,bgAtlas,"texture",
            {point="BOTTOMLEFT",relative="native",relativePoint="BOTTOMLEFT",dx=1,dy=bottom+2})
        local fill=isReputation and "Reputation-Faction-Green" or rested and "Rested" or "Experience"
        local id=isReputation and "reputation" or "experience"
        s:bar(id,"UI-HUD-ExperienceBar-Fill-"..fill,w-3,14,42,"BOTTOMLEFT",nil,"BOTTOMLEFT",1,bottom+2,true)
        s.nodes[id]:SetFrameLevel(bg:GetFrameLevel()+1)
        if rested then
            s.sample.restedUntilPercent=72
            local prediction=s:texture("prediction","UI-HUD-ExperienceBar-Fill-Prediction","ARTWORK",-1,(w-3)*.72,11,
                "BOTTOMLEFT",nil,"BOTTOMLEFT",1,bottom+2,true)
            prediction:SetParent(bg)
            prediction:SetTexCoord(0,.72,0,1)
        end
        local atlas="UI-HUD-ExperienceBar-Frame"
        s:atlasInfo(atlas)
        local overlay=CreateFrame("Frame",nil,s.root,"ForeverUIStudioXPBorderTemplate")
        overlay:SetSize(w,17)
        overlay:SetPoint("BOTTOMLEFT",s.root,"BOTTOMLEFT",0,bottom)
        overlay:SetFrameLevel(s.nodes[id]:GetFrameLevel()+1)
        s:register(key.."border",overlay.BarFrameTexture,atlas,"texture",
            {point="CENTER",relative="native",relativePoint="CENTER",dx=0,dy=mid})
        local divider="ui-hud-experiencebar-divider"
        s:atlasInfo(divider)
        for i=1,n-1 do
            local d=CreateFrame("Frame",nil,overlay,"StatusBarDividerTemplate")
            local x=w*i/n
            PixelUtil.SetPoint(d,"LEFT",s.root,"LEFT",x,mid)
            dividers[#dividers+1]={frame=d,x=x,y=mid}
            s:register(key.."divider"..i,d.BarDividerTexture,divider,"texture",
                {point="LEFT",relative="native",relativePoint="LEFT",dx=x,dy=mid,snapping="PixelUtil.SetPoint"},false)
        end
        if rested then
            local pip=s:texture("restedTick","UI-HUD-ExperienceBar-Frame-Pip","OVERLAY",4,10,14,
                "CENTER","experience","LEFT",(w-3)*.72,0,true)
            pip:SetParent(overlay)
        end
        if stacked then
            for i=first,#s.parts do s.parts[i].module=isReputation and "reputation" or "xp" end
        end
    end
    strip(reputation,0)
    if stacked then
        s.native="MainStatusTrackingBarContainer + SecondaryStatusTrackingBarContainer"
        strip(true,16)
    end
    function s:onScale()
        for _,entry in ipairs(dividers) do
            entry.frame:ClearAllPoints()
            PixelUtil.SetPoint(entry.frame,"LEFT",s.root,"LEFT",entry.x,entry.y)
        end
    end
end

local function variants(...)
    local list={...}
    for _,v in ipairs(list) do v.id,v.label,v.exportLabel=v[1],L(v[2]),S.schemaText(v[2]) end
    return list
end
local function item(id,label,native,templates,build,vs,paths)
    local src={frameXML="https://github.com/Gethe/wow-ui-source/tree/d9c22e32cb240afb82bb2ecefbb78ef935333f59",
        compatibleFrameXML="https://github.com/Gethe/wow-ui-source/tree/733304ddcbc8d5253be566457fd2e95f59985d76",
        resources="https://github.com/Ketho/BlizzardInterfaceResources/tree/bac27281b3eefc8d1cce526c96ad63a2039d41ad",
        baselineBuild=71139,files=paths}
    return {id=id,label=L(label),native=native,templates=templates,build=build,variants=vs,sources=src}
end
S.items={
    item("player","PlayerFrame","PlayerFrame",{"PlayerLevelTextTemplate","PlayerLevelBackgroundCircleTemplate"},unit,
        variants({"full","Full bars"},{"partial","Partially filled bars"},
            {"rage","Rage",power="Rage"},{"energy","Energy",power="Energy"},
            {"focus","Focus",power="Focus"},{"runic","Runic power",power="RunicPower"},
            {"alliance","PvP · Alliance",pvp="Alliance"},{"horde","PvP · Horde",pvp="Horde"},
            {"combat","In combat · Still"},{"resting","Resting · Still"},{"threat","Threat outside combat"},
            {"leader","Party leader",group="Leader"},{"guide","Dungeon guide",group="Guide"},
            {"text","Bars · Percent and value",text=true}),
        {"Blizzard_UnitFrame/Mainline/PlayerFrame.xml","Blizzard_UnitFrame/Mainline/PlayerFrame.lua","Blizzard_UnitFrame/Mainline/PowerBarColorUtil.lua","Blizzard_UnitFrame/Camelot/UnitFramePvPIndicatorStyle.lua","Blizzard_UnitFrame/Camelot/PlayerFrame.lua","Blizzard_UnitFrame/Camelot/PlayerFrameTemplates.xml","Blizzard_CharacterCreate/Camelot/Blizzard_CharacterCreate.lua","Blizzard_TextStatusBar/TextStatusBar.lua","Blizzard_Fonts_Shared/Mainline/GameFontStyles.xml"}),
    item("target","TargetFrame","TargetFrame",{"TargetFrameTemplate","LevelTextTemplate","LevelBackgroundCircleTemplate"},unit,
        variants({"normal","Normal · Tapped"},{"elite","Elite · Tapped"},
            {"friendly","Friendly",reaction=5},{"neutral","Neutral",reaction=4},{"hostile","Hostile",reaction=2},
            {"rare","Rare",reaction=2,classification="rare"},{"boss","Boss",reaction=2,classification="boss"},
            {"tot","Target of target",capture=targetOfTarget},
            {"high","Unknown level",reaction=2,level=-1},{"easy","Easy target",reaction=2,difficulty="Easy",level=27},
            {"minus","Minor enemy · No mana",reaction=2,classification="minus"},
            {"alliance","PvP · Alliance",pvp="Alliance",reaction=2},{"horde","PvP · Horde",pvp="Horde",reaction=2},
            {"leader","Party leader",group="Leader",reaction=5},{"text","Bars · Percent and value",reaction=2,text=true}),
        {"Blizzard_UnitFrame/Mainline/TargetFrame.xml","Blizzard_FrameXMLBase/Constants.lua","Blizzard_FrameXMLUtil/Mainline/DifficultyUtil.lua","Blizzard_UnitFrame/Mainline/TargetFrame.lua","Blizzard_UnitFrame/Camelot/TargetFrame.lua","Blizzard_UnitFrame/Camelot/TargetFrameUtils.lua","Blizzard_UnitFrame/Camelot/TargetFrameTemplates.xml","Blizzard_UnitFrame/Camelot/UnitFramePvPIndicatorStyle.lua","Blizzard_CharacterCreate/Camelot/Blizzard_CharacterCreate.lua","Blizzard_TextStatusBar/TextStatusBar.lua","Blizzard_Fonts_Shared/Mainline/GameFontStyles.xml"}),
    item("minimap","Minimap","MinimapCompassTexture",{},minimap,variants({"cluster","Round minimap · Full view",capture=minimapCluster},{"fixed","Compass frame · Isolated"},
            {"rotated","Rotating · Still at 0°",rotated=true,capture=minimapCluster},
            {"indicators","Mail and coordinates",indicators=true,capture=minimapCluster},
            {"zoom","Zoom buttons shown",zoom=true,capture=minimapCluster},
            {"bottom","Header below map",bottom=true,capture=minimapCluster}),
        {"Blizzard_Minimap/Mainline/Minimap.xml","Blizzard_Minimap/Camelot/MinimapIndicatorFrameTemplate.xml","Blizzard_Minimap/Camelot/MinimapMailFrameTemplate.xml","Blizzard_Minimap/Mainline/Minimap.lua","Blizzard_Minimap/Camelot/Minimap.lua","Blizzard_Minimap/Camelot/MinimapZoneTextButton.xml","Blizzard_Minimap/Camelot/MinimapTrackingButton.xml","Blizzard_Minimap/Camelot/GameTimeFrameTemplate.xml","Blizzard_Minimap/Camelot/AddonCompartment.xml","Blizzard_Minimap/Camelot/AddonCompartment.lua"}),
    item("quests","Quest Tracker","QuestObjectiveTracker",{"ObjectiveTrackerContainerHeaderTemplate","ObjectiveTrackerModuleHeaderTemplate","ObjectiveTrackerLineTemplate"},tracker,
        variants({"empty","Collapsed · No objectives"},{"line","Expanded · One objective"},{"multi","Two quests · Progress"}),
        {"Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerModule.xml","Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerShared.xml","Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerModule.lua","Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerBlock.lua","Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerFonts.xml","Blizzard_ObjectiveTracker/Blizzard_ObjectiveTracker.xml","Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerContainer.xml","Blizzard_ObjectiveTracker/Blizzard_ObjectiveTrackerContainer.lua","Blizzard_NewPlayerExperience/Camelot/Blizzard_TutorialData.lua"}),
    item("actions","Action Bars","MainActionBar",{},S.buildActionBar,
        variants({"h6","Horizontal · 6",axis="x",count=6,capture=actions},{"v6","Vertical · 6",axis="y",count=6,capture=actions},{"h12","Horizontal · 12",axis="x",count=12,capture=actions},{"v12","Vertical · 12",axis="y",count=12,capture=actions},{"attack","6 slots · Attack",axis="x",count=6,spell=6603,capture=actions},{"modular","Action bar modules"},
            {"grid","Two rows · 6 × 2",axis="x",columns=6,count=12,capture=actions},
            {"compact","Three rows · 4 × 3",axis="x",columns=4,count=12,capture=actions}),
        {"Blizzard_EditMode/Camelot/EditModePresetLayoutConstants.lua","Blizzard_EditMode/Shared/EditModeManager.lua","Blizzard_EditMode/Mainline/EditModePresetLayouts.lua","Blizzard_MicroMenu/Mainline/MainMenuBarMicroMenuTemplate.xml","Blizzard_ActionBar/Mainline/MainActionBar.xml","Blizzard_ActionBar/Camelot/MainMenuBarEndCaps.xml","Blizzard_ActionBar/Mainline/ActionButtonTemplate.xml","Blizzard_ActionBar/Shared/ActionButton.lua","Blizzard_ActionBar/Mainline/ActionButtonOverrides.lua","Blizzard_ActionBar/Shared/MultiActionBars.xml","Blizzard_MicroMenu/Camelot/MainMenuBarMicroMenu.xml","Blizzard_MainMenuBarBagButtons/Camelot/MainMenuBarBagButtons.xml","Blizzard_StatusTrackingBar/Camelot/StatusTrackingBarConstants.lua","Blizzard_SharedXML/GameRulesUtil.lua"}),
    item("xp","XP bar","MainStatusTrackingBarContainer",{"ExpStatusBarTemplate","StatusBarDividerTemplate"},xp,
        variants({"keyboard","Keyboard · 20 segments"},{"gamepad","Gamepad · 10 segments"},
            {"rested","Rested · 42 to 72%"},{"reputation","Reputation · Friendly"},
            {"max","Max level · Tracked reputation"},{"stacked","Reputation above XP · Two bars"}),
        {"Blizzard_StatusTrackingBar/Camelot/StatusTrackingBarConstants.lua","Blizzard_StatusTrackingBar/Shared/StatusTrackingManager.lua","Blizzard_EditMode/Camelot/EditModePresetLayoutConstants.lua","Blizzard_EditMode/Shared/EditModeManager.lua","Blizzard_StatusTrackingBar/Mainline/StatusTrackingManagerOverrides.lua","Blizzard_StatusTrackingBar/Mainline/ExpBarOverrides.lua","Blizzard_StatusTrackingBar/Mainline/ExpBar.xml","Blizzard_StatusTrackingBar/Shared/ExpBar.lua","Blizzard_StatusTrackingBar/Mainline/ReputationBarOverrides.lua","Blizzard_StatusTrackingBar/Mainline/StatusTrackingBarTemplate.xml","Blizzard_StatusTrackingBar/Mainline/StatusTrackingBar.xml"})
}
