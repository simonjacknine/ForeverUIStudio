local _, S = ...
local L = S.L
local G=S.geometry
local I,W=S.inspection,S.workspace
local verifiedBuilds={["71139"]=true,["71346"]=true}
local defaultState={mode="inspect",item=1,variant=1,region=0,anchor=1,scale=1,measure=true,compare=false,hex="30343A",customFrame=""}
local state={mode="inspect",item=1,variant=1,region=0,anchor=1,scale=1,measure=true,compare=false,hex="30343A",customFrame=""}
local customSpec=nil -- {item=..., variant=...} when inspecting an arbitrary native frame
local window,viewport,canvas,controls,overlay,scene,profile,message,exportPanel,pickerOverlay
local designStage,designUI,designDrag,designStatus
local inspectDrag
local inspectPanel,designPanel,sideScroll,inspectModeBtn,designModeBtn
local entries,cache,availability={},{},{}
local variantButton,regionButton,anchorButton,measureButton,compareButton,scaleLabel,readout,search,hex,shot,alphaShot,customInput,saveButton,statusNotice
local refresh,selectCard,list,refreshDesign,setMode
local failures={}
local active,spareScenes={},{}
local page,pageLabel,pageSize=1,nil,6
local syncingScale
local scaleSlider,originalButton,returnPanel,updateActiveList,fit,resolutionLabel,menuOpacity
local resolutions={
    {label=L("Native")},
    {label="1080p",width=1920,height=1080},
    {label="1440p",width=2560,height=1440},
    {label="4K",width=3840,height=2160},
}
local function saveSlot(i)
    local slot=active[i]
    if slot and not customSpec then
        slot.variant,slot.scale=state.variant,state.scale
        if scene then slot.x,slot.y=scene.offsetX or 0,scene.offsetY or 0 end
    end
end
local function markSlot(slot)
    if slot and slot.mark then
        local key=slot.hidden and "muted" or I.sceneStatus(slot.scene)
        slot.mark:SetColorTexture(unpack(I.colors[key]))
    end
end
local pending,capture=false,0
local alphaState,restore,guiHidden,toggleGUI
local ui={filter=1,designFilter=1,solo=false,inputs={},revealAlpha=.5}
local function ready()
    local _,_,_,interface=GetBuildInfo()
    return WOW_PROJECT_ID==18 and interface==16001 and not InCombatLockdown()
end
local function showActive(show)
    for _,slot in pairs(active) do
        if slot.scene then
            local visible=show and not slot.hidden and (not (ui.solo or alphaState) or slot.scene==scene)
            slot.scene.root:SetShown(visible)
        end
    end
end
local hoverRegionIndex=nil
local lastClickHit={x=nil,y=nil,index=0}
local designCatalog={item=1,variant=1}

local function color(parent,r,g,b,a,layer)
    local tex=parent:CreateTexture(nil,layer or "BACKGROUND")
    tex:SetAllPoints()
    tex:SetColorTexture(r,g,b,a or 1)
    return tex
end

local function label(parent,text,font)
    local f=parent:CreateFontString(nil,"OVERLAY",font or "GameFontHighlight")
    f:SetJustifyH("LEFT")
    f:SetText(text)
    return f
end

local function at(w,x,y,parent)
    w:SetPoint("TOPLEFT",parent or w:GetParent(),"TOPLEFT",x,-y)
    return w
end

local function studioButton(parent)
    local b=CreateFrame("Button",nil,parent)
    b:SetNormalFontObject("GameFontHighlightSmall")
    b:SetHighlightFontObject("GameFontNormalSmall")
    b:SetNormalTexture(color(b,.105,.17,.22,1))
    b:SetPushedTexture(color(b,.05,.33,.32,1))
    b:SetHighlightTexture(color(b,.08,.36,.33,.55,"HIGHLIGHT"),"BLEND")
    return b
end

local function button(parent,text,width,x,y,action)
    local b=studioButton(parent)
    b:SetSize(width,24)
    at(b,x,y)
    b:SetText(text)
    local font=b.GetFontString and b:GetFontString()
    if font then
        font:SetWidth(width-5)
        font:SetWordWrap(false)
        b:SetScript("OnEnter",function(self)
            if font:IsTruncated() and GameTooltip then
                GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
                GameTooltip:SetText(self:GetText())
                GameTooltip:Show()
            end
        end)
        b:SetScript("OnLeave",function(self)
            if GameTooltip and GameTooltip:IsOwned(self) then GameTooltip:Hide() end
        end)
    end
    b:SetScript("OnClick",function(self,...)
        -- A click during the countdown cancels the recording before any layout changes.
        if state.capturing then restore() return end
        if self~=ui.close and self~=ui.reveal and self~=inspectModeBtn and self~=designModeBtn then
            if InCombatLockdown() or (state.mode=="design" and not ready()) then return end
        end
        action(self,...)
    end)
    return b
end

local function edit(parent,width,x,y)
    local e=CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    ui.inputs[e]=true
    e:SetAutoFocus(false)
    e:SetSize(width,22)
    at(e,x,y)
    e:SetScript("OnEscapePressed",function(o) o:ClearFocus() end)
    return e
end

local function swatch(parent,text,x,y,hexValue,action)
    local b=button(parent,text,46,x,y,action)
    local r,g,bl=hexValue:match("^(..)(..)(..)$")
    local chip=color(b,tonumber(r,16)/255,tonumber(g,16)/255,tonumber(bl,16)/255,1,"OVERLAY")
    chip:ClearAllPoints()
    chip:SetPoint("TOPLEFT",b,"TOPLEFT",4,-4)
    chip:SetPoint("BOTTOMRIGHT",b,"BOTTOMRIGHT",-4,4)
    if b.GetFontString and b:GetFontString() then b:GetFontString():SetAlpha(0) end
    b:SetScript("OnEnter",function(self)
        if GameTooltip then
            GameTooltip:SetOwner(self,"ANCHOR_RIGHT")
            GameTooltip:SetText("#"..hexValue)
            GameTooltip:Show()
        end
    end)
    b:SetScript("OnLeave",function() if GameTooltip then GameTooltip:Hide() end end)
end

local function divider(parent,x,y,width)
    local line=parent:CreateTexture(nil,"ARTWORK")
    line:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    line:SetSize(width,1)
    line:SetColorTexture(.25,.3,.38,.85)
    return line
end

local roleNames={texture=L("Texture"),font=L("Font"),statusbar=L("Status bar"),
    cooldown=L("Cooldown"),nativeRenderer=L("Map renderer")}

local function addMenuChoice(menu,text,isSelected,onPick)
    local pick=onPick
    onPick=function(...) if ready() then return pick(...) end end
    if menu.CreateRadio then
        menu:CreateRadio(text,isSelected,onPick)
    else
        menu:CreateButton(text,onPick)
    end
end

local function persistSettings()
    if S.storage then S.storage.saveSettings(state) end
end

local function activeItemVariant()
    if customSpec then return customSpec.item,customSpec.variant end
    local item=S.items[state.item]
    if not item then return end
    local v=item.variants[state.variant] or item.variants[1]
    return item,v
end

local function currentKey(itemIndex,variantIndex)
    if not itemIndex and customSpec then
        return customSpec.item.id.."."..customSpec.variant.id
    end
    local item=S.items[itemIndex or state.item]
    if not item then return end
    local slot=active[itemIndex or state.item]
    local v=item.variants[variantIndex or (slot and slot.variant) or 1] or item.variants[1]
    return item.id.."."..v.id
end

local function setBackgroundRGB(value)
    local r,g,b=value:match("^(..)(..)(..)$")
    if r then
        window.back:SetColorTexture(tonumber(r,16)/255,tonumber(g,16)/255,tonumber(b,16)/255,1)
    end
end

local function updateColor(value,skipPersist)
    value=tostring(value or ""):match("^%s*#?(%x%x%x%x%x%x)%s*$")
    if not value then hex:SetText(state.hex) return end
    if state.capturing then restore() end
    state.hex=value:upper()
    setBackgroundRGB(state.hex)
    local r,g,b=state.hex:match("^(..)(..)(..)$")
    overlay.lightBackground=(tonumber(r,16)*.2126+tonumber(g,16)*.7152+tonumber(b,16)*.0722)>144
    if not skipPersist then
        C_Timer.After(0,function()
            if state.mode=="inspect" and scene then refresh() elseif state.mode=="design" then refreshDesign() end
        end)
    end
    hex:SetText(state.hex)
    if not skipPersist then persistSettings() end
end

local function later()
    if pending or not window or not window:IsShown() then return end
    pending=true
    C_Timer.After(0,function()
        pending=false
        if not window:IsShown() or state.capturing then return end
        if state.mode=="design" then
            if refreshDesign then refreshDesign() end
        elseif scene then
            refresh()
        end
    end)
end

local function hitTestRegions(rx,ry)
    if not scene or not scene.root:IsVisible() or not profile then return {} end
    local hits={}
    for i,part in ipairs(scene.parts) do
        local r=G.rect(part.obj)
        if r and rx>=r.left and rx<=r.right and ry>=r.top and ry<=r.bottom then
            local area=(r.right-r.left)*(r.bottom-r.top)
            local secondary=(part.role=="mask" or part.role=="layout") and 1 or 0
            hits[#hits+1]={index=i,area=area,secondary=secondary}
        end
    end
    table.sort(hits,function(a,b)
        if a.secondary~=b.secondary then return a.secondary<b.secondary end
        if a.area~=b.area then return a.area<b.area end
        return a.index<b.index
    end)
    return hits
end

ui.button,ui.at,ui.color,ui.label,ui.edit,ui.later=button,at,color,label,edit,later
function ui.hoverNode(tree,node)
    if tree and profile and node and overlay:IsShown() and state.mode=="inspect" then
        overlay:drawAnchors(profile,tree,node)
    end
end
function ui.interactive()
    return ready() and window:IsShown() and not guiHidden and not state.capturing
        and not (ui.diff and ui.diff:IsShown())
end
function ui.canPreview()
    return ui.interactive() and state.mode=="inspect" and not exportPanel:IsShown() and not ui.request
        and not (ui.privacy and ui.privacy:active())
end

local function cursorRootPos()
    if not GetCursorPosition then return nil,nil end
    local cx,cy=GetCursorPosition()
    if not (G.number(cx) and G.number(cy)) then return nil,nil end
    return cx,-cy
end

local function hitOtherScene(rx,ry)
    local best,bestLevel
    for i,slot in pairs(active) do
        local current=slot.scene
        if current and current~=scene and current.root:IsVisible() then
            local level=current.frontLevel or current.root:GetFrameLevel()
            local bounds=current:bounds()
            if rx>=bounds.left and rx<=bounds.right and ry>=bounds.top and ry<=bounds.bottom
                and (not bestLevel or level>bestLevel or (level==bestLevel and i>best)) then
                best,bestLevel=i,level
            end
        end
    end
    return best
end

local function unloadedResource(current)
    for _,part in ipairs(current.parts) do
        local obj=part.obj
        if part.role=="statusbar" then obj=obj:GetStatusBarTexture() end
        if obj and obj.IsObjectLoaded and not obj:IsObjectLoaded() then return part.id end
    end
end

local function choose(i,prepared,notice,variantIndex)
    if i~=state.item or customSpec then saveSlot(state.item) end
    local slot=active[i] or {variant=1,scale=1,x=0,y=0}
    local provider=S.items[i].provider
    if not active[i] and provider and not ui.solo then
        -- Leave existing frames where the user placed them. Make room for a
        -- second style or unit next to the first, including the stock card.
        local side=i==provider.player and -1 or 1
        local pair=active[side<0 and provider.target or provider.player]
        if pair and not pair.hidden then slot.x,slot.y=pair.x,pair.y end
        local edge=slot.x
        for _,other in pairs(active) do
            if not other.hidden and math.abs(other.y-slot.y)<60*(other.scale+slot.scale) then
                local gap=136*(other.scale+slot.scale)
                if math.abs(other.x-slot.x)<gap then
                    edge=side*math.max(side*edge,side*other.x+gap)
                end
            end
        end
        slot.x=edge
    end
    if variantIndex then slot.variant=variantIndex end
    active[i]=slot
    slot.hidden=false
    S.remember(S.items[i])
    customSpec=nil
    state.item,state.variant,state.scale=i,slot.variant,slot.scale
    if scaleSlider then
        syncingScale=true
        scaleSlider:SetValue(slot.scale)
        syncingScale=false
    end
    selectCard(false,prepared,notice)
end

local function recycleCapture(copy)
    copy.root:Hide()
    copy.item,copy.variant,copy.activeSlot=nil,nil,nil
    copy.hierarchy,copy.stale=nil,nil
    spareScenes[#spareScenes+1]=copy
end

-- Stage real copies privately so a missing panel or a disappearing region
-- cannot replace the selection, its measurements or its entry in Recent.
function ui.stamp(copy)
    copy.measured=nil
    copy.capturedAt=S.storage.timestamp()
    copy.capturedTick=GetTime and GetTime()
    copy.stale,copy.staleReason=nil,nil
end
function ui.stale(copy,err)
    copy.stale=true
    copy.staleReason=S.restrictedCapture(err) and L("Protected") or L("Refresh failed")
    markSlot(copy.activeSlot)
    updateActiveList()
    list()
end
local function activate(i,resample,custom,variantIndex,autoVariant)
    ui.preview:cancel()
    ui.request,ui.waitingForTarget=nil,nil
    local item=custom and custom.item or S.items[i]
    if not custom and not item.catalog then
        local notice
        if item.provider and not variantIndex and not active[i] then
            variantIndex,notice=item.provider.variant(i)
            autoVariant=true
        end
        if not variantIndex or not item.variants[variantIndex].guide then
            choose(i,nil,notice,variantIndex)
            return
        end
    end
    if not ready() then return end
    local v=item.variants[variantIndex or 1]
    local candidate=table.remove(spareScenes) or S.newScene(canvas,item,v)
    local slot=active[i]
    candidate.item,candidate.variant,candidate.activeSlot=item,v,nil
    candidate.inspect,candidate.noLoad=true,false
    -- Let the client position and stream the copy without drawing it.
    candidate.root:SetAlpha(0)
    candidate.root:Show()
    candidate.root:SetScale(custom and state.scale or slot and slot.scale or 1)
    candidate.offsetX,candidate.offsetY=0,0
    ui.request=candidate
    local function finish(ok,err)
        ui.request=nil
        if ok then ui.stamp(candidate) end
        if custom then
            if not ok then
                recycleCapture(candidate)
                if customInput:GetText()==item.native then customInput:SetTextColor(1,.4,.35) end
                local notice=item.native.." · "..(S.restrictedCapture(err) and L("Protected") or L("No readable content"))
                if scene and customSpec==custom then
                    ui.stale(scene,err)
                    selectCard(false,scene,L("%s · Showing the last successful preview."):format(item.native))
                else
                    statusNotice=notice
                    readout:SetText(notice)
                    readout:Show()
                end
                return
            end
            saveSlot(state.item)
            customSpec=custom
            state.customFrame=item.native
            customInput:SetText(item.native)
            customInput:SetTextColor(1,1,1)
            candidate.root:SetAlpha(1)
            selectCard(false,candidate)
            return
        end
        local function accept(copy,notice)
            if resample then selectCard(false,copy,notice)
            else choose(i,copy,notice,variantIndex) end
        end
        if ok then
            ui.failedRow=nil
            candidate.root:SetAlpha(1)
            accept(candidate)
            return
        end
        recycleCapture(candidate)
        local notice
        if variantIndex then
            -- A missing live source must not mark every style as unavailable.
            local reason=S.restrictedCapture(err) and L("Protected") or
                (err==v.guide and err or L("No readable content"))
            notice=v.label.." · "..reason
            if slot and slot.scene and slot.scene.variant~=v then
                -- Keep the selected sample until a requested live target exists.
                if item.unitToken=="target" and v.isNative and scene==slot.scene and err==v.guide then
                    ui.waitingForTarget=variantIndex
                end
                ui.notice(notice)
                return
            end
        else
            ui.failedRow=item
            if not item.captureFailed then
                -- The tree was readable but the copied bounds or resources failed.
                item.captureFailed=true
                item.previewStatus=L("No readable content")
            end
            if S.restrictedCapture(err) then
                notice=item.label.." · "..L("Protected")
            else
                local action,status=S.catalogAction(item,true)
                notice=action=="original" and (item.label.." · "..S.guide(item))
                    or item.label.." · "..status
            end
        end
        if slot and slot.scene then
            ui.stale(slot.scene,err)
            -- Reopening/remeasuring may happen after a temporary UI vanished.
            notice=L("%s · Showing the last successful preview."):format(item.label)
            accept(slot.scene,notice)
            return
        elseif (autoVariant or (resample and slot)) and item.provider and v.isNative and not item.variants[1].isNative then
            -- A visible holder can be empty, for example when playing solo.
            activate(i,false,nil,1)
            return
        elseif resample and slot then
            -- The saved panel has no snapshot yet in this client session.
            active[i]=nil
            state.item=nil
            choose(1,nil,notice)
            return
        end
        list()
        ui.notice(notice)
    end
    local function check(attempt)
        if ui.request~=candidate or not window:IsShown() or state.mode~="inspect" or not ready() then
            recycleCapture(candidate)
            return
        end
        local ok,err=pcall(function()
            if attempt<=1 then v.capture(candidate,v) end
            candidate:bounds()
            return unloadedResource(candidate)
        end)
        if not ok and item.catalog and attempt==0 and not S.restrictedCapture(err) and S.catalogAction(item)~="load" then
            -- Let a freshly loaded Blizzard panel finish its layout once.
            C_Timer.After(0,function() check(1) end)
        elseif ok and err and attempt<12 then
            C_Timer.After(.25,function() check(math.max(2,attempt+1)) end)
        else
            finish(ok and not err,err)
        end
    end
    check(0)
end

local function removeItem(i)
    ui.request=nil
    local slot=active[i]
    if not slot then return end
    local item=S.items[i]
    if slot.scene then slot.scene.root:Hide() end
    if item.catalog then
        local key=item.id..".native"
        if cache[key] then
            recycleCapture(cache[key])
            cache[key]=nil
        end
    end
    active[i]=nil
    if state.item==i and not customSpec then
        scene,profile=nil,nil
        overlay:Hide()
        exportPanel:Hide()
        state.item=nil
        local other=next(active)
        if other then activate(other) else selectCard() end
    else
        list()
        updateActiveList()
    end
end

local function stopCanvasDrag()
    ui.motion=nil
    if designDrag and designStage then designStage:checkpoint() end
    designDrag,inspectDrag=nil,nil
end

local function updateHover(rx,ry)
    if ui.motion or not ui.interactive() then return end
    if state.mode=="design" then
        if designDrag and designStage then
            local cx,cy=rx,ry
            if not cx then cx,cy=cursorRootPos() end
            if cx and cy then
                designStage:dragMove(designDrag,cx-designDrag.startX,cy-designDrag.startY)
                refreshDesign()
            end
        end
        return
    end
    if not overlay or not scene or not profile or state.capturing or not controls:IsShown() then
        hoverRegionIndex=nil
        if overlay then overlay:clearHover() end
        return
    end
    if not rx then rx,ry=cursorRootPos() end
    if not rx then return end
    if inspectDrag or IsShiftKeyDown() then
        if hoverRegionIndex then
            hoverRegionIndex=nil
            overlay:clearHover()
        end
        if inspectDrag then
            if inspectDrag.scaling then
                local delta=(rx-inspectDrag.x)/(160*canvas:GetEffectiveScale())
                scaleSlider:SetValue(math.max(.05,math.min(2,math.floor((inspectDrag.startScale+delta)*100+.5)/100)))
                return
            end
            local scale=canvas:GetEffectiveScale()
            local dx=inspectDrag.dx+(rx-inspectDrag.x)/scale
            local dy=inspectDrag.dy+(inspectDrag.y-ry)/scale
            if dx~=(scene.offsetX or 0) or dy~=(scene.offsetY or 0) then
                scene.offsetX,scene.offsetY=dx,dy
                saveSlot(state.item)
                refresh()
            end
        end
        return
    end
    local view=G.rect(canvas)
    if not view or rx<view.left or rx>view.right or ry<view.top or ry>view.bottom then
        if hoverRegionIndex~=nil then
            hoverRegionIndex=nil
            overlay:clearHover()
        end
        return
    end
    local hits=hitTestRegions(rx,ry)
    local top=hits[1] and hits[1].index or nil
    if top~=hoverRegionIndex then
        hoverRegionIndex=top
        if top and profile.regions[top] then
            overlay:drawHover(profile,profile.regions[top])
        else
            overlay:clearHover()
        end
    end
end

local function handleCanvasClick(rx,ry)
    if state.capturing then restore() return end
    if guiHidden or not ready() then return end
    local wholeOnly=IsShiftKeyDown()
    if state.mode=="design" and designStage then
        if not designStage.root:IsVisible() then return end
        if not rx then rx,ry=cursorRootPos() end
        if not rx then return end
        local hits=designStage:hitTest(rx,ry,wholeOnly)
        if #hits==0 then
            designDrag=nil
            return
        end
        local sameSpot=lastClickHit.wholeOnly==wholeOnly and lastClickHit.x
            and math.abs(lastClickHit.x-rx)<=2 and math.abs(lastClickHit.y-ry)<=2
        local slot=sameSpot and ((lastClickHit.index % #hits)+1) or 1
        lastClickHit={x=rx,y=ry,index=slot,wholeOnly=wholeOnly}
        local pickedId=hits[slot]
        local extend=IsControlKeyDown and IsControlKeyDown()
        if extend or not designStage:isSelected(designStage.byId[pickedId]) then
            designStage:pick(pickedId,extend)
        end
        if not extend and designStage:getSelected() then
            designDrag=designStage:dragStart()
            designDrag.startX,designDrag.startY=rx,ry
        end
        if refreshDesign then refreshDesign() end
        return
    end
    if not rx then rx,ry=cursorRootPos() end
    if not rx then return end
    local hits=hitTestRegions(rx,ry)
    local other=#hits==0 and hitOtherScene(rx,ry)
    if other then
        activate(other)
        if scene then refresh() end
    end
    if not scene or not profile then return end
    local scaling=IsAltKeyDown and IsAltKeyDown()
    if wholeOnly or scaling then
        if scene.activeSlot and scene.activeSlot.locked then return end
        local bounds=scene:bounds()
        if rx>=bounds.left and rx<=bounds.right and ry>=bounds.top and ry<=bounds.bottom then
            inspectDrag={x=rx,y=ry,dx=scene.offsetX or 0,dy=scene.offsetY or 0,scaling=scaling,startScale=state.scale}
            hoverRegionIndex=nil
            lastClickHit={x=nil,y=nil,index=0}
            state.region=0
            refresh()
        end
        return
    end
    local hits=hitTestRegions(rx,ry)
    if #hits==0 then
        state.region=0
        lastClickHit={x=nil,y=nil,index=0}
        refresh()
        return
    end
    local sameSpot=lastClickHit.x and math.abs(lastClickHit.x-rx)<=2 and math.abs(lastClickHit.y-ry)<=2
    local slot=sameSpot and ((lastClickHit.index % #hits)+1) or 1
    lastClickHit={x=rx,y=ry,index=slot}
    state.region=hits[slot].index
    refresh()
end

local function updateSaveButton()
    if not saveButton or not S.storage then return end
    local count=S.storage.countProfiles()
    saveButton:SetText(count>0 and (L("Saved (%d)"):format(count)) or L("Save to DB"))
end

local function unavailable(err)
    if scene then scene.root:Hide() end
    if scene and scene.item.catalog then
        scene.item.captureFailed=true
        scene.item.previewStatus=L("No readable content")
    end
    local key=currentKey()
    if key then availability[key]=L("Unavailable") end
    if not customSpec and active[state.item] then
        local slot=active[state.item]
        slot.scene=nil
        if slot.mark then slot.mark:SetColorTexture(unpack(I.colors.blocked)) end
    end
    list()
    scene,profile=nil,nil
    if ui.details then ui.details() end
    hoverRegionIndex=nil
    overlay:clearHover()
    overlay:Hide()
    exportPanel:Hide()
    message:SetText(L("Unavailable\n")..tostring(err))
    message:Show()
    regionButton:SetText(L("Region"))
    readout:SetText(L("No measurable reference"))
end

refresh=function(measured)
    if not scene or not ready() then return end
    if scene.activeSlot and scene.activeSlot.hidden then
        overlay:Hide()
        if ui.details then profile=nil ui.details() end
        readout:SetText(L("Selection hidden"))
        profile=nil
        return
    end
    -- Some client textures stream in after creation. Check only this card, on a bounded timer.
    local current=scene
    local ok,result=pcall(function()
        if measured then return measured end
        local loading=unloadedResource(current)
        if loading then return loading end
        scene:center()
        return S.profile(scene,canvas,state.simulation)
    end)
    if not ok then unavailable(result) return end
    if type(result)=="string" then
        profile=nil
        overlay:Hide()
        message:SetText(L("Loading resource: ")..result)
        message:Show()
        current.attempts=(current.attempts or 0)+1
        if current.attempts>12 then unavailable(L("Resource not loaded: ")..result) return end
        C_Timer.After(.25,function()
            if scene==current and window:IsShown() then later() end
        end)
        return
    end
    current.attempts=0
    message:Hide()
    profile=result
    if current.item.bbfUnit and current.variant.isNative then variantButton:SetText(current.variant.label) end
    if not scene.measured then
        scene.measured=true
        markSlot(scene.activeSlot)
        if not scene.item.catalog and not customSpec then list() end
    end
    local compareRange=nil
    local compareSummary=nil
    if state.compare and S.compare then
        local cmp=S.compare(scene,profile,canvas,state.simulation)
        if cmp and cmp.matched then cmp.tolerancePx=ui.options.tolerance end
        profile.comparison=cmp
        if cmp then
            compareRange=cmp.overlayPixelRange
            compareSummary=S.comparisonText(cmp)
        end
    end
    local area=profile.regions[state.region] or profile.reference
    regionButton:SetText(area.id or L("Whole element"))
    local key=G.order[state.anchor]
    anchorButton:SetText(L("Anchor · ")..key)
    local raw=area.previewPx
    local b=area.pixelRange
    local notes=""
    if b.left then
        local p=G.point(raw,key)
        notes=("X: [%d, %d)   Y: [%d, %d)   ·   %d × %d px\n%s  (%.2f, %.2f) px"):format(
            b.left,b.right,b.top,b.bottom,b.width,b.height,key,p.x,p.y)
        if b.left<0 or b.top<0 or b.right>profile.previewResolution.width or b.bottom>profile.previewResolution.height then
            notes=notes..L("   ·   Preview clipped")
        end
    else
        local u=area.localUI
        notes=L("X: [%.2f, %.2f)   Y: [%.2f, %.2f) UI\nPixel calibration: Unverified"):format(
            u.left,u.right,u.top,u.bottom)
    end
    if scene.partial and scene.sample and scene.sample.omissions then
        notes=notes..L("   ·   Missing regions: ")..#scene.sample.omissions
    end
    if scene.sample.xpHiddenReason then
        notes=notes.."   ·   "..S.displayText(scene.sample.xpHiddenReason)
    elseif scene.sample.example or scene.sample.xpSource=="Beispiel" then
        notes=notes..L("   ·   Sample values")
    elseif scene.sample.reactionSource then
        notes=notes..L("   ·   Sample reaction color")
    end
    if scene.buildStatus then
        notes=notes.."   ·   "..L("Unverified build (%s)"):format(profile.client.build)
    end
    if compareSummary then
        notes=notes.."   ·   "..compareSummary
        for _,m in ipairs(profile.comparison.matched or {}) do
            if m.referenceRegion==area.id and m.deltaLeftPx then
                notes=notes..("  ΔX %+d  ΔY %+d px"):format(m.deltaLeftPx,m.deltaTopPx)
            end
        end
    end
    local tail=L("Frame/texture bounds · Alpha contour unverified")
    if scene.stale then
        local age=scene.capturedTick and (" · %d s"):format(math.max(0,GetTime()-scene.capturedTick)) or ""
        tail=L("Stale")..age.." · "..(scene.capturedAt or "?").." · "..scene.staleReason
    elseif statusNotice then tail=statusNotice.."   ·   "..tail end
    if profile.clipped then tail=L("Clipped · Fit to view   ·   ")..tail end
    readout:SetText(notes.."\n"..tail)
    scaleLabel:SetText(L("Preview %d %%   ·   UI scale %.3f"):format(math.floor(state.scale*100+.5),profile.globalUIScale))
    local overlayLevel=math.max(canvas:GetFrameLevel()+16,scene.frontLevel or 0)
    overlay:SetFrameLevel(overlayLevel)
    controls:SetFrameLevel(overlayLevel+10)
    exportPanel:SetFrameLevel(overlayLevel+30)
    overlay:SetShown(state.measure and controls:IsShown() and b.left~=nil)
    readout:SetShown(state.measure or scene.stale or statusNotice~=nil or profile.clipped==true)
    if overlay:IsShown() then
        overlay:draw(profile,area,key,compareRange)
        if hoverRegionIndex and profile.regions[hoverRegionIndex] then
            overlay:drawHover(profile,profile.regions[hoverRegionIndex])
        else
            overlay:clearHover()
        end
    else
        overlay:clearHover()
    end
    updateSaveButton()
    if ui.details then ui.details() end
end

selectCard=function(forceRetry,prepared,notice)
    ui.preview:cancel()
    ui.request,ui.waitingForTarget=nil,nil
    local item,v=activeItemVariant()
    -- Combat suspends the view, but a temporary panel may be gone by the
    -- next capture. Keep the last successful copy for the retry.
    if InCombatLockdown() then
        showActive(false)
        if scene then scene.root:Hide() end
        profile=nil
        overlay:Hide()
        exportPanel:Hide()
        message:SetText(L("Paused in combat"))
        message:Show()
        readout:SetText(L("Paused in combat"))
        if ui.details then ui.details() end
        list()
        return
    end
    if customSpec and not prepared and ready() then
        activate(nil,true,customSpec)
        return
    end
    if item and (item.catalog or v.guide) and not prepared and ready() then
        activate(state.item,true,nil,v.guide and state.variant or nil)
        return
    end
    stopCanvasDrag()
    if state.capturing then restore() end
    exportPanel:Hide()
    if scene and scene.item and scene.item.id=="custom" and scene~=prepared then
        recycleCapture(scene)
    elseif scene and (not scene.activeSlot or scene.activeSlot==active[state.item]) then scene.root:Hide() end
    scene,profile=nil,nil
    hoverRegionIndex=nil
    lastClickHit={x=nil,y=nil,index=0}
    statusNotice=notice
    local slot=not customSpec and active[state.item] or nil
    showActive(ready())
    if slot and slot.scene then slot.scene.root:Hide() end
    originalButton:SetShown(item and item.catalog==true)
    updateActiveList()
    if not item then
        if ui.details then ui.details() end
        list()
        overlay:Hide()
        message:SetText(L("Select an element on the left to add it"))
        message:Show()
        variantButton:SetText(L("Variant"))
        regionButton:SetText(L("Region"))
        readout:SetText("")
        return
    end
    local key=item.id.."."..v.id
    if forceRetry then failures[key]=nil end
    variantButton:SetText(item.catalog and L("Frame and source file") or v.label)
    state.region,state.anchor=0,1
    availability[key]=nil
    list()
    local _,build,_,interface=GetBuildInfo()
    if WOW_PROJECT_ID~=18 or interface~=16001 then
        unavailable(L("No verified sources for this client (Interface ")..tostring(interface)..")")
        return
    end
    local buildStatus=not verifiedBuilds[tostring(build)] and ("Unbestätigter Build ("..tostring(build)..")") or nil
    if failures[key] then unavailable(failures[key]) return end
    for _,template in ipairs(item.templates) do
        if not C_XMLUtil.GetTemplateInfo(template) then
            unavailable(L("Missing template: ")..template)
            return
        end
    end
    scene=not customSpec and cache[key] or nil
    local resample=v.id=="native" or v.isNative or v.id=="modular"
    if prepared then
        if scene and scene~=prepared then recycleCapture(scene) end
        scene=prepared
        if not customSpec then cache[key]=scene end
    elseif not scene or resample then
        scene=scene or S.newScene(canvas,item,v)
        scene.item,scene.variant=item,v
        scene.inspect=true
        scene.modules=slot and slot.modules or nil
        if resample then cache[key]=scene end
        scene.root:Show()
        local ok,err=pcall(v.capture or item.build,scene,v)
        if not ok then
            if not resample then failures[key]=err end
            unavailable(err)
            return
        end
        ui.stamp(scene)
        cache[key]=scene
    end
    if v.id=="modular" and #scene.parts==0 then
        unavailable(S.displayText(scene.sample.xpHiddenReason) or L("Enable an action bar module."))
        return
    end
    if slot then
        if slot.scene and slot.scene~=scene then slot.scene.root:Hide() end
        slot.scene=scene
        markSlot(slot)
        if prepared then updateActiveList() end
        scene.offsetX,scene.offsetY=slot.x,slot.y
    end
    scene.activeSlot=slot
    if ui.restoreSelection and ui.restoreSelection.id==key then
        local saved=ui.restoreSelection
        state.anchor=saved.anchor
        for i,p in ipairs(scene.parts) do if p.id==saved.region then state.region=i break end end
        ui.restoreSelection=nil
    end
    scene.buildStatus=buildStatus
    scene.attempts=0
    scene.root:SetScale(state.scale)
    if scene.onScale then scene:onScale() end
    scene.root:Show()
    showActive(true)
    message:Hide()
    persistSettings()
    later()
end

-- Refresh into a spare copy. Only replace a valid measurement once the next
-- one is complete. Modular action bars have their own widget pool.
local function resampleLive(old)
    if not old or not old.root:IsVisible() then return end
    local v,item=old.variant,old.item
    local modular=v.id=="modular"
    if not v.isNative and not modular then return end
    local copy
    if modular then copy=ui.spareBar else copy=table.remove(spareScenes) end
    copy=copy or S.newScene(canvas,item,v)
    copy.item,copy.variant,copy.modules=item,v,old.modules
    copy.inspect,copy.noLoad=true,true
    copy.offsetX,copy.offsetY=old.offsetX,old.offsetY
    copy.buildStatus,copy.stale=old.buildStatus,nil
    copy.root:SetScale(old.root:GetScale())
    copy.root:SetAlpha(0)
    copy.root:Show()
    local ok,result=pcall(function()
        (v.capture or item.build)(copy,v)
        if unloadedResource(copy) then return end
        ui.stamp(copy)
        copy:center()
        return old~=scene or S.profile(copy,canvas,state.simulation)
    end)
    local function release(unused)
        if modular then unused.root:Hide() ui.spareBar=unused
        else recycleCapture(unused) end
    end
    if not ok or not result then
        release(copy)
        if not old.stale then
            ui.stale(old,result)
            if old==scene then refresh() end
        end
        return
    end
    copy.activeSlot=old.activeSlot
    copy.measured=true
    copy.root:SetAlpha(1)
    if old.activeSlot then
        old.activeSlot.scene=copy
        markSlot(old.activeSlot)
        cache[item.id.."."..v.id]=copy
    end
    if old==scene then
        local selected=old.parts[state.region]
        scene=copy
        state.region=0
        if selected then
            for i,part in ipairs(scene.parts) do
                if part.id==selected.id then state.region=i break end
            end
        end
        hoverRegionIndex=nil
        if statusNotice==L("%s · Showing the last successful preview."):format(item.label)
            or statusNotice==L("%s · Showing the last successful preview."):format(item.native) then statusNotice=nil end
    end
    local recovered=old.stale
    release(old)
    if ui.failedRow==item then ui.failedRow=nil end
    if recovered then updateActiveList() list() end
    if scene==copy then refresh(result) end
    if item.catalog then
        for _,entry in ipairs(entries) do
            if S.items[entry.item]==item then
                local action,status,key=I.status(item)
                if ui.availability and key~=ui.availability then list() break end
                entry.action=action
                entry:SetEnabled(action~="blocked")
                entry:SetAlpha(action=="blocked" and .55 or 1)
                entry.stripe:SetColorTexture(unpack(I.colors[key]))
                entry:SetText((scene==copy and "› " or "[x] ")..(entry.display or item.label).."  ·  "..status)
            end
        end
    end
end

local function onUpdate(_,elapsed)
    if ui.motion then
        if ui.interactive() then ui.motion() else ui.motion=nil end
        return
    end
    ui.elapsed=(ui.elapsed or 0)+elapsed
    if ui.elapsed<1 then return end
    ui.elapsed=0
    if not ui.options.live or not ui.canPreview() or inspectDrag or ui.preview:IsShown()
        or (GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()) then return end
    if scene and state.compare and not scene.variant.isNative and scene.variant.id~="modular" then
        -- The example stays fixed, but its Blizzard comparison can change.
        refresh()
    else
        resampleLive(scene)
    end
    -- Bound work when many live windows are pinned. Refresh at most one
    -- additional visible source per tick, rotating through them by item ID.
    local first,nextIndex
    for i,slot in pairs(active) do
        local other=slot.scene
        if other and other~=scene and other.root:IsVisible() and (other.variant.isNative or other.variant.id=="modular") then
            first=math.min(first or i,i)
            if i>(ui.lastLive or 0) then nextIndex=math.min(nextIndex or i,i) end
        end
    end
    ui.lastLive=nextIndex or first
    if ui.lastLive then resampleLive(active[ui.lastLive].scene) end
end

local function inspectFrame(frameName,frameObj)
    local trimmed=type(frameName)=="string" and frameName:match("^%s*(.-)%s*$") or ""
    if trimmed=="" and not frameObj then return end
    if not window then S.open("inspect") end
    if not window:IsShown() then window:Show() end
    if state.capturing or guiHidden then restore() end
    if state.mode~="inspect" then setMode("inspect") end
    if not ready() then return end
    local item,v=S.customItem(trimmed~="" and trimmed or nil,frameObj)
    customInput:SetText(item.native)
    activate(nil,false,{item=item,variant=v})
end

restore=function()
    if ui.unmask then ui.unmask() ui.unmask=nil end
    if ui.privacy then ui.privacy:dismiss() end
    ui.series=nil
    capture=capture+1
    state.capturing=false
    guiHidden=false
    if ui.reveal then ui.reveal:Hide() end
    if alphaState then
        setBackgroundRGB(alphaState.savedHex)
        window.back:SetAlpha(alphaState.savedAlpha)
        alphaState=nil
    end
    if state.mode=="inspect" then showActive(ready()) end
    controls:Show()
    if controls:GetAlpha()==0 then menuOpacity:SetValue(0) end
    shot:SetText("Screenshot")
    alphaShot:SetText(L("B/W alpha pair"))
    if designUI and designUI.shot then designUI.shot:SetText("Screenshot") end
    later()
end

-- Leave a render interval for the protected view before asking WoW to capture.
function ui.maskCanvas()
    local sources={}
    if state.mode=="design" then
        for _,node in ipairs(designStage.nodes) do sources[#sources+1]=node.scene end
    else sources=ui.sources() end
    ui.unmask=S.privacy.mask(canvas,window.back,sources)
    if ui.unmask then return true end
    restore()
    ui.notice(L("Screenshot cancelled. Could not hide all text."))
end

local function triggerScreenshot(token)
    C_Timer.After(.25,function()
        if token~=capture then return end
        if Screenshot then
            local success=pcall(Screenshot)
            if success then
                if ui.unmask then
                    C_Timer.After(12,function() if token==capture and ui.unmask then restore() end end)
                end
                return
            end
        end
        if ui.unmask then restore() ui.notice(L("Screenshot failed")) end
        -- Manual capture remains clean until /foreverui or a click.
    end)
end

local function captureScene(preview)
    if not ready() then return end
    if ui.request then ui.notice(L("Checking availability…")) return end
    ui.preview:cancel()
    if state.mode=="inspect" then
        if scene then refresh() end
        if not profile then ui.notice(L("No measurement")) return end
    end
    if state.mode=="design" and (not designStage or #designStage.nodes==0) then ui.notice(L("No measurement")) return end
    if state.capturing then state.capturing=false restore() return end
    capture=capture+1
    local token=capture
    state.capturing=true
    exportPanel:Hide()
    local activeShotBtn=(state.mode=="design" and designUI and designUI.shot) or shot
    local function tick(n)
        if token~=capture or not window:IsShown() then return end
        if n>0 then
            activeShotBtn:SetText(L("Capture in ")..n)
            C_Timer.After(1,function() tick(n-1) end)
        else
            controls:Hide()
            overlay:Hide()
            if (preview==true or S.storage.db().privateScreenshots~=false) and not ui.maskCanvas() then return end
            if preview==true then return end
            triggerScreenshot(token)
        end
    end
    tick(preview==true and 0 or 3)
end

local function captureAlphaPair(confirmed)
    if not ready() then return end
    ui.preview:cancel()
    if scene then refresh() end
    if not profile then return end
    if profile.stale then readout:SetText(L("Stale")) readout:Show() return end
    if profile.sample and profile.sample.dynamic then
        statusNotice=L("Alpha pair unavailable · Wait for cooldowns to finish, then measure again")
        refresh()
        return
    end
    if profile.camera then
        statusNotice=L("Reset the view before capturing an alpha pair.")
        refresh()
        return
    end
    if profile.clipped or not profile.previewOriginPx.x then
        statusNotice=L("Alpha pair unavailable · Fit and calibrate the selection first")
        refresh()
        return
    end
    if state.capturing then state.capturing=false restore() return end
    if confirmed~=true then
        ui.privacy:measurement(function() captureAlphaPair(true) end)
        return
    end
    capture=capture+1
    local token=capture
    state.capturing=true
    alphaState={token=token,step="countdown",savedHex=state.hex,savedAlpha=window.back:GetAlpha()}
    exportPanel:Hide()
    local function tick(n)
        if token~=capture or not window:IsShown() then return end
        if n>0 then
            alphaShot:SetText(L("B/W alpha in ")..n)
            C_Timer.After(1,function() tick(n-1) end)
        else
            controls:Hide()
            overlay:Hide()
            showActive(true)
            alphaState.step="black"
            window.back:SetAlpha(1)
            setBackgroundRGB("000000")
            triggerScreenshot(token)
        end
    end
    tick(3)
end

local function keyboard(owner,handler)
    owner:EnableKeyboard(true)
    if not InCombatLockdown() then owner:SetPropagateKeyboardInput(true) end
    owner:SetScript("OnKeyDown",function(self,key)
        if InCombatLockdown() then return end
        local handled=handler(key)
        self:SetPropagateKeyboardInput(not handled)
    end)
end

local function pickFrameUnderCursor()
    if InCombatLockdown() then
        statusNotice=L("Frame picker unavailable in combat")
        if scene then refresh() end
        return
    end
    if not pickerOverlay then
        pickerOverlay=CreateFrame("Frame",nil,UIParent)
        pickerOverlay:SetFrameStrata("TOOLTIP")
        pickerOverlay:SetPoint("TOP",UIParent,"TOP",0,-24)
        pickerOverlay:SetSize(440,56)
        pickerOverlay:EnableMouse(true)
        color(pickerOverlay,.07,.09,.13,.96)
        pickerOverlay.title=at(label(pickerOverlay,"","GameFontNormalSmall"),12,8)
        pickerOverlay.title:SetWidth(416)
        pickerOverlay.info=at(label(pickerOverlay,L("Under cursor: –"),"GameFontHighlightSmall"),12,28)
        pickerOverlay.info:SetWidth(206)
        button(pickerOverlay,L("Select"),102,232,24,function() pickerOverlay.choose("LeftButton") end)
        button(pickerOverlay,L("Cancel"),90,338,24,function()
            pickerOverlay:Hide()
            window:Show()
        end)
        local function resolveMouseFrame()
            local foci
            if GetMouseFoci then
                foci=GetMouseFoci()
            elseif GetMouseFocus then
                foci={GetMouseFocus()}
            end
            for _,f in ipairs(foci or {}) do
                if f and f~=pickerOverlay and f~=WorldFrame and f~=UIParent and f:GetParent()~=pickerOverlay then
                    return f
                end
            end
            return nil
        end
        pickerOverlay.resolve=resolveMouseFrame
        pickerOverlay:SetScript("OnUpdate",function(o)
            local ok,target=pcall(resolveMouseFrame)
            if ok and target and not target:IsForbidden() then o.target=target end
            target=o.target
            if target and target:IsForbidden() then o.target=nil target=nil end
            local labelName=target and ((target.GetName and target:GetName()) or (target.GetParentKey and target:GetParentKey()) or target:GetObjectType()) or "–"
            o.info:SetText(L("Under cursor: ")..tostring(labelName))
        end)
        pickerOverlay.choose=function(btn)
            local o=pickerOverlay
            if btn=="RightButton" then
                o:Hide()
                window:Show()
                return
            end
            local ok,current=pcall(resolveMouseFrame)
            local target=ok and current or o.target
            if target and target:IsForbidden() then target=nil end
            o:Hide()
            if target then
                local name=(target.GetName and target:GetName()) or nil
                inspectFrame(name,target)
            else
                window:Show()
            end
        end
        pickerOverlay:SetScript("OnMouseDown",function(_,btn) pickerOverlay.choose(btn) end)
        keyboard(pickerOverlay,function(key)
            if key=="ESCAPE" or W.chord(key)==ui.options.bindings.toggle then
                pickerOverlay.choose(key=="ESCAPE" and "RightButton" or "LeftButton")
                return true
            end
        end)
        pickerOverlay:RegisterEvent("PLAYER_REGEN_DISABLED")
        pickerOverlay:SetScript("OnEvent",function(self)
            if self:IsShown() then self:Hide() window:Show() end
        end)
    end
    window:Hide()
    pickerOverlay.title:SetText((L("Hover over a target · F8 to select · Esc to cancel"):gsub("F8",function() return ui.options.bindings.toggle end)))
    pickerOverlay.target=nil
    pickerOverlay:Show()
end

function ui.openSkycode()
    if not ready() or state.capturing then return end
    ui.privacy:dismiss()
    if guiHidden then restore() end
    ui.preview:cancel()
    ui.projects:Hide()
    ui.checks:Hide()
    ui.diff:Hide()
    exportPanel:Hide()
    if state.mode~="inspect" then setMode("inspect") end
    if not ui.sky then
        local function validate()
            if scene and not state.capturing then refresh() end
            local reason=S.skycode.check(scene,profile)
            if ui.request then reason=L("Checking availability…") end
            local description=profile and ("%s · Build %s · UI %.3f"):format(profile.profileId,profile.client.build,profile.globalUIScale) or ""
            if profile and profile.client.buildStatus then description=L("Unverified build").." · "..description end
            return reason,description
        end
        local function prepare()
            if state.mode~="inspect" or ui.request then return end
            local item,v=activeItemVariant()
            if not item then return end
            if not v.isNative and v.id~="modular" then
                for j,variant in ipairs(item.variants) do
                    if variant.isNative and (variant~=S.gamepadBars.variant or S.gamepadBars.preferred()) then
                        state.variant,active[state.item].variant=j,j break
                    end
                end
            end
            ui.resetView()
            ui.resolution(resolutions[1])
            scaleSlider:SetValue(1)
            selectCard(true)
            later()
            C_Timer.After(0,function() ui.sky:update() end)
        end
        local function start()
            if state.mode~="inspect" or not ui.interactive() or validate() then ui.sky:update() return end
            local part=scene.parts[state.region]
            local session=S.skycode.begin(profile,part and part.id,G.order[state.anchor],scene.variant.id=="modular")
            capture=capture+1
            state.capturing=true
            ui.series=session
            alphaState={token=capture,savedHex=state.hex,savedAlpha=window.back:GetAlpha()}
            session.scene=scene
            ui.sky:Hide()
            controls:Hide()
            overlay:Hide()
            window.back:SetAlpha(1)
            showActive(true)
            ui.nextShot()
        end
        ui.sky=S.skycode.panel(ui,controls,validate,prepare,function() ui.privacy:measurement(start) end,function()
            local db=S.storage.db()
            if not db.references or not db.references[db.lastReference] then return end
            ui.sky:Hide()
            exportPanel:loadRaw(db.references[db.lastReference].json,db.lastReference.." · Ctrl+A / Ctrl+C")
        end)
    end
    ui.sky:Show()
    ui.sky:update()
    C_Timer.After(0,function() if ui.sky:IsVisible() then ui.sky:update() end end)
end

-- Compare both the actual copy and a fresh, invisible sample of the source.
-- No module loads or writes to the original are permitted during a series.
function ui.sameReference(session)
    if not ready() or scene~=session.scene or not scene.root:IsVisible() or unloadedResource(scene) then return false end
    local actual=S.profile(scene,canvas,state.simulation)
    if S.skycode.check(scene,actual) or S.skycode.signature(actual)~=session.signature then return false end
    local pool=scene.variant.id=="modular" and "barProbe" or "nativeProbe"
    local probe=ui[pool] or S.newScene(canvas,scene.item,scene.variant)
    ui[pool]=probe
    probe.item,probe.variant,probe.modules=scene.item,scene.variant,scene.modules
    probe.buildStatus=scene.buildStatus
    probe.offsetX,probe.offsetY=scene.offsetX,scene.offsetY
    probe.inspect,probe.noLoad=true,true
    probe.root:SetAlpha(0)
    probe.root:SetScale(scene.root:GetScale())
    probe.root:Show()
    local ok,match=pcall(function()
        (probe.variant.capture or probe.item.build)(probe,probe.variant)
        probe:center()
        local check=S.profile(probe,canvas)
        return not S.skycode.check(probe,check) and S.skycode.signature(check)==session.signature
    end)
    probe.root:Hide()
    return ok and match
end

function ui.abortSeries(reason)
    restore()
    if window:IsShown() and ready() then ui.sky:Show() ui.sky:update(reason) end
end
function ui.checkSeries(session)
    local ok,same=pcall(ui.sameReference,session)
    if ok and same then return true end
    ui.abortSeries(L("Source changed. Measure again and restart the series."))
end
function ui.nextShot()
    local session=ui.series
    local step=session.step
    local role=session.order[step]
    setBackgroundRGB(role=="white" and "FFFFFF" or role=="black" and "000000" or state.hex)
    overlay:SetShown(role=="measurement")
    if role=="measurement" then
        overlay:clearHover()
        overlay:draw(profile,profile.regions[state.region] or profile.reference,G.order[state.anchor])
    end
    C_Timer.After(.35,function()
        if session~=ui.series or session.step~=step or not ui.checkSeries(session) then return end
        session.waiting=true
        local ok=pcall(Screenshot)
        if not ok then ui.abortSeries(L("Screenshot failed")) return end
        C_Timer.After(12,function()
            if session==ui.series and session.step==step then ui.abortSeries(L("Screenshot failed")) end
        end)
    end)
end
function ui.shotResult(success)
    local session=ui.series
    if not session.waiting then return end
    session.waiting=false
    if not success then ui.abortSeries(L("Screenshot failed")) return end
    if not ui.checkSeries(session) then return end
    if S.skycode.completeShot(session) then
        restore()
        local id=session.data.skycode.id
        exportPanel:loadRaw(S.storage.db().references[id].json,L("Series saved").." · "..id.." · Ctrl+A / Ctrl+C")
    else ui.nextShot() end
end
function ui.addonLibrary(provider)
    ui.filter,ui.availability,ui.branch,page=provider.filter or 1,nil,nil,1
    ui.filterButton:SetText(S.filters[ui.filter])
    ui.availabilityButton:SetText(I.filters[1].label)
    search:SetText(provider.filter and "" or provider.query)
    list()
end
local function toggle(msg)
    local raw=tostring(msg or ""):match("^%s*(.-)%s*$")
    if ui.privacy and ui.privacy:active() then ui.privacy:dismiss() end
    if raw:lower()=="privacy" or raw:lower()=="datenschutz" then
        if not ready() then return end
        if not window then S.open("inspect") end
        if not window:IsShown() then window:Show() end
        if state.capturing or guiHidden then restore() end
        ui.openPrivacy()
        return
    end
    local cmd,params=raw:lower():match("^(%S+)%s*(.*)$")
    if cmd=="bbf" or cmd=="flare" or cmd=="flareui" then
        if not ready() or state.capturing then return end
        S.initializeCatalog()
        local provider=S[cmd=="bbf" and "bbf" or "flare"]
        if not provider or (cmd=="bbf" and not provider.filter) then
            print(cmd=="bbf" and L("Enable BetterBlizzFrames and reload the UI.") or L("Enable FlareUI and reload the UI."))
            return
        end
        local unit,style=params:match("^(%S*)%s*(.*)$")
        if cmd=="bbf" then unit=({spieler="player",ziel="target"})[unit] or unit end
        local i=provider[unit=="" and "player" or unit]
        local j,notice
        if type(i)=="number" and S.items[i] and S.items[i].provider==provider then j,notice=provider.variant(i,style) end
        if not j then
            print(cmd=="bbf" and L("Use /foreverui bbf [player|target] [live|classic|mini|…]")
                or L("Use /foreverui flare to browse elements or /foreverui flare target modern to select a style."))
            return
        end
        if not window then
            S.open("inspect",{itemIndex=i,variantIndex=j,provider=provider})
        else
            if not window:IsShown() then window:Show() end
            if guiHidden then restore() end
            if state.mode~="inspect" then setMode("inspect") end
            ui.addonLibrary(provider)
            activate(i,false,nil,j,style=="")
        end
        if notice then ui.notice(notice) end
        return
    end
    if raw:lower()=="gamepad" then
        if not ready() or state.capturing then return end
        local pad=S.gamepadBars
        if not window then S.open("inspect",pad) return end
        if not window:IsShown() then window:Show() end
        if guiHidden then restore() end
        if state.mode~="inspect" then setMode("inspect") end
        activate(pad.itemIndex,false,nil,pad.variantIndex)
        return
    end
    if raw:lower()=="skycode" then
        if not ready() then return end
        if not window then S.open("inspect") end
        if not window:IsShown() then window:Show() end
        ui.openSkycode()
        return
    end
    if raw:lower()=="here" or raw:lower()=="hier" then
        if InCombatLockdown() then return end
        S.initializeCatalog()
        local ok,id=pcall(S.frameUnderMouse)
        if ok and id then
            if not window then S.open("inspect")
            elseif state.mode~="inspect" then setMode("inspect") end
            if not window:IsShown() then window:Show() end
            activate(id)
        end
        return
    end
    if raw:lower()=="design" then
        state.mode="design"
        if not window then S.open("design") return end
        if not window:IsShown() then window:Show() else setMode("design") end
        return
    end
    local target=raw:match("^[Ii][Nn][Ss][Pp][Ee][Cc][Tt]%s+(.+)$")
    if target and target~="" then
        inspectFrame(target,nil)
        return
    end
    if pickerOverlay and pickerOverlay:IsShown() then pickerOverlay:Hide() window:Show() return end
    if not window then S.open() return end
    if window:IsShown() then
        if guiHidden then restore() return end
        if state.capturing then state.capturing=false restore() else window:Hide() end
    else window:Show() end
end

local function export(parent)
    local f=CreateFrame("Frame",nil,parent)
    f:SetFrameLevel(parent:GetFrameLevel()+30)
    f:SetPoint("CENTER")
    f:SetSize(560,320)
    f:EnableMouse(true)
    color(f,.07,.08,.1)
    f.title=at(label(f,L("Skycoat JSON   ·   Ctrl+A / Ctrl+C")),12,12)
    local applyButton=studioButton(f)
    applyButton:SetSize(100,24)
    applyButton:SetPoint("TOPRIGHT",f,"TOPRIGHT",-110,-6)
    applyButton:SetText(L("Import"))
    applyButton:Hide()
    local closeButton=studioButton(f)
    closeButton:SetSize(90,24)
    closeButton:SetPoint("TOPRIGHT",f,"TOPRIGHT",-14,-6)
    closeButton:SetText(L("Close"))
    closeButton:SetScript("OnClick",function() f:Hide() end)
    local scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",12,-40)
    scroll:SetPoint("BOTTOMRIGHT",-32,12)
    local box=CreateFrame("EditBox",nil,scroll)
    ui.inputs[box]=true
    box:SetMaxLetters(0)
    box:SetMultiLine(true)
    box:SetFontObject(ChatFontNormal)
    box:SetWidth(500)
    box:SetAutoFocus(false)
    box:SetScript("OnEscapePressed",function() f:Hide() end)
    box:SetScript("OnTextChanged",function(o,isUserInput)
        if isUserInput and o.readOnly and o.payload then
            o:SetText(o.payload)
            o:HighlightText()
        end
    end)
    scroll:SetScrollChild(box)
    f.box=box
    f.scroll=scroll
    f.applyButton=applyButton
    function f:fitTo(win)
        local w=math.max(280,math.min(560,(win:GetWidth() or 560)-40))
        local h=math.max(180,math.min(320,(win:GetHeight() or 320)-40))
        self:SetSize(w,h)
        box:SetWidth(math.max(200,w-60))
    end
    function f:loadRaw(payload,heading)
        if not payload then return end
        self.title:SetText(heading or L("Skycoat JSON   ·   Ctrl+A / Ctrl+C"))
        applyButton:Hide()
        box.readOnly=true
        box.payload=payload
        box:SetText(payload)
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        if scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
        self:Show()
        box:SetFocus()
        box:HighlightText()
    end
    function f:openImport(heading,onApply)
        self.title:SetText(heading or L("Paste and import design JSON"))
        box.readOnly=false
        box.payload=nil
        box:SetText("")
        applyButton:SetScript("OnClick",function()
            local text=box:GetText()
            if onApply and ready() then onApply(text) end
        end)
        applyButton:Show()
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        if scroll.SetVerticalScroll then scroll:SetVerticalScroll(0) end
        self:Show()
        box:SetFocus()
    end
    function f:load(data,heading)
        if not data then return end
        self:loadRaw(S.json(data,true),heading)
    end
    f:Hide()
    return f
end

local function openOriginal(i)
    if not ready() then return end
    local item=S.items[i]
    if not item or not item.catalog then return end
    local ok,visible=pcall(S.openCatalogOriginal,item)
    if not ok then
        readout:SetText(item.label.." · "..(S.restrictedCapture(visible) and L("Protected") or L("No readable content")))
        readout:Show()
        return
    end
    returnPanel.item=i
    local parent=S.catalogParent(item)
    returnPanel.parentChoice:SetShown(parent~=nil)
    returnPanel.parentIndex=parent
    if parent then returnPanel.parentChoice:SetText(L("Parent").." · "..S.items[parent].native) end
    returnPanel.caption:SetText(item.native.."\n"..S.guide(item))
    window:Hide()
    returnPanel:Show()
end

local function rowStatus(index)
    local item=S.items[index]
    local live=active[index] and active[index].scene
    if live and live.stale then
        local action,status=I.status(item,ui.failedRow==item)
        return action,L("Stale").." · "..(action=="preview" and L("Retry preview") or status),"stale"
    end
    if live and not item.catalog then
        if live.partial then return "preview",L("Incomplete"),"partial" end
        if live.measured then return "preview",L("Measurable"),"ready" end
    end
    return I.status(item,ui.failedRow==item,availability[currentKey(index)])
end
list=function(filtered)
    if not search or not pageLabel then return end
    if not filtered then ui.preview:cancel() end
    local matches=filtered or S.searchItems(search:GetText(),ui.filter)
    ui.scan=nil
    if not filtered and ui.availability and ready() then
        local job={}
        ui.scan=job
        for _,entry in ipairs(entries) do entry:Hide() entry.item,entry.branch=nil,nil end
        pageLabel:SetText(L("Checking availability…"))
        I.scan(matches,ui.availability,function(index)
            local _,_,key=rowStatus(index)
            return key
        end,function()
            return ui.scan==job and window:IsShown() and state.mode=="inspect" and ready()
        end,function(result) list(result) end)
        return
    end
    local item=not customSpec and S.items[state.item]
    ui.favorite:SetText(item and S.favorite(item) and L("[x] Favorite") or L("Favorite"))
    ui.matches=matches
    local rows=ui.branch and S.libraryRows(matches,ui.branch)
    ui.treeButton:SetText(ui.branch and L("Flat list") or L("Hierarchy"))
    ui.parentButton:SetText(ui.branch and ui.branch~="" and ("< "..ui.branch) or L("Root"))
    ui.parentButton:SetEnabled(ui.branch~=nil and ui.branch~="")
    if rows then matches=rows end
    local pages=math.max(1,math.ceil(#matches/pageSize))
    page=math.max(1,math.min(page,pages))
    pageLabel:SetText(L("%d / %d · Results: %d"):format(page,pages,#matches))
    if #matches==0 and not S.bbf.filter and S.bbf.query(search:GetText()) then
        pageLabel:SetText(L("Enable BBF, then /reload"))
    end
    for line,b in ipairs(entries) do
        local entry=matches[(page-1)*pageSize+line]
        local i=entry
        if rows and entry then i=entry.index end
        b.item=i
        b.branch=rows and entry and entry.branch
        b:SetShown(entry~=nil)
        if b.branch then
            b.action="branch"
            b:SetEnabled(true)
            b:SetAlpha(1)
            b.stripe:SetColorTexture(unpack(I.colors.pending))
            b:SetText("> ("..entry.count..") "..entry.title)
        elseif i then
            local item=S.items[i]
            local action,status,key=rowStatus(i)
            b.action=action
            b:SetEnabled(action~="blocked")
            b:SetAlpha(action=="blocked" and .55 or 1)
            b.stripe:SetColorTexture(unpack(I.colors[key]))
            local marker=not customSpec and i==state.item and "› " or (active[i] and "[x] " or "")
            -- Keep the action visible even if a long frame path is truncated.
            local title=rows and entry.title or item.label
            b.display=title
            if action=="preview" then b:SetText(marker..title.."  ·  "..status)
            else b:SetText(marker..status.."  ·  "..title) end
        end
    end
    if ui.showResult then
        ui.showResult=nil
        ui.preview:queue(entries[1])
    end
end

local function dCatalogItem()
    local item=S.items[designCatalog.item] or S.items[1]
    local v=item.variants[designCatalog.variant] or item.variants[1]
    return item,v
end

refreshDesign=function()
    if not designStage or state.mode~="design" then return end
    if not ready() then
        designStage.root:Hide()
        overlay:Hide()
        message:SetText(InCombatLockdown() and L("Design mode paused in combat") or L("Requires Forever 16001"))
        message:Show()
        readout:SetText(message:GetText())
        readout:Show()
        return
    end
    designStage.root:Show()
    designStage:applyLayout()
    if not designDrag then designStage:checkpoint() end
    designUI.magnet:SetText(designStage.magnet and L("[x] Snap") or L("Snap"))
    local item,v=dCatalogItem()
    designUI.sourceBtn:SetText(item.label.." · "..(item.catalog and S.previewStatus(item) or v.label))
    designUI.favorite:SetText(S.favorite(item) and "[x] Fav." or "Fav.")
    local sel=designStage:getSelected()
    local modular=sel and sel.source.modules and not sel.source.subElement
    designUI.reserve:SetEnabled(sel~=nil)
    designUI.reserve:SetText((sel and sel.reserved and "[x] " or "")..L("Reserved area"))
    designUI.modules:SetShown(not not modular)
    designUI.extractBtn:SetWidth(modular and 162 or 242)
    if sel then
        designUI.layerBtn:SetText(("%s (%d)"):format(sel.id,#designStage.nodes))
        local targetLabel=sel.anchor.targetNode=="canvas" and L("Canvas")
            or (sel.anchor.targetNode..(sel.anchor.targetPart and ("."..sel.anchor.targetPart) or ""))
        designUI.targetBtn:SetText(L("Target: ")..targetLabel)
        designUI.myPointBtn:SetText(L("Self: ")..sel.anchor.point)
        designUI.relPointBtn:SetText(L("Target: ")..sel.anchor.relativePoint)
        designUI.dxBox:SetText(tostring(sel.anchor.dx or 0))
        designUI.dyBox:SetText(tostring(sel.anchor.dy or 0))
    else
        designUI.layerBtn:SetText(#designStage.nodes>0 and (L("Select a layer (%d)"):format(#designStage.nodes)) or L("No layers"))
        designUI.targetBtn:SetText(L("Target: –"))
        designUI.myPointBtn:SetText(L("Self: –"))
        designUI.relPointBtn:SetText(L("Target: –"))
        designUI.dxBox:SetText("0")
        designUI.dyBox:SetText("0")
    end
    designUI.snapBtn:SetText(L("Grid: ")..(designStage.gridSnap>0 and (designStage.gridSnap.." UI") or L("Off")))
    designUI.linksBtn:SetText((designStage.showLinks and "[x] " or "")..L("Links/grid"))
    local dCount=S.storage and S.storage.countDesigns() or 0
    designUI.saveBtn:SetText(dCount>0 and (L("Saved (%d)"):format(dCount)) or L("Save to DB"))
    if #designStage.nodes==0 then
        message:SetText(L("Design mode\nAdd elements or individual parts on the left, then connect their anchors."))
        message:Show()
    else
        message:Hide()
    end
    local overlayLevel=canvas:GetFrameLevel()+64
    for _,n in ipairs(designStage.nodes) do
        overlayLevel=math.max(overlayLevel,n.frame:GetFrameLevel()+32)
    end
    overlay:SetFrameLevel(overlayLevel)
    controls:SetFrameLevel(overlayLevel+10)
    exportPanel:SetFrameLevel(overlayLevel+30)
    local odata=designStage:overlayData()
    overlay:SetShown(designStage.showLinks and controls:IsShown() and odata~=nil)
    if overlay:IsShown() then
        overlay:drawDesign(odata)
    end
    local summary
    if sel then
        local targetTag=sel.anchor.targetNode=="canvas" and L("Canvas")
            or (sel.anchor.targetNode..(sel.anchor.targetPart and ("."..sel.anchor.targetPart) or ""))
        summary=L("Design · %s  |  %s -> %s:%s (%+.1f, %+.1f)  |  Scale %d%%  ·  Alpha %d%%"):format(
            sel.id,sel.anchor.point,targetTag,sel.anchor.relativePoint,
            sel.anchor.dx or 0,sel.anchor.dy or 0,
            math.floor((sel.scale or 1)*100+.5),math.floor((sel.alpha or 1)*100+.5))
    else
        summary=L("Design mode · Layers: %d"):format(#designStage.nodes)
    end
    if odata then
        local w,h=canvas:GetWidth()*canvas:GetEffectiveScale()*odata.baseUnitToPixels,
            canvas:GetHeight()*canvas:GetEffectiveScale()*odata.baseUnitToPixels
        for _,n in ipairs(odata.nodes) do
            local r=n.previewPx
            if r.left<0 or r.top<0 or r.right>w or r.bottom>h then
                summary=summary..L("   ·   Clipped: ")..n.id
                break
            end
        end
    end
    local missing=0
    for _,n in ipairs(designStage.nodes) do
        if n.scene.partial then missing=missing+#(n.scene.sample.omissions or {}) end
    end
    if missing>0 then summary=summary..L("   ·   Incomplete · Omissions: %d"):format(missing) end
    if not designDrag and #designStage.nodes>0 then
        local checks=S.workflows.checks(canvas,designStage,nil,resolutions)
        local results={}
        for i,r in ipairs(checks) do
            results[i]=r.label.." "..(#r.issues==0 and "OK" or ("!"..#r.issues))
        end
        summary=summary.."\n"..table.concat(results,"   ·   ")
    end
    if designStatus then summary=summary.."\n"..designStatus end
    readout:SetText(summary)
    readout:Show()
    if ui.details then ui.details() end
end

local function runDesign(action)
    if not ready() then return end
    stopCanvasDrag()
    local oldName=designStage.name
    local ok,result=pcall(action)
    designStatus=ok and result or (L("Error · ")..tostring(result))
    -- Editing a layer must not discard a layout name typed without Enter.
    if ok and designStage.name~=oldName and designUI.nameBox:GetText()==oldName then
        designUI.nameBox:SetText(designStage.name)
    end
    refreshDesign()
end

ui.history=function(forward)
    runDesign(function()
        local ok,msg=designStage:travel(forward)
        if not ok then return tostring(msg) end
        return msg
    end)
end

local function buildDesignPanel(parentScroll,colW)
    local root=CreateFrame("Frame",nil,parentScroll)
    root:SetWidth(colW)
    root:Hide()
    designUI={}
    local group=W.groups(ui,parentScroll,root,colW,"design")
    local dp,dy
    local function dSection(heading)
        dp,dy=group(heading,dy)
    end

    -- Design Section 1: Bausteine (Elemente & Sub-Elemente)
    dSection(L("1 · Elements and parts"))
    designUI.reserve=button(dp,L("Reserved area"),colW,0,dy,function()
        local node=designStage:getSelected()
        if node then node.reserved=not node.reserved or nil refreshDesign() end
    end)
    dy=dy+28
    at(label(dp,L("Search"),"GameFontHighlightSmall"),0,dy+5)
    local query=edit(dp,colW-138,45,dy)
    designUI.query=query
    local sourcePage=1
    local function resetSources() sourcePage=1 end
    query:SetScript("OnTextChanged",resetSources)
    designUI.filter=button(dp,L("All"),86,colW-86,dy,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for i,name in ipairs(S.filters) do
                addMenuChoice(menu,name,function() return ui.designFilter==i end,function()
                    ui.designFilter=i owner:SetText(name) resetSources()
                end)
            end
        end)
    end)
    dy=dy+26
    designUI.sourceBtn=button(dp,L("Select source"),colW-58,0,dy,function(owner)
        local found=S.searchItems(query:GetText(),ui.designFilter)
        local perPage=18
        local pages=math.max(1,math.ceil(#found/perPage))
        sourcePage=math.min(pages,sourcePage)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            if #found==0 then menu:CreateButton(L("No results"),function() end) end
            local function change(delta)
                sourcePage=sourcePage+delta
                C_Timer.After(0,function() if owner:IsVisible() then owner:Click() end end)
            end
            if sourcePage>1 then menu:CreateButton(L("‹ Back"),function() change(-1) end) end
            if sourcePage<pages then
                menu:CreateButton(L("Next ›   %d / %d"):format(sourcePage,pages),function() change(1) end)
            end
            for j=(sourcePage-1)*perPage+1,math.min(#found,sourcePage*perPage) do
                local ii=found[j]
                local item=S.items[ii]
                for vi,v in ipairs(item.variants) do
                    local lbl=item.label.." · "..(item.catalog and S.previewStatus(item) or v.label)
                    addMenuChoice(menu,lbl,function() return designCatalog.item==ii and designCatalog.variant==vi end,function()
                        designCatalog.item,designCatalog.variant=ii,vi
                        S.remember(item)
                        refreshDesign()
                    end)
                end
            end
        end)
    end)
    designUI.favorite=button(dp,"Fav.",54,colW-54,dy,function()
        S.favorite(dCatalogItem(),true)
        refreshDesign()
    end)
    dy=dy+28
    local function sourceModules(v)
        local slot=active[designCatalog.item]
        if v.id=="modular" then return S.copyActionModules(slot and slot.modules) end
    end
    button(dp,L("+ Element"),118,0,dy,function()
        if not designStage or not ready() then return end
        local item,v=dCatalogItem()
        local ok,res=pcall(function()
            return designStage:addNode({itemId=item.id,variantId=v.id,modules=sourceModules(v)})
        end)
        designStatus=ok and (L("Element added: ")..res.id) or (L("Error: ")..tostring(res))
        refreshDesign()
    end)
    button(dp,L("+ Part"),118,124,dy,function(owner)
        if not designStage then return end
        local item,v=dCatalogItem()
        local flags=sourceModules(v)
        local subs,err=designStage:listSubElements(item.id,v.id,flags)
        if #subs==0 then
            designStatus=tostring(err or L("No readable regions"))
            refreshDesign()
            return
        end
        if item.catalog then refreshDesign() end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,sub in ipairs(subs) do
                addMenuChoice(menu,sub.id.." ("..(roleNames[sub.role] or sub.role)..")",function() return false end,function()
                    local ok,res=pcall(function()
                        return designStage:addNode({itemId=item.id,variantId=v.id,subElement=sub.id,modules=flags})
                    end)
                    designStatus=ok and (L("Part added: ")..res.id) or (L("Error: ")..tostring(res))
                    refreshDesign()
                end)
            end
        end)
    end)
    dy=dy+28
    designUI.extractBtn=button(dp,L("Detach part"),colW,0,dy,function(owner)
        local sel=designStage and designStage:getSelected()
        if not sel or sel.source.subElement then
            designStatus=L("Select a whole element before detaching a part")
            refreshDesign()
            return
        end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,part in ipairs(sel.visibleParts or {}) do
                addMenuChoice(menu,part.id.." ("..(roleNames[part.role] or part.role)..")",function() return false end,function()
                    runDesign(function()
                        local created=assert(designStage:extractSubElement(sel.id,part.id,true))
                        return L("Detached: ")..created.id
                    end)
                end)
            end
        end)
    end)
    designUI.modules=button(dp,L("Modules"),76,colW-76,dy,function(owner)
        local sel=designStage:getSelected()
        if not sel or not sel.source.modules then return end
        local id=sel.id
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for _,module in ipairs(S.actionModules) do
                local key=module.id
                local function checked()
                    local n=designStage.byId[id]
                    return n and n.source.modules and n.source.modules[key]
                end
                menu:CreateCheckbox(module.label,checked,function()
                    runDesign(function()
                        local flags=S.copyActionModules(designStage.byId[id].source.modules)
                        flags[key]=not flags[key]
                        designStage:setActionModules(id,flags)
                        return L("Action bar updated")
                    end)
                end)
            end
        end)
    end)
    dy=dy+28
    at(label(dp,L("Active layers / selection"),"GameFontHighlightSmall"),0,dy)
    dy=dy+15
    designUI.layerBtn=button(dp,L("No layers"),colW,0,dy,function(owner)
        if not designStage or #designStage.nodes==0 then return end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,entry in ipairs(designStage:tree()) do
                local n=entry.node
                addMenuChoice(menu,entry.label,function() return designStage:isSelected(n) end,function()
                    designStage:pick(n.id,IsControlKeyDown and IsControlKeyDown())
                    refreshDesign()
                end)
            end
        end)
    end)
    dy=dy+28
    button(dp,L("Group / ungroup"),154,0,dy,function()
        designStatus=designStage:groupSelection()
        refreshDesign()
    end)
    button(dp,L("Visible"),84,158,dy,function()
        local selected=designStage:getSelected()
        if selected then
            local show=not selected.visible
            for _,n in ipairs(designStage.nodes) do if designStage:isSelected(n) then n.visible=show end end
            refreshDesign()
        end
    end)
    dy=dy+28
    at(label(dp,L("Ctrl + click · Select multiple layers"),"GameFontHighlightSmall"),0,dy)
    dy=dy+20

    -- Design Section 2: Verbindung (Anker-Graph)
    dSection(L("2 · Connections and anchors"))
    designUI.targetBtn=button(dp,L("Target: Canvas"),colW,0,dy,function(owner)
        local sel=designStage and designStage:getSelected()
        if not sel then return end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            addMenuChoice(menu,L("Canvas (free)"),function() return sel.anchor.targetNode=="canvas" end,function()
                designStage:unlinkToCanvas(sel.id)
                designStatus=L("Attached to canvas")
                refreshDesign()
            end)
            for _,other in ipairs(designStage.nodes) do
                if other.id~=sel.id and not designStage:wouldCreateCycle(sel.id,other.id) then
                    addMenuChoice(menu,L("Element: ")..other.id,
                        function() return sel.anchor.targetNode==other.id and not sel.anchor.targetPart end,
                        function()
                            local ok,err=designStage:connect(sel.id,sel.anchor.point,other.id,nil,sel.anchor.relativePoint,0,0)
                            designStatus=ok and (L("Connected to ")..other.id) or tostring(err)
                            refreshDesign()
                        end)
                    if not other.source.subElement then
                        for _,part in ipairs(other.visibleParts or {}) do
                            addMenuChoice(menu,"  ↳ "..other.id.."."..part.id,
                                function() return sel.anchor.targetNode==other.id and sel.anchor.targetPart==part.id end,
                                function()
                                    local ok,err=designStage:connect(sel.id,sel.anchor.point,other.id,part.id,sel.anchor.relativePoint,0,0)
                                    designStatus=ok and (L("Connected to ")..other.id.."."..part.id) or tostring(err)
                                    refreshDesign()
                                end)
                        end
                    end
                end
            end
        end)
    end)
    dy=dy+28
    designUI.myPointBtn=button(dp,L("Self: CENTER"),118,0,dy,function(owner)
        local sel=designStage and designStage:getSelected()
        if not sel then return end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for _,pt in ipairs(G.order) do
                addMenuChoice(menu,pt,function() return sel.anchor.point==pt end,function()
                    designStage:connect(sel.id,pt,sel.anchor.targetNode,sel.anchor.targetPart,sel.anchor.relativePoint,sel.anchor.dx,sel.anchor.dy)
                    refreshDesign()
                end)
            end
        end)
    end)
    designUI.relPointBtn=button(dp,L("Target: CENTER"),118,124,dy,function(owner)
        local sel=designStage and designStage:getSelected()
        if not sel then return end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for _,pt in ipairs(G.order) do
                addMenuChoice(menu,pt,function() return sel.anchor.relativePoint==pt end,function()
                    designStage:connect(sel.id,sel.anchor.point,sel.anchor.targetNode,sel.anchor.targetPart,pt,sel.anchor.dx,sel.anchor.dy)
                    refreshDesign()
                end)
            end
        end)
    end)
    dy=dy+28
    at(label(dp,"X","GameFontHighlightSmall"),0,dy+4)
    designUI.dxBox=edit(dp,72,18,dy)
    at(label(dp,"Y","GameFontHighlightSmall"),102,dy+4)
    designUI.dyBox=edit(dp,72,120,dy)
    local function applyOffsetBoxes()
        if not ready() then return end
        local sel=designStage and designStage:getSelected()
        if not sel then return end
        local nx=tonumber(designUI.dxBox:GetText()) or sel.anchor.dx or 0
        local ny=tonumber(designUI.dyBox:GetText()) or sel.anchor.dy or 0
        designStage:setOffset(sel.id,nx,ny,false)
        refreshDesign()
    end
    designUI.dxBox:SetScript("OnEnterPressed",function(o) o:ClearFocus() applyOffsetBoxes() end)
    designUI.dyBox:SetScript("OnEnterPressed",function(o) o:ClearFocus() applyOffsetBoxes() end)
    button(dp,"OK",42,200,dy-1,applyOffsetBoxes)
    dy=dy+28
    button(dp,L("Left"),56,0,dy,function() local s=designStage:getSelected() if s then designStage:nudge(s.id,-4,0) refreshDesign() end end)
    button(dp,L("Right"),56,60,dy,function() local s=designStage:getSelected() if s then designStage:nudge(s.id,4,0) refreshDesign() end end)
    button(dp,L("Up"),56,122,dy,function() local s=designStage:getSelected() if s then designStage:nudge(s.id,0,4) refreshDesign() end end)
    button(dp,L("Down"),56,184,dy,function() local s=designStage:getSelected() if s then designStage:nudge(s.id,0,-4) refreshDesign() end end)
    dy=dy+28
    button(dp,L("Disconnect"),colW,0,dy,function()
        local s=designStage and designStage:getSelected()
        if not s then return end
        designStage:unlinkToCanvas(s.id)
        designStatus=L("Disconnected from target, position preserved")
        refreshDesign()
    end)
    dy=dy+30

    -- Design Section 3: Transform & Ebenen
    dSection(L("3 · Transform and layers"))
    for i,pct in ipairs({50,75,100,125,150}) do
        button(dp,pct.."%",46,(i-1)*49,dy,function()
            local s=designStage and designStage:getSelected()
            if s then designStage:setScale(s.id,pct/100) refreshDesign() end
        end)
    end
    dy=dy+28
    for i,pct in ipairs({100,75,50}) do
        button(dp,"Alpha "..pct.."%",78,(i-1)*82,dy,function()
            local s=designStage and designStage:getSelected()
            if s then designStage:setAlpha(s.id,pct/100) refreshDesign() end
        end)
    end
    dy=dy+28
    button(dp,L("Raise"),56,0,dy,function() local s=designStage:getSelected() if s then designStage:moveOrder(s.id,1) refreshDesign() end end)
    button(dp,L("Lower"),58,60,dy,function() local s=designStage:getSelected() if s then designStage:moveOrder(s.id,-1) refreshDesign() end end)
    button(dp,L("Copy"),60,122,dy,function()
        local s=designStage:getSelected()
        if s then
            runDesign(function()
                local dup=assert(designStage:duplicate(s.id))
                return L("Duplicated: ")..dup.id
            end)
        end
    end)
    button(dp,L("Delete"),56,186,dy,function()
        local s=designStage:getSelected()
        if s then designStage:remove(s.id) designStatus=L("Element removed") refreshDesign() end
    end)
    dy=dy+28
    designUI.snapBtn=button(dp,L("Grid: Off"),118,0,dy,function()
        local order={0,4,8,16}
        local nextSnap=order[1]
        for i,v in ipairs(order) do
            if v==designStage.gridSnap then nextSnap=order[(i % #order)+1] break end
        end
        designStage.gridSnap=nextSnap
        refreshDesign()
    end)
    designUI.linksBtn=button(dp,L("[x] Links/grid"),118,124,dy,function()
        designStage.showLinks=not designStage.showLinks
        refreshDesign()
    end)
    dy=dy+30

    designUI.magnet=button(dp,L("Snap"),colW,0,dy,function()
        designStage.magnet=not designStage.magnet
        refreshDesign()
    end)
    dy=dy+28
    -- Design Section 4: Bühne & Aufnahme
    dSection(L("4 · Canvas and capture"))
    for i,value in ipairs({"000000","FFFFFF","808080","00FF00","FF00FF"}) do
        swatch(dp,({L("Black"),L("White"),L("Gray"),L("Green"),L("Magenta")})[i],(i-1)*49,dy,value,function() updateColor(value) end)
    end
    dy=dy+28
    designUI.shot=button(dp,"Screenshot",118,0,dy,captureScene)
    button(dp,L("Load draft"),118,0,dy,function()
        runDesign(function()
            local draft=S.storage.db().draft
            if not draft then return L("No draft available") end
            designStage:importJSON(draft)
            designUI.nameBox:SetText(designStage.name)
            return L("Draft restored")
        end)
    end)
    button(dp,L("Clear canvas"),118,124,dy,function()
        designStage:clear()
        designStatus=L("Canvas cleared")
        refreshDesign()
    end)
    dy=dy+30

    -- Design Section 5: Layout-Speicher & Export
    dSection(L("5 · Layouts and export"))
    button(dp,L("Privacy and data"),colW,0,dy,function() ui.openPrivacy() end)
    dy=dy+28
    at(label(dp,L("Layout name"),"GameFontHighlightSmall"),0,dy+4)
    designUI.nameBox=edit(dp,154,88,dy)
    designUI.nameBox:SetText(designStage and designStage.name or L("My HUD layout"))
    designUI.nameBox:SetScript("OnEnterPressed",function(o)
        o:ClearFocus()
        if designStage then designStage.name=o:GetText() refreshDesign() end
    end)
    dy=dy+28
    designUI.saveBtn=button(dp,L("Save to DB"),118,0,dy,function()
        if not designStage or not S.storage then return end
        designStage.name=designUI.nameBox:GetText()
        local entry=S.storage.saveDesign(designStage)
        designStatus=L("Layout saved: %s · Layers: %d"):format(entry.designName,entry.nodeCount)
        refreshDesign()
    end)
    button(dp,L("Load layout"),118,124,dy,function(owner)
        if not S.storage then return end
        local names=S.storage.listDesigns()
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if #names==0 then
                addMenuChoice(menu,L("No saved layouts"),function() return false end,function() end)
                return
            end
            for _,dName in ipairs(names) do
                addMenuChoice(menu,dName,function() return designStage.name==dName end,function()
                    local rec=S.storage.loadDesign(dName)
                    if rec and rec.json then
                        local ok,res=pcall(function() return designStage:importJSON(rec.json) end)
                        designStatus=ok and (L("Layout loaded: %s · Layers: %d"):format(dName,res)) or (L("Error: ")..tostring(res))
                        if ok then designUI.nameBox:SetText(designStage.name) end
                        refreshDesign()
                    end
                end)
            end
        end)
    end)
    dy=dy+28
    designUI.json=button(dp,"Design JSON",118,0,dy,function()
        if not designStage then return end
        designStage.name=designUI.nameBox:GetText()
        exportPanel:loadRaw(designStage:exportJSON(true),L("Design JSON (%s)   ·   Ctrl+A / Ctrl+C"):format(designStage.name))
    end)
    button(dp,L("Save a copy"),118,0,dy,function()
        local base=designUI.nameBox:GetText()..L(" · Copy ")
        local index=1
        while S.storage.loadDesign(base..index) do index=index+1 end
        designStage.name=base..index
        designUI.nameBox:SetText(designStage.name)
        S.storage.saveDesign(designStage)
        designStatus=L("Copy saved")
        refreshDesign()
    end)
    button(dp,L("Lua code"),118,124,dy,function()
        if not designStage then return end
        designStage.name=designUI.nameBox:GetText()
        exportPanel:loadRaw(designStage:exportLua(),L("WoW Lua layout (%s)   ·   Ctrl+A / Ctrl+C"):format(designStage.name))
    end)
    dy=dy+28
    button(dp,L("Import JSON"),colW,0,dy,function()
        if not designStage then return end
        exportPanel:openImport(L("Paste and import design JSON"),function(text)
            local ok,res=pcall(function() return designStage:importJSON(text) end)
            if ok then
                exportPanel:Hide()
                designUI.nameBox:SetText(designStage.name)
                designStatus=L("Import successful · Layers: %d"):format(res)
            else
                designStatus=L("Import failed: ")..tostring(res)
            end
            refreshDesign()
        end)
    end)
    dy=dy+30
    button(dp,L("Compare layouts"),colW,0,dy,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,name in ipairs(S.storage.listDesigns()) do
                menu:CreateButton(name,function()
                    exportPanel:loadRaw(designStage:compareSaved(S.storage.loadDesign(name).json),L("Differences from ")..name)
                end)
            end
        end)
    end)
    dy=dy+30
    dSection(L("6 · Custom components"))
    local componentName=edit(dp,colW-8,4,dy)
    componentName:SetText(L("My component"))
    dy=dy+28
    button(dp,L("Save selection"),122,0,dy,function()
        runDesign(function() return designStage:saveComponent(componentName:GetText()) end)
    end)
    button(dp,L("Insert"),116,126,dy,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,name in ipairs(designStage:componentNames()) do
                menu:CreateButton(name,function()
                    runDesign(function() return designStage:insertComponent(name) end)
                end)
            end
        end)
    end)
    dy=dy+32
    group(nil,dy)
    return root
end

local function buildInspectSources(panel,colW,y)
    ui.filterButton=button(panel,L("All"),105,0,y,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for i,name in ipairs(S.filters) do
                addMenuChoice(menu,name,function() return ui.filter==i end,function()
                    ui.request,ui.failedRow=nil,nil
                    ui.filter=i ui.branch=ui.branch and "" page=1 owner:SetText(name) list()
                end)
            end
        end)
    end)
    ui.favorite=button(panel,L("Favorite"),76,108,y,function()
        if not customSpec and state.item then S.favorite(S.items[state.item],true) list() end
    end)
    ui.soloButton=button(panel,"Solo",55,187,y,function(owner)
        ui.solo=not ui.solo
        owner:SetText(ui.solo and "[x] Solo" or "Solo")
        showActive(true)
        later()
    end)
    y=y+28
    ui.availabilityButton=button(panel,I.filters[1].label,colW,0,y,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for _,filter in ipairs(I.filters) do
                local value=filter
                addMenuChoice(menu,value.label,function() return ui.availability==value.key end,function()
                    ui.request,ui.failedRow=nil,nil
                    ui.availability=value.key
                    ui.branch=ui.branch and ""
                    page=1
                    owner:SetText(value.label)
                    ui.preview:cancel()
                    list()
                end)
            end
        end)
    end)
    y=y+28
    local legend=at(label(panel,I.badge("ready").."  ·  "..I.badge("partial").."  ·  "..I.badge("blocked"),"GameFontHighlightSmall"),0,y+1)
    legend:SetWidth(colW)
    legend:SetWordWrap(false)
    y=y+18
    function ui.drill(path)
        ui.preview:cancel()
        ui.request,ui.branch,page=nil,path,1
        list(ui.scan==nil and ui.matches or nil)
    end
    ui.treeButton=button(panel,L("Hierarchy"),94,0,y,function()
        if ui.branch then ui.drill(nil) else ui.drill("") end
    end)
    ui.parentButton=button(panel,L("Root"),colW-98,98,y,function()
        ui.drill(ui.branch:match("^(.+)%.[^.]+$") or "")
    end)
    y=y+28
    local listWrap=CreateFrame("Frame",nil,panel)
    at(listWrap,0,y)
    listWrap:SetSize(colW,26+pageSize*24+27)
    at(label(listWrap,L("Search"),"GameFontHighlightSmall"),0,4)
    search=edit(listWrap,colW-48,48,0)
    search:SetScript("OnTextChanged",function()
        ui.request,ui.failedRow=nil,nil
        ui.preview:cancel()
        ui.showResult=search:GetText()~=""
        ui.branch=ui.branch and ""
        page=1
        list()
    end)
    search:SetScript("OnEditFocusLost",function() ui.preview:cancel() end)
    search:SetScript("OnEnterPressed",function(o)
        o:ClearFocus()
        local row=entries[1]
        if row.branch then ui.drill(row.branch)
        elseif row.item and row.action=="preview" and ready() then activate(row.item) end
    end)
    for line=1,pageSize do
        entries[line]=button(listWrap,"",colW,0,26+(line-1)*24,function(owner)
            if owner.branch then ui.drill(owner.branch)
            elseif owner.action=="original" then openOriginal(owner.item)
            elseif owner.item and owner.action~="blocked" then activate(owner.item) end
        end)
        local stripe=entries[line]:CreateTexture(nil,"OVERLAY")
        stripe:SetSize(3,22)
        stripe:SetPoint("LEFT",entries[line],"LEFT",0,0)
        entries[line].stripe=stripe
        entries[line]:SetScript("OnEnter",function(row) ui.preview:queue(row) end)
        entries[line]:SetScript("OnLeave",function() ui.preview:cancel() end)
    end
    button(listWrap,"‹",30,0,26+pageSize*24,function() ui.request=nil page=page-1 ui.preview:cancel() list(ui.scan==nil and ui.matches or nil) end)
    button(listWrap,"›",30,colW-30,26+pageSize*24,function() ui.request=nil page=page+1 ui.preview:cancel() list(ui.scan==nil and ui.matches or nil) end)
    pageLabel=at(label(listWrap,"","GameFontHighlightSmall"),44,30+pageSize*24)
    y=y+26+pageSize*24+29
    at(label(panel,L("Variant"),"GameFontHighlightSmall"),0,y)
    y=y+15
    variantButton=button(panel,"",colW,0,y,function(owner)
        if customSpec then return end
        local item,v=activeItemVariant()
        if not item then return end
        if item.catalog then
            exportPanel:loadRaw(item.native.." · "..S.previewStatus(item).."\n"..item.sources.frameXML,L("FrameXML source · Ctrl+A / Ctrl+C"))
            return
        end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            local bbfIndex=S.bbf and S.bbf[item.id]
            local flareIndex=S.flare and S.flare[item.id=="quests" and "tracker" or item.id]
            if (item.provider or bbfIndex or flareIndex) and menu.SetScrollMode then menu:SetScrollMode(360) end
            local function link(index)
                if type(index)=="number" then
                    menu:CreateButton(S.items[index].label,function()
                        if ready() then activate(index) end
                    end)
                end
            end
            link(bbfIndex)
            link(flareIndex)
            for i,variant in ipairs(item.variants) do
                addMenuChoice(menu,variant.label,function() return state.variant==i end,function()
                    local pad=S.gamepadBars
                    if variant.guide then
                        activate(state.item,false,nil,i)
                        return
                    elseif state.item==pad.itemIndex and variant.id=="native" and pad.preferred() then
                        activate(pad.itemIndex,false,nil,pad.variantIndex)
                        return
                    end
                    state.variant=i
                    saveSlot(state.item)
                    selectCard()
                end)
            end
            if v.id=="modular" then
                local slot=active[state.item]
                slot.modules=slot.modules or S.defaultActionModules()
                for _,module in ipairs(S.actionModules) do
                    local key=module.id
                    local check=menu:CreateCheckbox(module.label,function() return slot.modules[key] end,function()
                        slot.modules[key]=not slot.modules[key]
                        selectCard()
                    end)
                    if check and check.SetResponse and MenuResponse then check:SetResponse(MenuResponse.Refresh) end
                end
            end
        end)
    end)
    y=y+28
    originalButton=button(panel,L("In-game original"),colW,0,y,function()
        openOriginal(state.item)
    end)
    y=y+28
    local activeTitle=at(label(panel,L("Active elements"),"GameFontNormalSmall"),0,y+2)
    y=y+18
    local activeScroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
    at(activeScroll,0,y)
    activeScroll:SetSize(colW-26,78)
    local activeContent=CreateFrame("Frame",nil,activeScroll)
    activeContent:SetSize(colW-26,78)
    activeScroll:SetScrollChild(activeContent)
    local empty=at(label(activeContent,L("No active elements"),"GameFontHighlightSmall"),4,4)
    local rows={}
    updateActiveList=function()
        local order={}
        for i in pairs(active) do order[#order+1]=i end
        table.sort(order)
        for line,i in ipairs(order) do
            local row=rows[line]
            if not row then
                row=CreateFrame("Frame",nil,activeContent)
                row:SetSize(colW-26,26)
                at(row,0,(line-1)*26)
                row.select=button(row,"",colW-140,0,0,function() activate(row.item) end)
                row.mark=row.select:CreateTexture(nil,"OVERLAY")
                row.mark:SetSize(3,20)
                row.mark:SetPoint("LEFT")
                row.eye=button(row,"",38,104,0,function()
                    local slot=active[row.item]
                    slot.hidden=not slot.hidden
                    showActive(true)
                    updateActiveList()
                    exportPanel:Hide()
                    later()
                end)
                row.lock=button(row,"",42,144,0,function()
                    local slot=active[row.item]
                    slot.locked=not slot.locked
                    statusNotice=slot.locked and L("Position and scale locked") or nil
                    updateActiveList()
                    later()
                end)
                button(row,"×",26,188,0,function() removeItem(row.item) end)
                rows[line]=row
            end
            row.item=i
            active[i].mark=row.mark
            markSlot(active[i])
            row.eye:SetText(active[i].hidden and L("Show") or L("Hide"))
            row.lock:SetText(active[i].locked and L("Unlock") or L("Lock"))
            local stale=active[i].scene and active[i].scene.stale
            row.select:SetText((stale and L("Stale").." · " or not customSpec and i==state.item and "› " or "")..S.items[i].label)
            row:Show()
        end
        for line=#order+1,#rows do rows[line]:Hide() end
        empty:SetShown(#order==0)
        activeTitle:SetText(L("Active elements (%d)"):format(#order))
        local h=math.max(78,#order*26)
        activeContent:SetHeight(h)
        if activeScroll.UpdateScrollChildRect then activeScroll:UpdateScrollChildRect() end
        activeScroll:SetVerticalScroll(math.min(activeScroll:GetVerticalScroll(),h-78))
    end
    y=y+84
    at(label(panel,L("Custom frame (name or picker)"),"GameFontHighlightSmall"),0,y)
    y=y+15
    customInput=edit(panel,colW-64,0,y)
    customInput:SetText(state.customFrame or "")
    customInput:SetScript("OnTextChanged",function(o) o:SetTextColor(1,1,1) end)
    customInput:SetScript("OnEnterPressed",function(o) o:ClearFocus() inspectFrame(o:GetText(),nil) end)
    button(panel,L("Load"),58,colW-58,y-1,function() inspectFrame(customInput:GetText(),nil) end)
    y=y+28
    button(panel,L("Presets"),118,0,y,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for _,frameName in ipairs(S.customPresets) do
                addMenuChoice(menu,frameName,function() return customSpec and customSpec.item.native==frameName end,
                    function() inspectFrame(frameName,nil) end)
            end
        end)
    end)
    button(panel,L("Pick"),118,124,y,pickFrameUnderCursor)
    y=y+30

    return y
end

local function buildDisplayOptions(panel,colW,y)
    local function opacitySlider(title,apply)
        local caption=at(label(panel,title,"GameFontHighlightSmall"),0,y)
        local control=CreateFrame("Slider",nil,panel,"UISliderTemplate")
        control:SetSize(colW-12,16)
        control:SetOrientation("HORIZONTAL")
        at(control,6,y+17)
        control:SetMinMaxValues(0,100)
        control:SetValueStep(1)
        control:SetObeyStepOnDrag(true)
        control:SetValue(0)
        local function set(_,v)
            if state.capturing then restore() end
            caption:SetText(("%s · %d %%"):format(title,math.floor(v+.5)))
            apply(1-v/100)
        end
        set(nil,0)
        control:SetScript("OnValueChanged",set)
        y=y+40
        return control
    end
    menuOpacity=opacitySlider(L("Menu transparency"),function(a)
        controls:SetAlpha(a)
        if a==0 and ui.reveal and not guiHidden then toggleGUI() end
    end)
    ui.backgroundOpacity=opacitySlider(L("Background transparency"),function(a) window.back:SetAlpha(a) end)
    resolutionLabel=at(label(panel,L("Resolution · Native"),"GameFontNormalSmall"),0,y)
    y=y+17
    function ui.resolution(mode)
        stopCanvasDrag()
        exportPanel:Hide()
        state.simulation=mode.width and mode or nil
        local size=mode.width and (" · %d × %d"):format(mode.width,mode.height) or ""
        resolutionLabel:SetText(L("Resolution · ")..mode.label..size)
        fit()
    end
    for i,mode in ipairs(resolutions) do
        button(panel,mode.label,58,(i-1)*60,y,function() ui.resolution(mode) end)
    end
    y=y+29

    return y
end

function ui.sources()
    local sources={}
    for _,slot in pairs(active) do
        if slot.scene and slot.scene.root:IsVisible() then sources[#sources+1]=slot.scene end
    end
    if customSpec and scene and scene.root:IsVisible() then sources[#sources+1]=scene end
    table.sort(sources,function(a,b)
        local x,y=a.root:GetFrameLevel(),b.root:GetFrameLevel()
        if x~=y then return x<y end
        return a.item.id<b.item.id
    end)
    return sources
end
function ui.transfer(owner)
    MenuUtil.CreateContextMenu(owner,function(_,menu)
        local function choice(name,all,part)
            menu:CreateButton(name,function()
                if not ui.interactive() or ui.request then return end
                local ok,err=pcall(S.workflows.transfer,designStage,all and ui.sources() or {scene},part)
                if not ok then
                    readout:SetText(L("Error · ")..tostring(err)) readout:Show()
                    return
                end
                designStatus=nil
                setMode("design")
            end)
        end
        if scene then choice(L("Current element")) end
        if scene and scene.parts[state.region] then choice(L("Selected region"),false,scene.parts[state.region]) end
        choice(L("All visible elements"),true)
    end)
end
local function buildInspectPanel(parentScroll,colW)
    local root=CreateFrame("Frame",nil,parentScroll)
    root:SetWidth(colW)
    parentScroll:SetScrollChild(root)
    local group=W.groups(ui,parentScroll,root,colW,"inspect")
    local panel,y
    local function section(heading)
        panel,y=group(heading,y)
    end

    -- Section 1: Quelle & Element
    section(L("1 · Source and element"))
    y=buildInspectSources(panel,colW,y)
    local function liveText() return (ui.options.live and "[x] " or "")..L("Live updates") end
    ui.liveButton=button(panel,liveText(),118,0,y,function(owner)
        ui.options.live=not ui.options.live
        owner:SetText(liveText())
    end)
    button(panel,L("Frame tree"),118,124,y,function()
        ui.treeOpen=true
        ui.right:Show()
        fit()
        ui.details()
    end)
    y=y+30

    -- Section 2: Ansicht & Hintergrund
    button(panel,L("To designer"),colW,0,y,ui.transfer)
    y=y+29
    section(L("2 · View and background"))
    scaleLabel=at(label(panel,L("Scale"),"GameFontHighlightSmall"),0,y)
    y=y+18
    local slider=CreateFrame("Slider",nil,panel,"UISliderTemplate")
    slider:SetSize(colW-12,16)
    slider:SetOrientation("HORIZONTAL")
    at(slider,6,y)
    slider:SetMinMaxValues(.05,2)
    slider:SetValueStep(.01)
    slider:SetObeyStepOnDrag(true)
    slider:SetValue(state.scale)
    scaleSlider=slider
    slider:SetScript("OnValueChanged",function(_,v)
        if syncingScale then return end
        if state.capturing then restore() end
        if not ready() or (scene and scene.activeSlot and scene.activeSlot.locked) then
            syncingScale=true slider:SetValue(state.scale) syncingScale=false
            return
        end
        state.scale=v
        if not customSpec and active[state.item] then active[state.item].scale=v end
        if scene then
            scene.root:SetScale(v)
            if scene.onScale then scene:onScale() end
        end
        persistSettings()
        later()
    end)
    y=y+22
    for i,pct in ipairs({50,75,100,125,150,200}) do
        button(panel,tostring(pct),39,(i-1)*40,y,function() slider:SetValue(pct/100) end)
    end
    y=y+32
    at(label(panel,L("Background · RGB"),"GameFontHighlightSmall"),0,y+4)
    hex=edit(panel,88,colW-88,y)
    hex:SetMaxLetters(9)
    hex:SetScript("OnEnterPressed",function(o) updateColor(o:GetText()) o:ClearFocus() end)
    y=y+28
    for i,value in ipairs({"000000","FFFFFF","808080","00FF00","FF00FF"}) do
        swatch(panel,({L("Black"),L("White"),L("Gray"),L("Green"),L("Magenta")})[i],(i-1)*49,y,value,function() updateColor(value) end)
    end
    updateColor(state.hex,true)
    y=y+30
    y=buildDisplayOptions(panel,colW,y)

    -- Section 3: Vermessung & Abgleich
    section(L("3 · Measurement and comparison"))
    measureButton=button(panel,"",118,0,y,function()
        state.measure=not state.measure
        measureButton:SetText((state.measure and "[x] " or "")..L("Pixel ruler"))
        persistSettings()
        later()
    end)
    measureButton:SetText((state.measure and "[x] " or "")..L("Pixel ruler"))
    compareButton=button(panel,"",118,124,y,function()
        state.compare=not state.compare
        compareButton:SetText((state.compare and "[x] " or "")..L("Compare"))
        persistSettings()
        later()
    end)
    compareButton:SetText((state.compare and "[x] " or "")..L("Compare"))
    y=y+28
    regionButton=button(panel,L("Region"),colW,0,y,function(owner)
        if not scene then return end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            addMenuChoice(menu,L("Whole element"),function() return state.region==0 end,function() state.region=0 later() end)
            for i,part in ipairs(scene.parts) do
                addMenuChoice(menu,part.id,function() return state.region==i end,function() state.region=i later() end)
            end
        end)
    end)
    y=y+26
    anchorButton=button(panel,L("Anchor"),colW,0,y,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for i,key in ipairs(G.order) do
                addMenuChoice(menu,key,function() return state.anchor==i end,function() state.anchor=i later() end)
            end
        end)
    end)
    y=y+26
    button(panel,L("Measure again"),colW,0,y,function()
        if scene and not (scene.variant.guide or scene.variant.id=="native" or scene.variant.id=="modular" or scene.variant.isNative) then later() else selectCard(true) end
    end)
    y=y+26
    button(panel,L("Save snapshot"),colW,0,y,function()
        if scene then refresh() end
        if not profile then return end
        local entry=S.storage.saveSnapshot(profile)
        statusNotice=L("Snapshot saved · ")..entry.profileId
        refresh()
    end)
    y=y+27
    button(panel,L("Compare saved profiles"),colW,0,y,function() ui.openDiff() end)
    y=y+29

    -- Section 4: Aufnahme
    section(L("4 · Capture"))
    shot=button(panel,"Screenshot",118,0,y,captureScene)
    alphaShot=button(panel,L("B/W alpha pair"),118,124,y,captureAlphaPair)
    at(label(panel,L("Manual: Print Screen · Click to return"),"GameFontHighlightSmall"),0,y)
    y=y+18

    -- Section 5: Export & Speicher
    section(L("5 · Export and storage"))
    button(panel,L("Privacy and data"),colW,0,y,function() ui.openPrivacy() end)
    y=y+28
    ui.json=button(panel,L("Copy JSON"),118,0,y,function()
        if scene then refresh() end
        if profile then exportPanel:load(profile,L("Full JSON · Check before sharing · Ctrl+A / Ctrl+C")) end
    end)
    saveButton=button(panel,L("Save to DB"),colW,0,y,function()
        if scene then refresh() end
        if profile and S.storage then
            S.storage.saveProfile(profile)
            statusNotice=L("Saved to SavedVariables (%d)"):format(S.storage.countProfiles())
            updateSaveButton()
            refresh()
        end
    end)
    y=y+28
    button(panel,L("Export all variants"),colW,0,y,function()
        if not S.storage then return end
        local _,build,_,interface=GetBuildInfo()
        if WOW_PROJECT_ID~=18 or interface~=16001 or InCombatLockdown() then
            statusNotice=L("Batch export unavailable")
            if scene then refresh() end
            return
        end
        local buildStatus=not verifiedBuilds[tostring(build)] and ("Unbestätigter Build ("..tostring(build)..")") or nil
        if scene then scene.root:Hide() end
        local modules
        for i,slot in pairs(active) do
            if S.items[i].id=="actions" then modules=slot.modules break end
        end
        local res=S.storage.exportAll(canvas,state.scale,buildStatus,state.simulation,modules)
        if scene then scene.root:Show() end
        showActive(true)
        statusNotice=L("Export: %d saved, %d skipped"):format(#res.saved,#res.skipped)
        updateSaveButton()
        if scene then refresh() end
        exportPanel:loadRaw(res.json,L("Batch export (%d variants)   ·   Ctrl+A / Ctrl+C"):format(#res.saved))
    end)
    y=y+30
    group(nil,y)
    if parentScroll.UpdateScrollChildRect then parentScroll:UpdateScrollChildRect() end
    updateSaveButton()
    return root
end

toggleGUI=function()
    if state.capturing or guiHidden then restore() return end
    stopCanvasDrag()
    ui.preview:cancel()
    ui.diff:Hide()
    ui.cancelBinding()
    exportPanel:Hide()
    local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if ui.inputs[focus] then focus:ClearFocus() end
    guiHidden=true
    controls:Hide()
    overlay:Hide()
    ui.reveal:SetAlpha(ui.revealAlpha)
    ui.reveal:Show()
end

local function fitSelection()
    if not scene or not profile then return end
    if scene.activeSlot and scene.activeSlot.locked then
        statusNotice=L("Unlock the position before fitting the preview")
        refresh()
        return
    end
    if profile.camera then ui.resetView() end
    local k=math.min((canvas:GetWidth()-24)/profile.widthUI,(canvas:GetHeight()-24)/profile.heightUI,1)
    scene.offsetX,scene.offsetY=0,0
    saveSlot(state.item)
    scaleSlider:SetValue(math.max(.05,math.floor(k*100)/100))
    later()
end

local function setupWorkspace(side,hotkeys)
    ui.diff=I.diffPanel(ui,controls)
    ui.preview=I.preview(ui,controls,side)
    function ui.openDiff()
        if not ui.interactive() or state.mode~="inspect" then return end
        ui.preview:cancel()
        stopCanvasDrag()
        exportPanel:Hide()
        ui.diff:open()
    end
    function ui.hints()
        local keys=ui.options.bindings
        local click=state.mode=="design" and L("Ctrl + click · Select multiple layers").."\n"..keys.undo.." / "..keys.redo.." · "..L("Undo").." / "..L("Redo")
            or L("Click · Select a region\nAlt + drag · Scale")
        hotkeys:SetText(L("Shift + drag · Move the whole element\n")..click.."\n"..L("Wheel · Zoom   Right drag · Pan")
            .."\n"..keys.toggle..L(" · UI    Esc · Back / Close"))
        hotkeys:SetShown(not ui.helpOff and (not ui.options.compact or ui.helpOff==false))
        ui.hideButton:SetText((L("UI · F8"):gsub("F8",function() return keys.toggle end)))
    end
    W.keys(ui,controls,ui.hints)
    ui.reveal=button(window,"Studio · Esc",110,12,12,restore)
    ui.reveal:SetFrameLevel(window:GetFrameLevel()+200)
    ui.reveal:SetAlpha(ui.revealAlpha)
    ui.reveal:Hide()
    ui.reveal:SetScript("OnEnter",function(self) self:SetAlpha(1) end)
    ui.reveal:SetScript("OnLeave",function(self) self:SetAlpha(ui.revealAlpha) end)

    local keys=CreateFrame("Frame",nil,window)
    ui.keys=keys
    local shortcuts={
        undo=function() ui.history(false) end,redo=function() ui.history(true) end,
        reset=function() ui.resetView() end,profiles=ui.openDiff,
        zoomIn=function() ui.zoom(1) end,zoomOut=function() ui.zoom(-1) end,
        vertical=function() ui.addGuide("x") end,horizontal=function() ui.addGuide("y") end,
        search=function()
            side:Show()
            inspectPanel:revealFirst()
            fit()
            search:SetFocus()
            search:HighlightText()
        end,
    }
    keys:SetAllPoints(window)
    keys:SetShown(not InCombatLockdown())
    keyboard(keys,function(key)
        if key=="ESCAPE" and (guiHidden or state.capturing or controls:GetAlpha()==0) then
            restore() return true
        end
        if ui.privacy and ui.privacy:active() then
            if key=="ESCAPE" then ui.privacy:dismiss() return true end
            return
        end
        if ui.bindKey(key) then return true end
        if key=="ESCAPE" then
            for _,panel in ipairs({ui.projects,ui.checks,ui.sky}) do
                if panel:IsShown() then panel:Hide() return true end
            end
        end
        if key=="ESCAPE" and ui.diff:IsShown() then ui.diff:Hide() return true end
        if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
        local chord=W.chord(key)
        if chord==ui.options.bindings.toggle then toggleGUI() return true end
        if not ui.interactive() or exportPanel:IsShown() then return end
        for action,fn in pairs(shortcuts) do
            if chord==ui.options.bindings[action] then
                if (action=="undo" or action=="redo") and state.mode~="design" then return end
                if (action=="search" or action=="profiles") and state.mode~="inspect" then return end
                fn()
                return true
            end
        end
    end)

    local detail=CreateFrame("Frame",nil,controls)
    ui.right=detail
    detail:EnableMouse(true)
    detail:SetWidth(226)
    detail:SetPoint("TOPRIGHT",controls,"TOPRIGHT",0,0)
    detail:SetPoint("BOTTOMRIGHT",controls,"BOTTOMRIGHT",0,102)
    color(detail,.045,.086,.119,.98)
    detail:Hide()
    local description=I.scrollText(detail)
    description:SetPoint("TOPLEFT",detail,"TOPLEFT",12,-48)
    description:SetPoint("BOTTOMRIGHT",detail,"BOTTOMRIGHT",-30,10)
    ui.tree=I.treePanel(ui,detail,description,function(index)
        state.region=index
        later()
    end)
    local function describe(r)
        if not r or not r.left then return L("Measurement pending") end
        return ("X %d     Y %d\n%d × %d px"):format(r.left,r.top,r.width,r.height)
    end
    ui.details=function()
        if not detail:IsShown() then return end
        if ui.tree:mode(state.mode=="inspect") then
            local tree,node=ui.tree:sync(scene,profile,state.region)
            ui.hoverNode(tree,node)
            return
        end
        if state.mode=="design" then
            local n=designStage:getSelected()
            if not n then description:SetText(L("No layer selected")) return end
            local a=n.anchor
            local warning=""
            for _,omission in ipairs(n.scene.sample.omissions or {}) do
                warning=warning.."\n"..tostring(omission.region).." · "..S.displayText(omission.reason)
                if #warning>280 then break end
            end
            description:SetText(L("%s\n\nLayer %d  ·  %s\nGroup  %s\n\n%s -> %s\nTarget  %s\nX %.1f    Y %.1f\n\nScale %.0f %%   Alpha %.0f %%"):format(
                n.label,n.zIndex,n.visible and L("visible") or L("hidden"),n.group or "–",a.point,a.relativePoint,
                a.targetNode=="canvas" and L("Canvas") or a.targetNode,a.dx,a.dy,n.scale*100,n.alpha*100)..warning)
        elseif scene and profile then
            local a=profile.regions[state.region] or profile.reference
            local lines={scene.item.label,scene.variant.label,I.badge(I.sceneStatus(scene)),a.id or L("Whole element"),describe(a.pixelRange),
                ("%.1f × %.1f UI"):format(a.localUI.right-a.localUI.left,a.localUI.bottom-a.localUI.top),
                "",a.resource or profile.nativeFrame, "", S.displayText(profile.verification),
                ("Build %s · %s"):format(profile.client.build,profile.simulation and profile.simulation.mode or L("Native"))}
            if scene.item.catalog then lines[#lines+1]=S.previewStatus(scene.item) end
            if scene.sample.hidden then lines[#lines+1]=L("Original is hidden") end
            if scene.sample.reactionSource then lines[#lines+1]=S.displayText(scene.sample.reactionSource) end
            for i,omission in ipairs(scene.sample.omissions or {}) do
                if i>3 then break end
                lines[#lines+1]=tostring(omission.region).." · "..S.displayText(omission.reason)
            end
            local cmp=profile.comparison
            if cmp then
                lines[#lines+1]="\n"..S.comparisonText(cmp)
                if cmp.modules then
                    local modules=scene.variant.id=="stacked" and {{id="xp",label=L("XP bar")},{id="reputation",label=L("Reputation bar")}} or S.actionModules
                    for _,module in ipairs(modules) do
                        local result=cmp.modules[module.id]
                        if result then
                            local score=result.frame and (result.matched.."/"..result.total) or L("missing")
                            lines[#lines+1]=module.label.."  ·  "..score
                        end
                    end
                end
                local left=math.max(1,math.floor((detail:GetHeight()-370)/30))
                for _,m in ipairs(cmp.matched or {}) do
                    if I.exceeds(m,ui.options.tolerance) and (not a.id or m.referenceRegion==a.id) then
                        lines[#lines+1]=("|cffff785e%s  Δ %.2f UI|r"):format(m.referenceRegion,m.maxDeltaUI)
                        left=left-1
                        if left==0 then break end
                    end
                end
            end
            description:SetText(table.concat(lines,"\n"))
        else description:SetText(L("No measurement")) end
    end

    local footer=CreateFrame("Frame",nil,controls)
    ui.footer=footer
    footer:SetPoint("BOTTOMLEFT")
    footer:SetPoint("BOTTOMRIGHT")
    footer:SetHeight(102)
    footer:EnableMouse(true)
    color(footer,.04,.067,.095)
    local bar=CreateFrame("Frame",nil,footer)
    bar:SetSize(1444,28)
    bar:SetPoint("TOPLEFT",footer,"TOPLEFT",10,-7)
    ui.bar=bar
    button(bar,L("Library"),102,0,0,function() ui.preview:cancel() side:SetShown(not side:IsShown()) fit() end)
    button(bar,"Details",75,106,0,function()
        detail:SetShown(not detail:IsShown()) fit() ui.details()
    end)
    button(bar,L("Help"),64,185,0,function() ui.helpOff=hotkeys:IsShown() ui.hints() end)
    ui.hideButton=button(bar,L("UI · F8"),82,253,0,toggleGUI)
    button(bar,"−",27,894,0,function() ui.zoom(-1) end)
    ui.zoomButton=button(bar,"100%",58,924,0,function() ui.resetView() end)
    button(bar,"+",27,985,0,function() ui.zoom(1) end)
    button(bar,L("View"),78,1016,0,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            local function choice(name,action)
                menu:CreateButton(name,function() if ui.interactive() then action() end end)
            end
            choice(L("Reset view"),ui.resetView)
            choice(L("Privacy and data"),ui.openPrivacy)
            for _,mode in ipairs(resolutions) do
                local target=mode
                choice(mode.label,function() ui.resolution(target) end)
            end
            choice((ui.options.fixed and "[x] " or "")..L("Fixed canvas"),function()
                ui.options.fixed=not ui.options.fixed
                fit()
            end)
            choice(L("Vertical guide"),function() ui.addGuide("x") end)
            choice(L("Horizontal guide"),function() ui.addGuide("y") end)
            choice(L("Clear guides"),ui.clearGuides)
            choice((ui.options.compact and "[x] " or "")..L("Compact mode"),function()
                ui.options.compact=not ui.options.compact
                ui.helpOff=nil
                ui.hints()
                fit()
            end)
            choice(L("Reset sidebar widths"),function()
                ui.options.left,ui.options.right=284,226
                fit()
            end)
        end)
    end)
    button(bar,L("Shortcuts"),90,1098,0,ui.bindMenu)
    button(bar,L("Projects"),94,1192,0,function()
        if ui.sky then ui.sky:Hide() end
        ui.checks:Hide()
        ui.projects:open()
    end)
    ui.side=side
    ui.projects=S.workflows.projects(ui,controls,ui.saveWork,ui.loadWork)
    ui.privacy=S.privacy.panel(ui,controls,function() captureScene(true) end,function()
        local data
        if state.mode=="design" then
            if #designStage.nodes>0 then data=designStage:serialize() end
        elseif scene then
            refresh()
            data=profile
        end
        if not data then ui.notice(L("No measurement")) return end
        exportPanel:load(S.privacy.support(data),L("Support JSON preview · Ctrl+A / Ctrl+C"))
    end,function(group)
        if group=="favorites" or group=="recent" then list() end
        updateSaveButton()
    end)
    button(bar,L("Check resolutions"),148,1290,0,function()
        if ui.sky then ui.sky:Hide() end
        ui.projects:Hide()
        ui.checks:run()
    end)
    ui.checks=S.workflows.review(ui,controls,function()
        return S.workflows.checks(canvas,state.mode=="design" and designStage,ui.sources(),resolutions)
    end,function(id)
        if state.mode=="design" then
            designStage:select(id) refreshDesign()
        elseif id~=scene then
            for i,slot in pairs(active) do if slot==id then activate(i) break end end
        end
    end)
    local auto=button(bar,L("Fit"),96,339,0,fitSelection)
    local reset=button(bar,"100 %",74,439,0,function() scaleSlider:SetValue(1) end)
    local function pin(b,x,w)
        b:SetParent(bar)
        b:ClearAllPoints()
        b:SetWidth(w)
        at(b,x,0)
    end
    pin(shot,517,118) pin(designUI.shot,517,118)
    pin(alphaShot,639,124) pin(ui.json,767,122) pin(designUI.json,767,122)
    local undo=button(bar,L("Undo"),96,339,0,function() ui.history(false) end)
    local redo=button(bar,L("Redo"),74,439,0,function() ui.history(true) end)
    local save=button(bar,L("Save"),124,639,0,function() designUI.saveBtn:Click() end)
    ui.mode=function(inspecting)
        for _,w in ipairs({undo,redo,save}) do w:SetShown(not inspecting) end
        for _,w in ipairs({shot,alphaShot,ui.json,auto,reset}) do w:SetShown(inspecting) end
        designUI.shot:SetShown(not inspecting)
        designUI.json:SetShown(not inspecting)
    end
    readout=at(label(footer,"","GameFontHighlight"),14,37)
    readout:SetPoint("BOTTOMRIGHT",footer,"BOTTOMRIGHT",-14,4)
    readout:SetJustifyV("TOP")
    ui.details()
end

function ui.notice(text)
    if state.mode=="inspect" then statusNotice=text else designStatus=text end
    readout:SetText(text)
    readout:Show()
end

function ui.openPrivacy()
    if not ui.interactive() or ui.request then return end
    ui.preview:cancel()
    ui.cancelBinding()
    ui.projects:Hide()
    ui.checks:Hide()
    ui.diff:Hide()
    if ui.sky then ui.sky:Hide() end
    exportPanel:Hide()
    local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
    if ui.inputs[focus] then focus:ClearFocus() end
    ui.privacy:open()
end

function ui.saveWork()
    local remember=S.storage.db().rememberInputs==true
    saveSlot(state.item)
    local slots=S.array()
    for i,slot in pairs(active) do slots[#slots+1]=S.workflows.slot(i,slot) end
    for _,spec in ipairs(ui.missingSlots or {}) do slots[#slots+1]=spec end
    table.sort(slots,function(a,b) return a.id<b.id end)
    local custom=customSpec and scene and {name=customSpec.item.native,scale=state.scale,x=scene.offsetX,y=scene.offsetY}
    local design=designStage:document()
    if remember then design.designName=designUI.nameBox:GetText() end
    return S.json({type="ForeverUIStudioProject",schemaVersion=1,mode=state.mode,slots=slots,custom=custom,
        selected=S.items[state.item] and S.items[state.item].id,customInput=remember and customInput:GetText() or nil,
        region=scene and scene.parts[state.region] and scene.parts[state.region].id,anchor=state.anchor,
        measure=state.measure,compare=state.compare,hex=state.hex,menu=menuOpacity:GetValue(),
        background=ui.backgroundOpacity:GetValue(),simulation=state.simulation and state.simulation.width,
        options=ui.options,camera=ui.camera,side=ui.side:IsShown(),right=ui.right:IsShown(),
        tree=ui.treeOpen,helpOff=ui.helpOff,scroll=sideScroll:GetVerticalScroll(),
        filter=ui.filter,availability=ui.availability,branch=ui.branch,query=remember and search:GetText() or nil,page=page,solo=ui.solo,
        design=design,layer=designStage.selectedId,selection=designStage.selection,showLinks=designStage.showLinks,
        designQuery=remember and designUI.query:GetText() or nil,designFilter=ui.designFilter,
        designSource=S.workflows.slot(designCatalog.item,designCatalog)})
end

-- Rebuild the inspector from fresh local sources. A missing runtime object
-- stays in the project as an unresolved ID, never as fabricated artwork.
function ui.loadWork(d)
    local F=S.workflows
    local filter,designFilter=S.bbf.restoreFilter(d.filter),S.bbf.restoreFilter(d.designFilter)
    assert((d.mode=="design" or d.mode=="inspect") and type(d.slots)=="table" and type(d.options)=="table"
        and G.number(d.camera.zoom) and d.camera.zoom>=.25 and d.camera.zoom<=4
        and G.number(d.camera.x) and G.number(d.camera.y) and S.filters[filter] and S.filters[designFilter]
        and d.hex:match("^%x%x%x%x%x%x$") and G.number(d.menu) and G.number(d.background),L("Invalid project"))
    S.refreshRuntimeCatalog()
    local index,missing={},{}
    for i,item in ipairs(S.items) do index[item.id]=i end
    for _,spec in ipairs(d.slots) do
        assert(type(spec.id)=="string" and G.number(spec.scale) and spec.scale>=.05 and spec.scale<=2 and
            G.number(spec.x) and G.number(spec.y),L("Invalid project"))
    end
    designStage:checkpoint()
    designStage:loadData(d.design,true)
    designStage.selectedId,designStage.selection=d.layer,d.selection or {}
    designStage.showLinks=d.showLinks~=false
    designUI.nameBox:SetText(designStage.name)
    designStage:checkpoint()
    for _,n in ipairs(designStage.nodes) do if n.placeholder then missing[#missing+1]=n.label end end
    ui.preview:cancel()
    ui.request,ui.failedRow,ui.scan,ui.loading,ui.restoreSelection=nil,nil,nil,nil,nil
    stopCanvasDrag()
    showActive(false)
    if customSpec and scene then recycleCapture(scene) end
    scene,profile,customSpec,active=nil,nil,nil,{}
    state.item,state.variant,state.scale=nil,1,1
    ui.missingSlots={}
    F.restoreOptions(ui.options,d.options)
    ui.camera.zoom,ui.camera.x,ui.camera.y=d.camera.zoom,d.camera.x,d.camera.y
    ui.side:SetShown(d.side)
    ui.right:SetShown(d.right)
    ui.treeOpen,ui.helpOff=d.tree,d.helpOff
    ui.liveButton:SetText((ui.options.live and "[x] " or "")..L("Live updates"))
    inspectPanel.layout()
    designPanel.layout()
    state.measure,state.compare=d.measure,d.compare
    measureButton:SetText((state.measure and "[x] " or "")..L("Pixel ruler"))
    compareButton:SetText((state.compare and "[x] " or "")..L("Compare"))
    updateColor(d.hex,true)
    for _,mode in ipairs(resolutions) do if mode.width==d.simulation then ui.resolution(mode) end end
    ui.backgroundOpacity:SetValue(d.background)
    ui.filter,ui.availability,ui.solo=filter,d.availability,d.solo
    ui.soloButton:SetText(ui.solo and "[x] Solo" or "Solo")
    ui.filterButton:SetText(S.filters[ui.filter])
    for _,v in ipairs(I.filters) do if v.key==ui.availability then ui.availabilityButton:SetText(v.label) end end
    local remember=S.storage.db().rememberInputs==true
    search:SetText(remember and d.query or "")
    ui.branch,page=d.branch,d.page
    ui.designFilter=designFilter
    designUI.filter:SetText(S.filters[ui.designFilter])
    designUI.query:SetText(remember and d.designQuery or "")
    local di,dv=F.resolve(d.designSource,index)
    designCatalog.item,designCatalog.variant=di or 1,dv or 1
    state.customFrame=d.custom and d.custom.name or ""
    customInput:SetText(remember and d.customInput or state.customFrame)
    local function build(item,v,slot)
        local key=item.id.."."..v.id
        local copy=cache[key] or S.newScene(canvas,item,v)
        if item.id~="custom" then cache[key]=copy end
        copy.item,copy.variant,copy.modules=item,v,slot.modules
        copy.offsetX,copy.offsetY=slot.x or 0,slot.y or 0
        copy.inspect,copy.noLoad=true,true
        copy.root:SetScale(slot.scale)
        copy.root:Show()
        local ok=pcall(function()
            if v.isNative or v.id=="modular" or not copy.capturedAt then (v.capture or item.build)(copy,v) end
            copy:center()
            ui.stamp(copy)
            copy.measured=not unloadedResource(copy)
        end)
        copy.noLoad=false
        copy.root:Hide()
        if ok then return copy end
        if item.id=="custom" then recycleCapture(copy) end
        missing[#missing+1]=item.native
    end
    local nextScene
    for _,spec in ipairs(d.slots) do
        local i,j=F.resolve(spec,index)
        if i then
            local item=S.items[i]
            local slot={variant=j,scale=spec.scale,x=spec.x,y=spec.y,hidden=spec.hidden,locked=spec.locked,modules=spec.modules}
            active[i]=slot
            slot.scene=build(item,item.variants[j],slot)
            if slot.scene then
                slot.scene.activeSlot=slot
                if spec.id==d.selected or not state.item then
                    state.item,state.variant,state.scale,nextScene=i,j,slot.scale,slot.scene
                end
            end
        else
            ui.missingSlots[#ui.missingSlots+1]=spec
            missing[#missing+1]=spec.id
        end
    end
    if d.custom then
        local item,v=S.customItem(d.custom.name)
        local custom=build(item,v,d.custom)
        if custom then
            customSpec={item=item,variant=v}
            state.scale,nextScene=d.custom.scale,custom
        end
    end
    syncingScale=true
    scaleSlider:SetValue(state.scale)
    syncingScale=false
    ui.loading={scene=nextScene}
    setMode("inspect")
    ui.loading=nil
    state.anchor=G.order[d.anchor] and d.anchor or 1
    if scene then
        for i,p in ipairs(scene.parts) do if p.id==d.region then state.region=i break end end
    end
    if d.mode=="design" then setMode("design") end
    sideScroll:SetVerticalScroll(d.scroll or 0)
    menuOpacity:SetValue(d.menu)
    persistSettings()
    later()
    if #missing>0 then return L("Source unavailable").." · "..table.concat(missing,", ") end
end
function S.open(requestedMode,initial)
    ui.options=W.options()
    S.initializeCatalog()
    if not InCombatLockdown() then S.refreshRuntimeCatalog() end
    if S.storage then
        local loaded=S.storage.loadSettings(defaultState)
        for k,v in pairs(loaded) do state[k]=v end
        if not S.items[state.item] then state.item=1 end
        if not S.items[state.item].variants[state.variant] then state.variant=1 end
    end
    state.mode=requestedMode or "inspect"
    if initial then state.item,state.variant=initial.itemIndex,initial.variantIndex end
    active[state.item]={variant=state.variant,scale=state.scale,x=0,y=0}
    window=CreateFrame("Frame","ForeverUIStudioWindow",UIParent)
    window:Hide()
    window:SetAllPoints()
    window:SetFrameStrata("FULLSCREEN_DIALOG")
    window:EnableMouse(true)
    window.back=color(window,.18,.2,.22)
    returnPanel=CreateFrame("Frame",nil,UIParent)
    returnPanel:SetFrameStrata("FULLSCREEN_DIALOG")
    returnPanel:SetPoint("TOP",UIParent,"TOP",0,-8)
    returnPanel:SetSize(540,74)
    color(returnPanel,.07,.08,.1)
    returnPanel.caption=at(label(returnPanel,"","GameFontHighlightSmall"),8,8)
    returnPanel.caption:SetWidth(378)
    button(returnPanel,L("Back to Studio"),138,394,8,function() window:Show() end)
    returnPanel.parentChoice=button(returnPanel,L("Parent"),138,394,38,function()
        returnPanel.item=returnPanel.parentIndex
        window:Show()
    end)
    returnPanel:Hide()
    viewport=CreateFrame("Frame",nil,window)
    viewport:SetAllPoints(window)
    viewport:SetClipsChildren(true)
    canvas=CreateFrame("Frame",nil,viewport)
    canvas:SetPoint("CENTER")
    canvas:SetSize(window:GetWidth(),window:GetHeight())
    canvas:SetClipsChildren(true)
    canvas:EnableMouse(true)
    canvas:SetScript("OnMouseDown",function(_,buttonName)
        if ui.startNavigation(buttonName) then return end
        if buttonName=="LeftButton" or state.capturing then handleCanvasClick() end
    end)
    canvas:SetScript("OnMouseUp",function(_,buttonName)
        ui.motion=nil
        if buttonName=="LeftButton" then stopCanvasDrag() end
    end)
    canvas:SetScript("OnEnter",function(c)
        c:SetScript("OnUpdate",function() updateHover() end)
        updateHover()
    end)
    canvas:SetScript("OnLeave",function(c)
        c:SetScript("OnUpdate",nil)
        if not ui.motion then stopCanvasDrag() end
        hoverRegionIndex=nil
        if overlay then overlay:clearHover() end
    end)
    canvas.inspectHover=updateHover
    canvas.inspectClick=handleCanvasClick
    canvas.designStage=nil
    overlay=S.rulers(canvas)
    designStage=S.design and S.design.new(canvas) or nil
    canvas.designStage=designStage
    controls=CreateFrame("Frame",nil,window)
    controls:SetAllPoints()
    W.navigation(ui,canvas,viewport,controls)
    designStage.guides=ui.options.guides
    message=label(controls,"")
    message:SetPoint("CENTER",canvas,"CENTER")
    message:SetWidth(360)
    message:SetJustifyH("CENTER")
    controls:SetFrameLevel(canvas:GetFrameLevel()+20)
    local hotkeys=label(controls,"","GameFontHighlightSmall")
    hotkeys:SetPoint("TOPRIGHT",viewport,"TOPRIGHT",-14,-22)
    hotkeys:SetJustifyH("RIGHT")
    hotkeys:SetAlpha(.7)

    local sideWidth=284
    local side=CreateFrame("Frame",nil,controls)
    side:EnableMouse(true)
    side:SetWidth(sideWidth)
    side:SetPoint("TOPLEFT")
    side:SetPoint("BOTTOMLEFT",controls,"BOTTOMLEFT",0,102)
    color(side,.045,.086,.119,.98)
    divider(side,0,0,sideWidth):SetColorTexture(.15,.83,.72,1)
    at(label(side,"Forever UI Studio","GameFontNormalLarge"),14,12)
    ui.close=button(side,"×",26,sideWidth-36,8,toggle)
    divider(side,12,38,sideWidth-24)

    -- Persistent top mode switcher (Inspektor vs. Design-Modus).
    inspectModeBtn=button(side,L("Inspector"),126,12,44,function() setMode("inspect") end)
    designModeBtn=button(side,L("Design mode"),126,144,44,function() setMode("design") end)
    divider(side,12,74,sideWidth-24)

    -- Scrollable sidebar content so all 5 logical workflow sections remain readable at any viewport height.
    sideScroll=CreateFrame("ScrollFrame",nil,side,"UIPanelScrollFrameTemplate")
    sideScroll:SetPoint("TOPLEFT",side,"TOPLEFT",12,-80)
    sideScroll:SetPoint("BOTTOMRIGHT",side,"BOTTOMRIGHT",-28,8)
    if sideScroll.EnableMouseWheel then sideScroll:EnableMouseWheel(true) end
    sideScroll:SetScript("OnMouseWheel",function(sf,delta)
        local maxScroll=sf.GetVerticalScrollRange and sf:GetVerticalScrollRange() or 0
        local cur=sf.GetVerticalScroll and sf:GetVerticalScroll() or 0
        local nextVal=math.max(0,math.min(maxScroll,cur-delta*28))
        if sf.SetVerticalScroll then sf:SetVerticalScroll(nextVal) end
    end)
    local colW=242
    inspectPanel=buildInspectPanel(sideScroll,colW)
    designPanel=buildDesignPanel(sideScroll,colW)

    setMode=function(mode)
        if mode=="design" and state.mode=="inspect" and scene then
            ui.restoreSelection={id=scene.item.id.."."..scene.variant.id,anchor=state.anchor,
                region=scene.parts[state.region] and scene.parts[state.region].id}
        end
        if ui.sky then ui.sky:Hide() end
        if ui.checks then ui.checks:Hide() end
        if ui.projects then ui.projects:Hide() end
        if ui.privacy then ui.privacy:dismiss() end
        ui.request=nil
        ui.preview:cancel()
        ui.diff:Hide()
        ui.cancelBinding()
        if state.capturing or guiHidden then restore() end
        state.mode=(mode=="design") and "design" or "inspect"
        stopCanvasDrag()
        ui.mode(state.mode=="inspect")
        ui.hints()
        exportPanel:Hide()
        inspectModeBtn:SetText((state.mode=="inspect" and "[x] " or "")..L("Inspector"))
        designModeBtn:SetText((state.mode=="design" and "[x] " or "")..L("Design mode"))
        if fit then fit() end
        if state.mode=="design" then
            showActive(false)
            if scene then scene.root:Hide() end
            inspectPanel:Hide()
            designPanel:Show()
            sideScroll:SetScrollChild(designPanel)
            if sideScroll.SetVerticalScroll then sideScroll:SetVerticalScroll(0) end
            if sideScroll.UpdateScrollChildRect then sideScroll:UpdateScrollChildRect() end
            persistSettings()
            refreshDesign()
        else
            if designStage then designStage.root:Hide() end
            if not InCombatLockdown() then showActive(true) end
            designPanel:Hide()
            inspectPanel:Show()
            sideScroll:SetScrollChild(inspectPanel)
            if sideScroll.SetVerticalScroll then sideScroll:SetVerticalScroll(0) end
            if sideScroll.UpdateScrollChildRect then sideScroll:UpdateScrollChildRect() end
            persistSettings()
            local returning=returnPanel.item
            returnPanel.item=nil
            if ui.loading then
                selectCard(false,ui.loading.scene)
            elseif returning and returning~=state.item then
                activate(returning)
            else
                selectCard()
            end
        end
    end

    setupWorkspace(side,hotkeys)
    exportPanel=export(controls)
    W.grip(ui,side,"left",window)
    W.grip(ui,ui.right,"right",window)

    fit=function()
        local w,h=window:GetWidth(),window:GetHeight()
        if w<1 or h<1 then return end
        local compact=ui.options.compact and .84 or 1
        local bottom=ui.options.compact and 78 or 102
        ui.footer:SetHeight(bottom)
        ui.bar:SetScale(math.max(.1,math.min(compact,(w-20)/ui.bar:GetWidth())))
        local left=side:IsShown() and math.min(ui.options.left*compact,w*.4) or 0
        local right=ui.right:IsShown() and math.min(ui.options.right*compact,w*.4) or 0
        if left+right>w-180 then
            local ratio=math.max(.25,(w-180)/(left+right))
            left,right=left*ratio,right*ratio
        end
        local _,_,factor=G.screen()
        if factor then
            local pixelsPerUnit=factor*window:GetEffectiveScale()
            left=math.floor(left*pixelsPerUnit+.5)/pixelsPerUnit
            bottom=math.floor(bottom*pixelsPerUnit+.5)/pixelsPerUnit
            right=math.floor(right*pixelsPerUnit+.5)/pixelsPerUnit
        end
        if left>0 then
            side:SetScale(left/sideWidth)
            side:SetPoint("BOTTOMLEFT",controls,"BOTTOMLEFT",0,bottom/side:GetScale())
        end
        if right>0 then
            ui.right:SetScale(math.min(compact,right/210))
            ui.right:SetWidth(right/ui.right:GetScale())
            ui.right:SetPoint("BOTTOMRIGHT",controls,"BOTTOMRIGHT",0,bottom/ui.right:GetScale())
        end
        viewport:ClearAllPoints()
        if ui.options.fixed then left,right,bottom=0,0,0 end
        viewport:SetPoint("TOPLEFT",window,"TOPLEFT",left,0)
        viewport:SetPoint("BOTTOMRIGHT",window,"BOTTOMRIGHT",-right,bottom)
        local vw,vh=math.max(1,w-left-right),math.max(1,h-bottom)
        local target=state.simulation
        canvas.simulation=target
        if target then
            local h=768/window:GetEffectiveScale()
            local w=h*target.width/target.height
            ui.placeCanvas(w,h,math.max(.01,math.min(vw/w,vh/h)))
        else
            ui.placeCanvas(vw,vh,1)
        end
        for _,slot in pairs(active) do
            if slot.scene and slot.scene.root:IsVisible() then slot.scene:center() end
        end
        exportPanel:fitTo(window)
        ui.privacy:fit()
        ui.diff:fit()
        if sideScroll.UpdateScrollChildRect then sideScroll:UpdateScrollChildRect() end
        later()
    end
    ui.fit=fit
    window:SetScript("OnSizeChanged",fit)
    window:SetScript("OnUpdate",onUpdate)
    canvas:SetScript("OnSizeChanged",later)
    window:SetScript("OnShow",function()
        ui.failedRow=nil
        returnPanel:Hide()
        ui.keys:SetShown(not InCombatLockdown())
        if not InCombatLockdown() then S.refreshRuntimeCatalog() end
        if controls:GetAlpha()==0 then menuOpacity:SetValue(0) end
        fit()
        setMode(state.mode)
    end)
    window:SetScript("OnHide",function()
        if ui.sky then ui.sky:Hide() end
        ui.checks:Hide()
        ui.projects:Hide()
        ui.request,ui.scan=nil,nil
        ui.preview:cancel()
        ui.cancelBinding()
        ui.diff:Hide()
        state.capturing=false
        stopCanvasDrag()
        restore()
    end)
    window:SetScript("OnMouseDown",function()
        if state.capturing and not controls:IsShown() then state.capturing=false restore() end
    end)
    window:SetScript("OnEvent",function(_,event)
        if not window:IsShown() then return end
        if ui.series and (event=="SCREENSHOT_SUCCEEDED" or event=="SCREENSHOT_FAILED") then
            ui.shotResult(event=="SCREENSHOT_SUCCEEDED")
            return
        end
        if event=="SCREENSHOT_SUCCEEDED" then
            if state.capturing and not controls:IsShown() then
                if alphaState and alphaState.step=="black" then
                    alphaState.step="white"
                    setBackgroundRGB("FFFFFF")
                    triggerScreenshot(alphaState.token)
                elseif alphaState and alphaState.step=="white" then
                    if profile and S.storage then
                        S.storage.recordAlphaPair(profile)
                        statusNotice=L("B/W alpha pair captured and saved")
                    end
                    state.capturing=false
                    restore()
                else
                    state.capturing=false
                    restore()
                end
            end
        elseif event=="SCREENSHOT_FAILED" then
            if ui.unmask then
                restore()
                ui.notice(L("Screenshot failed"))
            elseif alphaState then
                state.capturing=false
                statusNotice=L("Alpha pair failed")
                restore()
            end
            -- Single manual capture remains clean for the manual screenshot key.
        elseif event=="PLAYER_TARGET_CHANGED" then
            if state.mode=="inspect" then
                local current=S.items[state.item]
                if ui.waitingForTarget and current and current.unitToken=="target" and ui.options.live and ui.canPreview() then
                    activate(state.item,false,nil,ui.waitingForTarget)
                    return
                end
                if not customSpec and current and (current.id=="target" or current.unitToken=="target")
                    and current.variants[state.variant].id=="native" then
                    if state.capturing then restore() end
                    if ui.options.live and ui.canPreview() then
                        if scene then resampleLive(scene) else selectCard() end
                    end
                end
            end
        elseif event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then
            ui.preview:cancel()
            ui.diff:Hide()
            ui.cancelBinding()
            ui.keys:SetShown(event=="PLAYER_REGEN_ENABLED")
            state.capturing=false
            stopCanvasDrag()
            restore()
            if state.mode=="design" then
                refreshDesign()
            else
                showActive(event=="PLAYER_REGEN_ENABLED")
                selectCard(event=="PLAYER_REGEN_ENABLED")
            end
        else
            if state.capturing then restore() end
            fit()
        end
    end)
    for _,event in ipairs({"UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED","PLAYER_TARGET_CHANGED","SCREENSHOT_SUCCEEDED","SCREENSHOT_FAILED"}) do window:RegisterEvent(event) end
    table.insert(UISpecialFrames,"ForeverUIStudioWindow")
    if initial and initial.provider then
        ui.addonLibrary(initial.provider)
        S.remember(S.items[state.item])
    end
    window:Show()
end

S.inspect=inspectFrame
SLASH_FOREVERUISTUDIO1="/foreverui"
SlashCmdList.FOREVERUISTUDIO=toggle
