local _,S=...
local L = S.L
local G=S.geometry

S.actionModules={
    {id="main",label=L("Main bar"),default=true},
    {id="micro",label=L("Micro menu"),default=true},
    {id="keyring",label=L("Keyring"),default=true},
    {id="bags",label=L("Bags and backpack"),default=true},
    {id="xp",label=L("XP bar"),default=true},
    {id="left",label=L("Left gryphon"),default=true},
    {id="right",label=L("Right gryphon"),default=true},
    {id="bar2",label=L("Action bar 2"),default=false},
    {id="bar3",label=L("Action bar 3"),default=false},
    {id="page",label=L("Page controls"),default=false},
}
function S.defaultActionModules()
    local result={}
    for _,m in ipairs(S.actionModules) do result[m.id]=m.default end
    return result
end

function S.copyActionModules(flags)
    local result=S.defaultActionModules()
    if flags~=nil then
        assert(type(flags)=="table",L("Invalid action bar modules"))
        for key,value in pairs(flags) do
            assert(result[key]~=nil and type(value)=="boolean",L("Unknown action bar module"))
            result[key]=value
        end
    end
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

local function currentPage()
    local getPage=C_ActionBar and C_ActionBar.GetActionBarPage or GetActionBarPage
    if not getPage then return 1 end
    local ok,page=pcall(getPage)
    return ok and G.number(page) and page>=1 and page or 1
end

local function slotData(prefix,index,offset,page)
    local button=_G[prefix..index]
    local slot=offset+index
    if offset==0 then
        if button and G.number(button.action) and button.action>0 then
            slot=button.action
        else
            slot=12*(page-1)+index
        end
    end
    local getTexture=C_ActionBar and C_ActionBar.GetActionTexture or GetActionTexture
    local file=getTexture and getTexture(slot)
    local hotkey=button and button.HotKey
    local text=hotkey and hotkey:IsShown() and hotkey:GetText()
    if issecretvalue and issecretvalue(text) then text=nil end
    local gamepad=hotkey and hotkey.GetHeight and hotkey:GetHeight()==16
    return file,text,slot,gamepad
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
    s.parts[#s.parts].maskOwner=iconId
end

local function public(value)
    assert(not (issecretvalue and issecretvalue(value)), L("Protected action value"))
    return value
end

-- Keep action labels on a private overlay above the cooldown swipe.
local function actionLabel(s,id,font,text,button,point,x,y,w,h,justify)
    if not s.textLayer then
        local layer=CreateFrame("Frame",nil,s.root)
        layer:SetAllPoints(s.root)
        s.textLayer=layer
    end
    s.textLayer:SetFrameLevel(s.root:GetFrameLevel()+2)
    s.frontLevel=math.max(s.frontLevel,s.textLayer:GetFrameLevel())
    local f=s.labels[id] or s.textLayer:CreateFontString(nil,"OVERLAY",font)
    s.labels[id]=f
    f:SetText(text)
    if w then f:SetSize(w,h) end
    f:SetJustifyH(justify or "RIGHT")
    f:Show()
    s.resources[font]={type="font"}
    s:place(id,f,font,"font",point,button,point,x,y,false)
end

local function actionState(s,key,slot,x,y)
    local api=C_ActionBar
    if not api then return end
    local icon=s.images[key.."Icon"]
    local state={slot=slot}
    s.sample.actions[key]=state
    if api.IsUsableAction then
        local usable,lowPower=api.IsUsableAction(slot)
        state.usable=public(usable)
        if not usable then
            if public(lowPower) then icon:SetVertexColor(.5,.5,1)
            else icon:SetVertexColor(.4,.4,.4) end
        end
    end
    if api.IsCurrentAction then
        state.active=(public(api.IsCurrentAction(slot)) or
            (api.IsAutoRepeatAction and public(api.IsAutoRepeatAction(slot)))) and
            not (api.IsAutoCastPetAction and public(api.IsAutoCastPetAction(slot))) or false
        if state.active then
            image(s,key.."Checked","UI-HUD-ActionBar-IconFrame-Mouseover","OVERLAY",1,46,45,x,y)
            s.images[key.."Checked"]:SetBlendMode("ADD")
        end
    end
    if api.IsEquippedAction and public(api.IsEquippedAction(slot)) then
        image(s,key.."Equipped","UI-HUD-ActionBar-IconFrame-Border","OVERLAY",0,46,45,x,y)
        s.images[key.."Equipped"]:SetVertexColor(0,1,0,.5)
        state.equipped=true
    end
    if api.UsesActionText and api.GetActionText and public(api.UsesActionText(slot)) then
        local name=public(api.GetActionText(slot))
        if name and name~="" then
            actionLabel(s,key.."Name","GameFontHighlightSmallOutline",name,key,"BOTTOM",0,2,36,10,"CENTER")
        end
    end
    if api.GetActionDisplayCount then
        local count=public(api.GetActionDisplayCount(slot))
        if count and count~="" then
            actionLabel(s,key.."Count","NumberFontNormal",count,key,"BOTTOMRIGHT",-5,5)
        end
    end
    if not api.GetActionCooldown then return end
    local info=public(api.GetActionCooldown(slot))
    if not info or not public(info.isActive) then return end
    local start,duration,rate=public(info.startTime),public(info.duration),public(info.modRate)
    assert(G.number(start) and G.number(duration) and duration>0,L("Cannot measure cooldown"))
    local id=key.."Cooldown"
    local cd=s.images[id] or CreateFrame("Cooldown",nil,s.root,"CooldownFrameTemplate")
    s.images[id]=cd
    cd:EnableMouse(false)
    cd:SetDrawBling(false)
    cd:SetDrawEdge(false)
    cd:SetSwipeColor(0,0,0,.64)
    cd:SetSize(39,39)
    cd:SetCooldown(start,duration,rate or 1)
    cd:Show()
    s.resources.CooldownFrameTemplate={type="template",name="CooldownFrameTemplate"}
    s:place(id,cd,"CooldownFrameTemplate","cooldown","CENTER",key.."Icon","CENTER",0,0,true)
    state.cooldown={duration=duration,startTime=start,modRate=rate}
    s.sample.dynamic=true
end

local function row(s,id,prefix,offset,start,y,page)
    local main=id=="main"
    if main then image(s,"mainFrame","UI-HUD-ActionBar-Frame","BACKGROUND",-3,rowWidth+10,56,start-6,y-5) end
    for i=1,12 do
        local key=id.."Slot"..i
        local x=start+(i-1)*47
        local bg=main and "UI-HUD-ActionBar-IconFrame-Slot" or "UI-HUD-ActionBar-IconFrame-Background"
        image(s,key,bg,"BACKGROUND",0,45,45,x,y)
        local ok,file,text,slot,gamepad=pcall(slotData,prefix,i,offset,page)
        if ok and G.number(file) and file>0 then
            image(s,key.."Icon",file,"ARTWORK",0,45,45,x,y)
            iconMask(s,key.."Icon",64,64)
            s.images[key.."Icon"]:SetVertexColor(1,1,1)
            ok=pcall(actionState,s,key,slot,x,y)
        end
        if not ok or (issecretvalue and issecretvalue(file)) then
            s.partial=true
            s.sample.omissions=s.sample.omissions or {}
            table.insert(s.sample.omissions,{region=key,status="Nicht verfügbar",reason="Aktionswerte nicht lesbar"})
        end
        local art=main and "UI-HUD-ActionBar-IconFrame" or "UI-HUD-ActionBar-IconFrame-AddRow"
        image(s,key.."Rim",art,"OVERLAY",0,main and 46 or 51,main and 45 or 51,x,main and y or y-6)
        if main and i>1 then divider(s,key.."Divider",x,y) end
        if type(text)=="string" and text~="" then
            s.sample.hotkeys[key]=text
            actionLabel(s,key.."Key","NumberFontNormalSmallGray",text,key,"TOPRIGHT",
                gamepad and 0 or -4,gamepad and 0 or -5,gamepad and 45 or 37,gamepad and 16 or 10)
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

local function pager(s,page)
    image(s,"pageUp","UI-HUD-ActionBar-PageUpArrow-Up","OVERLAY",7,17,14,-21,29)
    caption(s,"pageNumber",tostring(page),17,10,-22,21,"GameFontNormal")
    s.labels.pageNumber:SetDrawLayer("OVERLAY",7)
    image(s,"pageDown","UI-HUD-ActionBar-PageDownArrow-Up","OVERLAY",7,17,14,-21,9)
end

local function xpStrip(s,width,y)
    local value=UnitXP and UnitXP("player")
    local max=UnitXPMax and UnitXPMax("player")
    if (GameRulesUtil and GameRulesUtil.CanShowExperienceBar and not GameRulesUtil.CanShowExperienceBar())
        or (G.number(max) and max<=0) then
        s.sample.xpSource="Ausgeblendet"
        s.sample.xpHiddenReason="XP-Leiste inaktiv oder Maximalstufe erreicht"
        s.sample.modules.xp=false
        return false
    end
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
    function s:onScale()
        for i=1,19 do
            local d=self.nodes["xpDivider"..i]
            d:ClearAllPoints()
            PixelUtil.SetPoint(d,"LEFT",self.nodes.xpFrame,"LEFT",width*i/20,0)
        end
    end
    s:onScale()
    return true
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
    s.sample={mode="Modulare ActionBar",modules={},actions={},hotkeys={}}
    s.onScale=nil
    for _,module in ipairs(S.actionModules) do s.sample.modules[module.id]=m[module.id] end
    s.root:SetSize(1,1)
    local right=0
    local page=(m.main or m.page) and currentPage()
    if m.main then row(s,"main","ActionButton",0,0,0,page) right=rowWidth end
    if m.page then pager(s,page) end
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
        if xpStrip(s,xpWidth,stackY) then stackY=stackY+17+4 end
    end
    if m.left then gryphon(s,true,right) end
    if m.right then gryphon(s,false,right) end
    if m.bar2 then row(s,"bar2","MultiBarBottomLeftButton",60,22,stackY) end
    if m.bar3 then row(s,"bar3","MultiBarBottomRightButton",48,606,stackY) end
    for _,part in ipairs(s.parts) do
        local id=part.id
        if id=="leftGryphon" then part.module="left"
        elseif id=="rightGryphon" then part.module="right"
        elseif id:match("^bag") or id:match("^backpack") then part.module=m.bags and "bags" or "keyring"
        else part.module=id:match("^bar[23]") or id:match("^(%l+)") end
    end
    s.root:SetSize(math.max(1,width),math.max(1,stackY+((m.bar2 or m.bar3) and 45 or 0)))
end
