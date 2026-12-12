local _,S=...
local G=S.geometry

S.actionModules={
    {id="main",label="Hauptleiste",default=true},
    {id="micro",label="Mikromenü",default=true},
    {id="keyring",label="Schlüsselbund",default=true},
    {id="bags",label="Taschen und Rucksack",default=true},
    {id="xp",label="XP-Leiste",default=true},
    {id="left",label="Greif links",default=true},
    {id="right",label="Greif rechts",default=true},
    {id="bar2",label="ActionBar 2",default=false},
    {id="bar3",label="ActionBar 3",default=false},
    {id="page",label="Seitenumschaltung",default=false},
}
function S.defaultActionModules()
    local result={}
    for _,m in ipairs(S.actionModules) do result[m.id]=m.default end
    return result
end

-- Keep one private widget per drawable, independent of how many module combinations are used.
local function image(s,id,asset,layer,sub,w,h,x,y)
    local obj=s.images[id] or s.root:CreateTexture(nil,layer,nil,sub)
    s.images[id]=obj
    local key=asset
    if type(asset)=="number" then
        obj:SetTexture(asset)
        obj:SetTexCoord(0,1,0,1)
        key="file:"..asset
        s.resources[key]={type="file",id=asset}
    elseif asset:find("\\",1,true) then
        obj:SetTexture(asset)
        obj:SetTexCoord(0,1,0,1)
        s.resources[key]={type="file",path=asset}
    else
        if not s.resources[asset] then s:atlasInfo(asset) end
        obj:SetAtlas(asset)
    end
    obj:SetSize(w,h)
    obj:Show()
    s:place(id,obj,key,"texture","BOTTOMLEFT",nil,"BOTTOMLEFT",x,y,true)
end

local function slotData(prefix,index,offset)
    local button=_G[prefix..index]
    local slot=offset+index
    if offset==0 then
        if button and G.number(button.action) and button.action>0 then
            slot=button.action
        elseif GetActionBarPage then
            slot=12*(GetActionBarPage()-1)+index
        end
    end
    local getTexture=C_ActionBar and C_ActionBar.GetActionTexture or GetActionTexture
    local file=getTexture and getTexture(slot)
    local hotkey=button and button.HotKey
    local text=hotkey and hotkey:IsShown() and hotkey:GetText()
    if issecretvalue and issecretvalue(text) then text=nil end
    return file,text
end

local rowWidth=12*47-2
-- MainActionBar:UpdateDividers uses a native, vertically sliced 12-unit separator.
local function divider(s,id,x,y)
    local template="HorizontalDividerTemplate"
    local d=s.images[id] or CreateFrame("Frame",nil,s.root,template)
    s.images[id]=d
    d:SetSize(12,45)
    d:Show()
    s.resources[template]={type="template",name=template}
    s:place(id,d,template,"frame","BOTTOMLEFT",nil,"BOTTOMLEFT",x-7,y,false)
end

local function iconMask(s,iconId,w,h,atlas)
    local id=iconId.."Mask"
    atlas=atlas or "UI-HUD-ActionBar-IconFrame-Mask"
    if not s.resources[atlas] then s:atlasInfo(atlas) end
    local mask=s.images[id]
    if not mask then
        mask=s.root:CreateMaskTexture()
        s.images[id]=mask
        mask:SetAtlas(atlas,false,nil,true,"CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
        s.images[iconId]:AddMaskTexture(mask)
    end
    mask:SetSize(w,h)
    mask:Show()
    s:place(id,mask,atlas,"mask","CENTER",iconId,"CENTER",0,0,false)
end

local function row(s,id,prefix,offset,start,y)
    local main=id=="main"
    if main then image(s,"mainFrame","UI-HUD-ActionBar-Frame","BACKGROUND",-3,rowWidth+10,56,start-6,y-5) end
    for i=1,12 do
        local key=id.."Slot"..i
        local x=start+(i-1)*47
        local bg=main and "UI-HUD-ActionBar-IconFrame-Slot" or "UI-HUD-ActionBar-IconFrame-Background"
        image(s,key,bg,"BACKGROUND",0,45,45,x,y)
        local ok,file,text=pcall(slotData,prefix,i,offset)
        if ok and G.number(file) and file>0 then
            image(s,key.."Icon",file,"ARTWORK",0,45,45,x,y)
            iconMask(s,key.."Icon",64,64)
        end
        local art=main and "UI-HUD-ActionBar-IconFrame" or "UI-HUD-ActionBar-IconFrame-AddRow"
        image(s,key.."Rim",art,"OVERLAY",0,main and 46 or 51,main and 45 or 51,x,main and y or y-6)
        if main and i>1 then divider(s,key.."Divider",x,y) end
        if ok and type(text)=="string" and text~="" then
            local f=s.labels[key] or s.root:CreateFontString(nil,"OVERLAY","NumberFontNormalSmallGray")
            s.labels[key]=f
            f:SetText(text)
            f:SetSize(37,10)
            f:SetJustifyH("RIGHT")
            f:Show()
            s.resources.NumberFontNormalSmallGray={type="font"}
            s:place(key.."Key",f,"NumberFontNormalSmallGray","font","TOPRIGHT",key,"TOPRIGHT",-4,-5,false)
        end
    end
end

-- Render the local client assets even when the corresponding Blizzard frames are hidden.
local function caption(s,id,text,w,h,x,y,font)
    font=font or "NumberFontNormal"
    local f=s.labels[id] or s.root:CreateFontString(nil,"OVERLAY",font)
    s.labels[id]=f
    f:SetText(text)
    f:SetSize(w,h)
    f:SetJustifyH("CENTER")
    f:Show()
    s.resources[font]={type="font"}
    s:place(id,f,font,"font","BOTTOMLEFT",nil,"BOTTOMLEFT",x,y,false)
end

local microButtons={
    {"Character","ButtonBG"},{"Profession","Professions"},{"Spellbook","SpellbookAbilities"},
    {"Talent","SpecTalents"},{"Legacy","Legacy"},{"QuestLog","Questlog"},{"Housing","Housing",true},
    {"Guild","GuildCommunities"},{"LFD","Groupfinder"},{"Collections","Collections"},
    {"EJ","AdventureGuide",true},{"Help","GameMenu",true},{"Store","Shop"},{"MainMenu","GameMenu"},
}
local function microMenu(s,start)
    local x=start
    for _,entry in ipairs(microButtons) do
        local name,kit=entry[1],entry[2]
        local original=_G[name.."MicroButton"]
        if original and original:IsForbidden() then original=nil end
        local enabledInLayout
        if MicroMenu and not MicroMenu:IsForbidden() and G.number(MicroMenu.numButtons) and MicroMenu.numButtons>0 then
            enabledInLayout=original and original.layoutIndex and original:IsShown()
        else
            enabledInLayout=not entry[3] or (original and original.layoutIndex and original:IsShown())
        end
        if enabledInLayout then
            local atlas="UI-HUD-MicroMenu-"..kit.."-Up"
            if name~="Character" and original and not original:IsEnabled() then
                local disabled="UI-HUD-MicroMenu-"..kit.."-Disabled"
                if C_Texture.GetAtlasInfo(disabled) then atlas=disabled end
            end
            if name~="Character" then
                image(s,"micro"..name.."Background","UI-HUD-MicroMenu-ButtonBG-Up","BACKGROUND",0,32,40,x,4)
            end
            image(s,"micro"..name,atlas,"ARTWORK",0,32,40,x,4)
            if name=="Character" then
                local portrait=s.images.microPortrait or s.root:CreateTexture(nil,"ARTWORK",nil,1)
                s.images.microPortrait=portrait
                SetPortraitTexture(portrait,"player")
                portrait:SetTexCoord(.2,.8,.0666,.9)
                portrait:SetSize(18,26)
                portrait:Show()
                s.resources["portrait:player"]={type="unitPortrait",unit="player"}
                s:place("microPortrait",portrait,"portrait:player","texture","CENTER","microCharacter","CENTER",0,0,false)
                iconMask(s,"microPortrait",35,65,"UI-HUD-MicroMenu-Portrait-Mask")
            end
            x=x+27
        end
    end
    local width=x-start+5
    image(s,"microFrame","UI-HUD-ActionBar-Frame","BACKGROUND",-3,width+16,56,start-8,-4)
    image(s,"microBackdrop","UI-HUD-ActionBar-IconFrame-Background","BACKGROUND",-4,width+43,60,start-21,-4)
    return start+width
end

local function keyring(s,x)
    image(s,"keyringIcon","UI-HUD-ActionBar-Keyring-Small","ARTWORK",0,33,45,x,0)
    image(s,"keyringRim","UI-HUD-ActionBar-IconFrame-Bags","OVERLAY",0,33,45,x,0)
    iconMask(s,"keyringIcon",49,61)
    return x+33
end

local function bags(s,start)
    local x=start
    for bag=5,1,-1 do
        local slot=C_Container and C_Container.ContainerIDToInventoryID and C_Container.ContainerIDToInventoryID(bag)
        local file=slot and GetInventoryItemTexture and GetInventoryItemTexture("player",slot)
        local id="bag"..bag
        image(s,id.."Background","UI-HUD-ActionBar-IconFrame-Background","BACKGROUND",0,45,45,x,0)
        local asset=G.number(file) and file>0 and file or "UI-HUD-ActionBar-IconFrame-Slot"
        image(s,id.."Icon",asset,"ARTWORK",0,45,45,x,0)
        image(s,id.."Rim",bag==5 and "UI-HUD-ActionBar-IconFrame" or "UI-HUD-ActionBar-IconFrame-Bags",
            "OVERLAY",0,46,45,x,0)
        iconMask(s,id.."Icon",61,61)
        divider(s,id.."Divider",x+47,0)
        x=x+47
    end
    image(s,"backpackIcon",[[Interface\Icons\ui-hud-actionbar-bag]],"ARTWORK",0,45,45,x,0)
    iconMask(s,"backpackIcon",61,61)
    image(s,"backpackRim","UI-HUD-ActionBar-IconFrame-Bags","OVERLAY",0,46,45,x,0)
    if C_Container and C_Container.CalculateTotalNumberOfFreeBagSlots then
        local free=C_Container.CalculateTotalNumberOfFreeBagSlots()
        if G.number(free) then caption(s,"backpackCount","("..free..")",45,14,x,1) end
    end
    return x+45
end

local function pager(s)
    local page=C_ActionBar and C_ActionBar.GetActionBarPage or GetActionBarPage
    image(s,"pageUp","UI-HUD-ActionBar-PageUpArrow-Up","OVERLAY",7,17,14,-21,29)
    caption(s,"pageNumber",tostring(page and page() or 1),17,10,-22,21,"GameFontNormal")
    s.labels.pageNumber:SetDrawLayer("OVERLAY",7)
    image(s,"pageDown","UI-HUD-ActionBar-PageDownArrow-Up","OVERLAY",7,17,14,-21,9)
end

local function xpStrip(s,width,y)
    local value=UnitXP and UnitXP("player")
    local max=UnitXPMax and UnitXPMax("player")
    local fraction=.8
    if G.number(value) and G.number(max) and max>0 then
        fraction=math.max(0,math.min(1,value/max))
        s.sample.xpSource="Spieler"
    else
        s.sample.xpSource="Beispiel"
    end
    s.sample.xpFraction=fraction
    image(s,"xpTrack","UI-HUD-ExperienceBar-Background","BACKGROUND",1,width-3,14,1,y+2)
    if fraction>0 then
        local rested=GetRestState and GetRestState()==1
        local atlas=rested and "UI-HUD-ExperienceBar-Fill-Rested" or "UI-HUD-ExperienceBar-Fill-Experience"
        image(s,"xpFill",atlas,"ARTWORK",0,(width-3)*fraction,14,1,y+2)
    end
    image(s,"xpFrame","UI-HUD-ExperienceBar-Frame","OVERLAY",1,width,17,0,y)
    for i=1,19 do
        image(s,"xpDivider"..i,"ui-hud-experiencebar-divider","OVERLAY",2,3,10,width*i/20,y+3.5)
    end
end

local function nativeEndCap(side,button)
    local caps=MainActionBar and MainActionBar.EndCaps
    local cap=caps and caps[side]
    if not cap or not button or cap:IsForbidden() or button:IsForbidden() then return end
    local anchor=G.rect(button)
    local texture=cap.Texture
    local art=texture and not texture:IsForbidden() and G.rect(texture)
    art=art or G.rect(cap)
    if not anchor or not art then return end
    local scale=45/(anchor.bottom-anchor.top)
    return (art.right-art.left)*scale,(art.bottom-art.top)*scale,(anchor.bottom-art.bottom)*scale
end

local function gryphon(s,left,right)
    local id=left and "left" or "right"
    local side=left and "LeftEndCap" or "RightEndCap"
    local button=left and ActionButton1 or (not left and MainMenuBarBackpackButton)
    local ok,w,h,y=pcall(nativeEndCap,side,button)
    if not ok or not w then
        -- Camelot's preset places the 154 × 95 end cap 5 units above the center of the 45-unit row.
        w,h,y=154,95,5+(45-95)/2
    end
    image(s,id.."Gryphon","ui-hud-actionbar-gryphon-"..id,"OVERLAY",5,w,h,left and 30-w or right-30,y)
end

function S.buildActionBar(s)
    local m=s.modules or S.defaultActionModules()
    s.images,s.labels=s.images or {},s.labels or {}
    for _,obj in pairs(s.images) do obj:Hide() end
    for _,obj in pairs(s.labels) do obj:Hide() end
    s.native="MainActionBar"
    s.parts,s.nodes,s.resources={}, {native=s.root}, {}
    s.partial,s.frontLevel=false,s.root:GetFrameLevel()
    s.sample={mode="Modulare ActionBar",modules={}}
    for _,module in ipairs(S.actionModules) do s.sample.modules[module.id]=m[module.id] end
    s.root:SetSize(1,1)
    local right=0
    if m.main then row(s,"main","ActionButton",0,0,0) right=rowWidth end
    if m.page then pager(s) end
    if m.micro then right=microMenu(s,m.main and right+4.5 or 0) end
    if m.keyring or m.bags then
        local start=right+(m.micro and 7 or (m.main and 2 or 0))
        right=start
        if m.keyring then right=keyring(s,right) end
        if m.bags then
            if m.keyring then
                right=right+2
                divider(s,"keyringDivider",right,0)
            end
            right=bags(s,right)
        end
        image(s,"bagsFrame","UI-HUD-ActionBar-Frame","BACKGROUND",-3,right-start+11,56,start-6,-5)
    end
    local width=right>0 and right or rowWidth
    local stackY=right>0 and 49 or 0
    if m.xp then
        -- The full keyboard dock has a fixed XP container in Camelot. Compact custom
        -- combinations retain the studio's reflow when a lower module is removed.
        local xpWidth=m.main and m.micro and m.keyring and m.bags and 1192 or width
        xpStrip(s,xpWidth,stackY)
        stackY=stackY+17+4
    end
    if m.left then gryphon(s,true,right) end
    if m.right then gryphon(s,false,right) end
    if m.bar2 then row(s,"bar2","MultiBarBottomLeftButton",60,22,stackY) end
    if m.bar3 then row(s,"bar3","MultiBarBottomRightButton",48,606,stackY) end
    s.root:SetSize(math.max(1,width),math.max(1,stackY+((m.bar2 or m.bar3) and 45 or 0)))
end
