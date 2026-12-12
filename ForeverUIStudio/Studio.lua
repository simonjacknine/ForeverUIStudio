local _, S = ...
local G=S.geometry
local verifiedBuilds={["71139"]=true,["71346"]=true}
local defaultState={mode="inspect",item=1,variant=1,region=0,anchor=1,scale=1,measure=true,compare=false,hex="30343A",customFrame=""}
local state={mode="inspect",item=1,variant=1,region=0,anchor=1,scale=1,measure=true,compare=false,hex="30343A",customFrame=""}
local customSpec=nil -- {item=..., variant=...} when inspecting an arbitrary native frame
local window,canvas,controls,overlay,scene,profile,message,exportPanel,pickerOverlay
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
    {label="Nativ"},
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
local function showActive(show)
    for _,slot in pairs(active) do
        if slot.scene then slot.scene.root:SetShown(show) end
    end
end
local pending,capture=false,0
local alphaState=nil -- {token=..., step="black"|"white", savedHex=...}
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

local function button(parent,text,width,x,y,action)
    local b=CreateFrame("Button",nil,parent,"UIPanelButtonTemplate")
    b:SetSize(width,24)
    at(b,x,y)
    b:SetText(text)
    b:SetScript("OnClick",action)
    return b
end

local function edit(parent,width,x,y)
    local e=CreateFrame("EditBox",nil,parent,"InputBoxTemplate")
    e:SetAutoFocus(false)
    e:SetSize(width,22)
    at(e,x,y)
    e:SetScript("OnEscapePressed",function(o) o:ClearFocus() end)
    return e
end

local function divider(parent,x,y,width)
    local line=parent:CreateTexture(nil,"ARTWORK")
    line:SetPoint("TOPLEFT",parent,"TOPLEFT",x,-y)
    line:SetSize(width,1)
    line:SetColorTexture(.25,.3,.38,.85)
    return line
end

local function addMenuChoice(menu,text,isSelected,onPick)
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
    state.hex=value:upper()
    setBackgroundRGB(state.hex)
    hex:SetText(state.hex)
    if not skipPersist then persistSettings() end
end

local function later()
    if pending or not window or not window:IsShown() then return end
    pending=true
    C_Timer.After(0,function()
        pending=false
        if not window:IsShown() then return end
        if state.mode=="design" then
            if refreshDesign then refreshDesign() end
        elseif scene then
            refresh()
        end
    end)
end

local function hitTestRegions(rx,ry)
    if not scene or not profile then return {} end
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

local function activate(i)
    if i~=state.item or customSpec then saveSlot(state.item) end
    local slot=active[i] or {variant=1,scale=1,x=0,y=0}
    active[i]=slot
    customSpec=nil
    state.item,state.variant,state.scale=i,slot.variant,slot.scale
    if scaleSlider then
        syncingScale=true
        scaleSlider:SetValue(slot.scale)
        syncingScale=false
    end
    selectCard()
end

local function removeItem(i)
    local slot=active[i]
    if not slot then return end
    local item=S.items[i]
    if slot.scene then slot.scene.root:Hide() end
    if item.catalog then
        local key=item.id..".native"
        if cache[key] then
            cache[key].root:Hide()
            spareScenes[#spareScenes+1]=cache[key]
            cache[key]=nil
        end
    end
    active[i]=nil
    if state.item==i and not customSpec then
        state.item=nil
        local other=next(active)
        if other then activate(other) else selectCard() end
    else
        list()
        updateActiveList()
    end
end

local function stopCanvasDrag()
    designDrag,inspectDrag=nil,nil
end

local function updateHover(rx,ry)
    if state.mode=="design" then
        if designDrag and designStage then
            local cx,cy=rx,ry
            if not cx then cx,cy=cursorRootPos() end
            if cx and cy then
                local node=designStage.byId[designDrag.nodeId]
                if node and node.frame then
                    local s=node.frame:GetEffectiveScale()
                    if s>0 then
                        local ndx=designDrag.startDx+(cx-designDrag.startX)/s
                        local ndy=designDrag.startDy+(designDrag.startY-cy)/s
                        designStage:setOffset(node.id,ndx,ndy,true)
                        if refreshDesign then refreshDesign() end
                    end
                end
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
                scaleSlider:SetValue(math.max(.5,math.min(2,math.floor((inspectDrag.startScale+delta)*100+.5)/100)))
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
    if state.capturing and not controls:IsShown() then
        state.capturing=false
        if alphaState then
            setBackgroundRGB(alphaState.savedHex)
            window.back:SetAlpha(alphaState.savedAlpha)
            alphaState=nil
        end
        capture=capture+1
        controls:Show()
        shot:SetText("Screenshot")
        alphaShot:SetText("Alpha-Paar S/W")
        if designUI and designUI.shot then designUI.shot:SetText("Screenshot") end
        later()
        return
    end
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
        designStage:select(pickedId)
        local node=designStage.byId[pickedId]
        if node then
            designDrag={
                nodeId=pickedId,
                startX=rx,
                startY=ry,
                startDx=node.anchor.dx or 0,
                startDy=node.anchor.dy or 0,
            }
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
    saveButton:SetText(count>0 and ("In DB ("..count..")") or "In DB speichern")
end

local function unavailable(err)
    if scene then scene.root:Hide() end
    local key=currentKey()
    if key then availability[key]="Nicht verfügbar" end
    if not customSpec and active[state.item] then active[state.item].scene=nil end
    list()
    scene,profile=nil,nil
    hoverRegionIndex=nil
    overlay:clearHover()
    overlay:Hide()
    exportPanel:Hide()
    message:SetText("Nicht verfügbar\n"..tostring(err))
    message:Show()
    regionButton:SetText("Teilregion")
    readout:SetText("Keine messbare Referenz")
end

refresh=function()
    if not scene then return end
    -- Some client textures stream in after creation. Check only this card, on a bounded timer.
    local current=scene
    local ok,result=pcall(function()
        for _,part in ipairs(current.parts) do
            local obj=part.obj
            if part.role=="statusbar" then obj=obj:GetStatusBarTexture() end
            if obj and obj.IsObjectLoaded and not obj:IsObjectLoaded() then
                return part.id
            end
        end
        scene:center()
        return S.profile(scene,canvas,state.simulation)
    end)
    if not ok then unavailable(result) return end
    if type(result)=="string" then
        profile=nil
        overlay:Hide()
        message:SetText("Ressource wird geladen: "..result)
        message:Show()
        current.attempts=(current.attempts or 0)+1
        if current.attempts>12 then unavailable("Ressource nicht geladen: "..result) return end
        C_Timer.After(.25,function()
            if scene==current and window:IsShown() then later() end
        end)
        return
    end
    current.attempts=0
    message:Hide()
    profile=result
    local compareRange=nil
    local compareSummary=nil
    if state.compare and S.compare then
        local cmp=S.compare(scene,profile,canvas,state.simulation)
        profile.comparison=cmp
        if cmp and cmp.status=="Abgeglichen" then
            compareRange=cmp.overlayPixelRange
            compareSummary=cmp.summary
        elseif cmp and cmp.reason then
            compareSummary="Soll/Ist: "..cmp.reason
        end
    end
    local area=profile.regions[state.region] or profile.reference
    regionButton:SetText(area.id or "Gesamtes Element")
    local key=G.order[state.anchor]
    anchorButton:SetText("Anker · "..key)
    local raw=area.previewPx
    local b=area.pixelRange
    local notes=""
    if b.left then
        local p=G.point(raw,key)
        notes=("X: [%d, %d)   Y: [%d, %d)   ·   %d × %d px\n%s  (%.2f, %.2f) px"):format(
            b.left,b.right,b.top,b.bottom,b.width,b.height,key,p.x,p.y)
        if b.left<0 or b.top<0 or b.right>profile.previewResolution.width or b.bottom>profile.previewResolution.height then
            notes=notes.."   ·   Vorschau beschnitten"
        end
    else
        local u=area.localUI
        notes=("X: [%.2f, %.2f)   Y: [%.2f, %.2f) UI\nPixelkalibrierung: Nicht verifiziert"):format(
            u.left,u.right,u.top,u.bottom)
    end
    if scene.partial and scene.sample and scene.sample.omissions then
        notes=notes.."   ·   Fehlende Regionen: "..#scene.sample.omissions
    end
    if scene.buildStatus then
        notes=notes.."   ·   "..scene.buildStatus
    end
    if compareSummary then
        notes=notes.."   ·   "..compareSummary
    end
    local tail="Frame-/Textur-Bounds · Alpha-Kontur offen"
    if statusNotice then tail=statusNotice.."   ·   "..tail end
    readout:SetText(notes.."\n"..tail)
    scaleLabel:SetText(("Vorschau %d %%   ·   UI-Skala %.3f"):format(math.floor(state.scale*100+.5),profile.globalUIScale))
    local overlayLevel=math.max(canvas:GetFrameLevel()+16,scene.frontLevel or 0)
    overlay:SetFrameLevel(overlayLevel)
    controls:SetFrameLevel(overlayLevel+10)
    exportPanel:SetFrameLevel(overlayLevel+30)
    overlay:SetShown(state.measure and controls:IsShown() and b.left~=nil)
    readout:SetShown(state.measure)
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
end

selectCard=function(forceRetry)
    stopCanvasDrag()
    capture=capture+1
    state.capturing=false
    if alphaState then
        setBackgroundRGB(alphaState.savedHex)
        window.back:SetAlpha(alphaState.savedAlpha)
        alphaState=nil
    end
    shot:SetText("Screenshot")
    alphaShot:SetText("Alpha-Paar S/W")
    exportPanel:Hide()
    if scene and (not scene.activeSlot or scene.activeSlot==active[state.item]) then scene.root:Hide() end
    scene,profile=nil,nil
    hoverRegionIndex=nil
    lastClickHit={x=nil,y=nil,index=0}
    statusNotice=nil
    local item,v=activeItemVariant()
    local slot=not customSpec and active[state.item] or nil
    if slot and slot.scene then slot.scene.root:Hide() end
    originalButton:SetShown(item and item.catalog==true)
    updateActiveList()
    if not item then
        list()
        overlay:Hide()
        message:SetText("Element links auswählen und hinzufügen")
        message:Show()
        variantButton:SetText("Variante")
        regionButton:SetText("Teilregion")
        readout:SetText("")
        return
    end
    local key=item.id.."."..v.id
    if forceRetry then failures[key]=nil end
    variantButton:SetText(item.catalog and "Frame und Quelldatei" or v.label)
    state.region,state.anchor=0,1
    availability[key]=nil
    list()
    local _,build,_,interface=GetBuildInfo()
    if WOW_PROJECT_ID~=18 or interface~=16001 then
        unavailable("Quellenstand für diesen Client nicht belegt (Interface "..tostring(interface)..")")
        return
    end
    local buildStatus=not verifiedBuilds[tostring(build)] and ("Unbestätigter Build ("..tostring(build)..")") or nil
    if InCombatLockdown() then unavailable("Im Kampf pausiert") return end
    if failures[key] then unavailable(failures[key]) return end
    for _,template in ipairs(item.templates) do
        if not C_XMLUtil.GetTemplateInfo(template) then
            unavailable("Vorlage fehlt: "..template)
            return
        end
    end
    scene=cache[key]
    local resample=v.id=="native" or v.isNative or v.id=="modular"
    if not scene or resample then
        scene=scene or (item.catalog and table.remove(spareScenes)) or S.newScene(canvas,item,v)
        scene.item,scene.variant=item,v
        scene.modules=slot and slot.modules or nil
        if resample then cache[key]=scene end
        scene.root:Show()
        local ok,err=pcall(v.capture or item.build,scene,v)
        if not ok then
            if not resample then failures[key]=err end
            unavailable(err)
            return
        end
        cache[key]=scene
    end
    if v.id=="modular" and #scene.parts==0 then
        unavailable("Aktiviere ein ActionBar-Modul.")
        return
    end
    if slot then
        if slot.scene and slot.scene~=scene then slot.scene.root:Hide() end
        slot.scene=scene
        scene.offsetX,scene.offsetY=slot.x,slot.y
    end
    scene.activeSlot=slot
    scene.buildStatus=buildStatus
    scene.attempts=0
    scene.root:SetScale(state.scale)
    if scene.onScale then scene:onScale() end
    scene.root:Show()
    message:Hide()
    persistSettings()
    later()
end

local function inspectFrame(frameName,frameObj)
    local trimmed=type(frameName)=="string" and frameName:match("^%s*(.-)%s*$") or ""
    if trimmed=="" and not frameObj then return end
    local item,v=S.customItem(trimmed~="" and trimmed or nil,frameObj)
    customSpec={item=item,variant=v}
    state.customFrame=trimmed~="" and trimmed or item.native
    if customInput then customInput:SetText(state.customFrame) end
    if not window then S.open("inspect") return end
    if not window:IsShown() then window:Show() elseif state.mode~="inspect" then setMode("inspect") else selectCard(true) end
end

local function restore()
    capture=capture+1
    if alphaState then
        setBackgroundRGB(alphaState.savedHex)
        window.back:SetAlpha(alphaState.savedAlpha)
        alphaState=nil
    end
    controls:Show()
    shot:SetText("Screenshot")
    alphaShot:SetText("Alpha-Paar S/W")
    if designUI and designUI.shot then designUI.shot:SetText("Screenshot") end
    later()
end

local function triggerScreenshot(token)
    C_Timer.After(.25,function()
        if token~=capture then return end
        if Screenshot then
            local success=pcall(Screenshot)
            if success then return end
        end
        -- Manual capture remains clean until /foreverui or a click.
    end)
end

local function captureScene()
    if state.mode=="inspect" and not profile then return end
    if state.mode=="design" and (not designStage or #designStage.nodes==0) then return end
    if state.capturing then state.capturing=false restore() return end
    capture=capture+1
    local token=capture
    state.capturing=true
    exportPanel:Hide()
    local activeShotBtn=(state.mode=="design" and designUI and designUI.shot) or shot
    local function tick(n)
        if token~=capture or not window:IsShown() then return end
        if n>0 then
            activeShotBtn:SetText("Aufnahme in "..n)
            C_Timer.After(1,function() tick(n-1) end)
        else
            controls:Hide()
            overlay:Hide()
            triggerScreenshot(token)
        end
    end
    tick(3)
end

local function captureAlphaPair()
    if not profile then return end
    if state.capturing then state.capturing=false restore() return end
    capture=capture+1
    local token=capture
    state.capturing=true
    alphaState={token=token,step="countdown",savedHex=state.hex,savedAlpha=window.back:GetAlpha()}
    exportPanel:Hide()
    local function tick(n)
        if token~=capture or not window:IsShown() then return end
        if n>0 then
            alphaShot:SetText("Alpha S/W in "..n)
            C_Timer.After(1,function() tick(n-1) end)
        else
            controls:Hide()
            overlay:Hide()
            alphaState.step="black"
            window.back:SetAlpha(1)
            setBackgroundRGB("000000")
            triggerScreenshot(token)
        end
    end
    tick(3)
end

local function pickFrameUnderCursor()
    if InCombatLockdown() then
        statusNotice="Frame-Picker im Kampf gesperrt"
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
        local title=at(label(pickerOverlay,"Frame-Picker aktiv · Ziel anklicken oder [Auswählen], Rechtsklick/Esc bricht ab","GameFontNormalSmall"),12,8)
        title:SetWidth(416)
        pickerOverlay.info=at(label(pickerOverlay,"Unter Mauszeiger: –","GameFontHighlightSmall"),12,28)
        pickerOverlay.info:SetWidth(310)
        button(pickerOverlay,"Abbrechen",90,338,24,function()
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
            local target=resolveMouseFrame()
            o.target=target
            local labelName=target and ((target.GetName and target:GetName()) or (target.GetParentKey and target:GetParentKey()) or target:GetObjectType()) or "–"
            o.info:SetText("Unter Mauszeiger: "..tostring(labelName))
        end)
        pickerOverlay:SetScript("OnMouseDown",function(o,btn)
            if btn=="RightButton" then
                o:Hide()
                window:Show()
                return
            end
            local target=o.target or resolveMouseFrame()
            o:Hide()
            if target then
                local name=(target.GetName and target:GetName()) or nil
                inspectFrame(name,target)
            else
                window:Show()
            end
        end)
    end
    window:Hide()
    pickerOverlay:Show()
end

local function toggle(msg)
    local raw=tostring(msg or ""):match("^%s*(.-)%s*$")
    if raw:lower()=="hier" then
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
        state.mode="inspect"
        if setMode and window then setMode("inspect") end
        inspectFrame(target,nil)
        return
    end
    if not window then S.open() return end
    if window:IsShown() then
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
    f.title=at(label(f,"Skycoat JSON   ·   Strg+A / Strg+C"),12,12)
    local applyButton=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
    applyButton:SetSize(100,24)
    applyButton:SetPoint("TOPRIGHT",f,"TOPRIGHT",-110,-6)
    applyButton:SetText("Importieren")
    applyButton:Hide()
    local closeButton=CreateFrame("Button",nil,f,"UIPanelButtonTemplate")
    closeButton:SetSize(90,24)
    closeButton:SetPoint("TOPRIGHT",f,"TOPRIGHT",-14,-6)
    closeButton:SetText("Schließen")
    closeButton:SetScript("OnClick",function() f:Hide() end)
    local scroll=CreateFrame("ScrollFrame",nil,f,"UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT",12,-40)
    scroll:SetPoint("BOTTOMRIGHT",-32,12)
    local box=CreateFrame("EditBox",nil,scroll)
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
        self.title:SetText(heading or "Skycoat JSON   ·   Strg+A / Strg+C")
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
        self.title:SetText(heading or "Design JSON einfügen & importieren")
        box.readOnly=false
        box.payload=nil
        box:SetText("")
        applyButton:SetScript("OnClick",function()
            local text=box:GetText()
            if onApply then onApply(text) end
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

list=function()
    if not search or not pageLabel then return end
    local query=search:GetText():lower()
    local matches={}
    for i,item in ipairs(S.items) do
        if query=="" or (item.search or item.label:lower()):find(query,1,true) then matches[#matches+1]=i end
    end
    local pages=math.max(1,math.ceil(#matches/pageSize))
    page=math.max(1,math.min(page,pages))
    pageLabel:SetText(("%d / %d · %d Treffer"):format(page,pages,#matches))
    for line,b in ipairs(entries) do
        local i=matches[(page-1)*pageSize+line]
        b.item=i
        b:SetShown(i~=nil)
        if i then
            local item=S.items[i]
            local status=item.catalog and "" or ("  ·  "..(availability[currentKey(i)] or "Nicht verifiziert"))
            b:SetText((not customSpec and i==state.item and "› " or (active[i] and "✓ " or ""))..item.label..status)
        end
    end
end

local function dCatalogItem()
    local item=S.items[designCatalog.item] or S.items[1]
    local v=item.variants[designCatalog.variant] or item.variants[1]
    return item,v
end

refreshDesign=function()
    if not designStage or state.mode~="design" then return end
    if InCombatLockdown() then
        designStage.root:Hide()
        overlay:Hide()
        message:SetText("Design-Modus im Kampf pausiert")
        message:Show()
        readout:SetText("Design-Modus · Im Kampf pausiert")
        readout:Show()
        return
    end
    designStage.root:Show()
    designStage:applyLayout()
    local item,v=dCatalogItem()
    designUI.sourceBtn:SetText(item.label.." · "..v.label)
    local sel=designStage:getSelected()
    if sel then
        designUI.layerBtn:SetText(("%s (%d)"):format(sel.id,#designStage.nodes))
        local targetLabel=sel.anchor.targetNode=="canvas" and "Canvas"
            or (sel.anchor.targetNode..(sel.anchor.targetPart and ("."..sel.anchor.targetPart) or ""))
        designUI.targetBtn:SetText("Ziel: "..targetLabel)
        designUI.myPointBtn:SetText("Ich: "..sel.anchor.point)
        designUI.relPointBtn:SetText("Ziel: "..sel.anchor.relativePoint)
        designUI.dxBox:SetText(tostring(sel.anchor.dx or 0))
        designUI.dyBox:SetText(tostring(sel.anchor.dy or 0))
    else
        designUI.layerBtn:SetText(#designStage.nodes>0 and ("Baustein wählen ("..#designStage.nodes..")") or "Keine Bausteine")
        designUI.targetBtn:SetText("Ziel: –")
        designUI.myPointBtn:SetText("Ich: –")
        designUI.relPointBtn:SetText("Ziel: –")
        designUI.dxBox:SetText("0")
        designUI.dyBox:SetText("0")
    end
    designUI.snapBtn:SetText("Raster: "..(designStage.gridSnap>0 and (designStage.gridSnap.." UI") or "Aus"))
    designUI.linksBtn:SetText((designStage.showLinks and "✓ " or "").."Linien/Gitter")
    local dCount=S.storage and S.storage.countDesigns() or 0
    designUI.saveBtn:SetText(dCount>0 and ("In DB ("..dCount..")") or "In DB speichern")
    if #designStage.nodes==0 then
        message:SetText("Design-Modus\nFüge links Elemente oder einzelne Sub-Elemente hinzu und verbinde sie über ihre Anker.")
        message:Show()
    else
        message:Hide()
    end
    local overlayLevel=canvas:GetFrameLevel()+64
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
        local targetTag=sel.anchor.targetNode=="canvas" and "Canvas"
            or (sel.anchor.targetNode..(sel.anchor.targetPart and ("."..sel.anchor.targetPart) or ""))
        summary=("Design · %s  |  %s → %s:%s (%+.1f, %+.1f)  |  Skala %d%%  ·  Alpha %d%%"):format(
            sel.id,sel.anchor.point,targetTag,sel.anchor.relativePoint,
            sel.anchor.dx or 0,sel.anchor.dy or 0,
            math.floor((sel.scale or 1)*100+.5),math.floor((sel.alpha or 1)*100+.5))
    else
        summary=("Design-Modus · %d Bausteine"):format(#designStage.nodes)
    end
    if designStatus then summary=summary.."\n"..designStatus end
    readout:SetText(summary)
    readout:Show()
end

local function buildDesignPanel(parentScroll,colW)
    local dp=CreateFrame("Frame",nil,parentScroll)
    dp:SetWidth(colW)
    dp:Hide()
    designUI={}
    local dy=0
    local function dSection(heading)
        if dy>0 then
            divider(dp,0,dy,colW)
            dy=dy+8
        end
        at(label(dp,heading,"GameFontNormalSmall"),0,dy)
        dy=dy+18
    end

    -- Design Section 1: Bausteine (Elemente & Sub-Elemente)
    dSection("1 · Bausteine (Element / Sub-Element)")
    designUI.sourceBtn=button(dp,"Quelle wählen",colW,0,dy,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for ii,item in ipairs(S.items) do
                for vi,v in ipairs(item.variants) do
                    local lbl=item.label.." · "..v.label
                    addMenuChoice(menu,lbl,function() return designCatalog.item==ii and designCatalog.variant==vi end,function()
                        designCatalog.item,designCatalog.variant=ii,vi
                        refreshDesign()
                    end)
                end
            end
        end)
    end)
    dy=dy+28
    button(dp,"+ Element",118,0,dy,function()
        if not designStage then return end
        local item,v=dCatalogItem()
        local ok,res=pcall(function()
            return designStage:addNode({itemId=item.id,variantId=v.id})
        end)
        designStatus=ok and ("Element hinzugefügt: "..res.id) or ("Fehler: "..tostring(res))
        refreshDesign()
    end)
    button(dp,"+ Sub-Element",118,124,dy,function(owner)
        if not designStage then return end
        local item,v=dCatalogItem()
        local subs=designStage:listSubElements(item.id,v.id)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,sub in ipairs(subs) do
                addMenuChoice(menu,sub.id.." ("..sub.role..")",function() return false end,function()
                    local ok,res=pcall(function()
                        return designStage:addNode({itemId=item.id,variantId=v.id,subElement=sub.id})
                    end)
                    designStatus=ok and ("Sub-Element hinzugefügt: "..res.id) or ("Fehler: "..tostring(res))
                    refreshDesign()
                end)
            end
        end)
    end)
    dy=dy+28
    designUI.extractBtn=button(dp,"Sub-Element auskoppeln",colW,0,dy,function(owner)
        local sel=designStage and designStage:getSelected()
        if not sel or sel.source.subElement then
            designStatus="Wähle zuerst ein Gesamtelement zum Auskoppeln"
            refreshDesign()
            return
        end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,part in ipairs(sel.visibleParts or {}) do
                addMenuChoice(menu,part.id.." ("..part.role..")",function() return false end,function()
                    local created,err=designStage:extractSubElement(sel.id,part.id,true)
                    designStatus=created and ("Ausgekoppelt: "..created.id) or tostring(err)
                    refreshDesign()
                end)
            end
        end)
    end)
    dy=dy+28
    at(label(dp,"Aktive Ebenen / Auswahl","GameFontHighlightSmall"),0,dy)
    dy=dy+15
    designUI.layerBtn=button(dp,"Keine Bausteine",colW,0,dy,function(owner)
        if not designStage or #designStage.nodes==0 then return end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,n in ipairs(designStage.nodes) do
                local tag=n.id
                if n.anchor.targetNode~="canvas" then
                    tag=tag.." → "..n.anchor.targetNode..(n.anchor.targetPart and ("."..n.anchor.targetPart) or "")
                end
                addMenuChoice(menu,tag,function() return designStage.selectedId==n.id end,function()
                    designStage:select(n.id)
                    refreshDesign()
                end)
            end
        end)
    end)
    dy=dy+30

    -- Design Section 2: Verbindung (Anker-Graph)
    dSection("2 · Verbindung (Anker-Graph)")
    designUI.targetBtn=button(dp,"Ziel: Canvas",colW,0,dy,function(owner)
        local sel=designStage and designStage:getSelected()
        if not sel then return end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            addMenuChoice(menu,"Canvas (Frei)",function() return sel.anchor.targetNode=="canvas" end,function()
                designStage:unlinkToCanvas(sel.id)
                designStatus="Verbindung zu Canvas gelöst"
                refreshDesign()
            end)
            for _,other in ipairs(designStage.nodes) do
                if other.id~=sel.id and not designStage:wouldCreateCycle(sel.id,other.id) then
                    addMenuChoice(menu,"Element: "..other.id,
                        function() return sel.anchor.targetNode==other.id and not sel.anchor.targetPart end,
                        function()
                            local ok,err=designStage:connect(sel.id,sel.anchor.point,other.id,nil,sel.anchor.relativePoint,0,0)
                            designStatus=ok and ("Verbunden mit "..other.id) or tostring(err)
                            refreshDesign()
                        end)
                    if not other.source.subElement then
                        for _,part in ipairs(other.visibleParts or {}) do
                            addMenuChoice(menu,"  ↳ "..other.id.."."..part.id,
                                function() return sel.anchor.targetNode==other.id and sel.anchor.targetPart==part.id end,
                                function()
                                    local ok,err=designStage:connect(sel.id,sel.anchor.point,other.id,part.id,sel.anchor.relativePoint,0,0)
                                    designStatus=ok and ("Verbunden mit "..other.id.."."..part.id) or tostring(err)
                                    refreshDesign()
                                end)
                        end
                    end
                end
            end
        end)
    end)
    dy=dy+28
    designUI.myPointBtn=button(dp,"Ich: CENTER",118,0,dy,function(owner)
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
    designUI.relPointBtn=button(dp,"Ziel: CENTER",118,124,dy,function(owner)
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
    button(dp,"←",56,0,dy,function() local s=designStage:getSelected() if s then designStage:nudge(s.id,-4,0) refreshDesign() end end)
    button(dp,"→",56,60,dy,function() local s=designStage:getSelected() if s then designStage:nudge(s.id,4,0) refreshDesign() end end)
    button(dp,"↑",56,122,dy,function() local s=designStage:getSelected() if s then designStage:nudge(s.id,0,4) refreshDesign() end end)
    button(dp,"↓",56,184,dy,function() local s=designStage:getSelected() if s then designStage:nudge(s.id,0,-4) refreshDesign() end end)
    dy=dy+28
    button(dp,"Verbindung lösen",colW,0,dy,function()
        local s=designStage and designStage:getSelected()
        if not s then return end
        designStage:unlinkToCanvas(s.id)
        designStatus="Vom Ziel gelöst (Position erhalten)"
        refreshDesign()
    end)
    dy=dy+30

    -- Design Section 3: Transform & Ebenen
    dSection("3 · Transform & Ebenen")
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
    button(dp,"Vor",56,0,dy,function() local s=designStage:getSelected() if s then designStage:moveOrder(s.id,1) refreshDesign() end end)
    button(dp,"Zurück",58,60,dy,function() local s=designStage:getSelected() if s then designStage:moveOrder(s.id,-1) refreshDesign() end end)
    button(dp,"Dupliz.",60,122,dy,function()
        local s=designStage:getSelected()
        if s then
            local dup=designStage:duplicate(s.id)
            designStatus=dup and ("Dupliziert: "..dup.id) or "Fehler"
            refreshDesign()
        end
    end)
    button(dp,"Lösch.",56,186,dy,function()
        local s=designStage:getSelected()
        if s then designStage:remove(s.id) designStatus="Element entfernt" refreshDesign() end
    end)
    dy=dy+28
    designUI.snapBtn=button(dp,"Raster: Aus",118,0,dy,function()
        local order={0,4,8,16}
        local nextSnap=order[1]
        for i,v in ipairs(order) do
            if v==designStage.gridSnap then nextSnap=order[(i % #order)+1] break end
        end
        designStage.gridSnap=nextSnap
        refreshDesign()
    end)
    designUI.linksBtn=button(dp,"✓ Linien/Gitter",118,124,dy,function()
        designStage.showLinks=not designStage.showLinks
        refreshDesign()
    end)
    dy=dy+30

    -- Design Section 4: Bühne & Aufnahme
    dSection("4 · Bühne & Aufnahme")
    for i,value in ipairs({"000000","FFFFFF","808080","00FF00","FF00FF"}) do
        button(dp,({"Schw.","Weiß","Grau","Grün","Mag."})[i],46,(i-1)*49,dy,function() updateColor(value) end)
    end
    dy=dy+28
    designUI.shot=button(dp,"Screenshot",118,0,dy,captureScene)
    button(dp,"Bühne leeren",118,124,dy,function()
        designStage:clear()
        designStatus="Bühne geleert"
        refreshDesign()
    end)
    dy=dy+30

    -- Design Section 5: Layout-Speicher & Export
    dSection("5 · Layout-Speicher & Export")
    at(label(dp,"Layout-Name","GameFontHighlightSmall"),0,dy+4)
    designUI.nameBox=edit(dp,154,88,dy)
    designUI.nameBox:SetText(designStage and designStage.name or "Mein HUD-Layout")
    designUI.nameBox:SetScript("OnEnterPressed",function(o)
        o:ClearFocus()
        if designStage then designStage.name=o:GetText() refreshDesign() end
    end)
    dy=dy+28
    designUI.saveBtn=button(dp,"In DB speichern",118,0,dy,function()
        if not designStage or not S.storage then return end
        designStage.name=designUI.nameBox:GetText()
        local entry=S.storage.saveDesign(designStage)
        designStatus=("Layout gespeichert: %s (%d Bausteine)"):format(entry.designName,entry.nodeCount)
        refreshDesign()
    end)
    button(dp,"Layout laden",118,124,dy,function(owner)
        if not S.storage then return end
        local names=S.storage.listDesigns()
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if #names==0 then
                addMenuChoice(menu,"Keine gespeicherten Layouts",function() return false end,function() end)
                return
            end
            for _,dName in ipairs(names) do
                addMenuChoice(menu,dName,function() return designStage.name==dName end,function()
                    local rec=S.storage.loadDesign(dName)
                    if rec and rec.json then
                        local ok,res=pcall(function() return designStage:importJSON(rec.json) end)
                        designStatus=ok and ("Layout geladen: "..dName.." ("..res.." Bausteine)") or ("Fehler: "..tostring(res))
                        designUI.nameBox:SetText(designStage.name)
                        refreshDesign()
                    end
                end)
            end
        end)
    end)
    dy=dy+28
    button(dp,"Design JSON",118,0,dy,function()
        if not designStage then return end
        designStage.name=designUI.nameBox:GetText()
        exportPanel:loadRaw(designStage:exportJSON(true),"Design JSON ("..designStage.name..")   ·   Strg+A / Strg+C")
    end)
    button(dp,"Lua-Code",118,124,dy,function()
        if not designStage then return end
        designStage.name=designUI.nameBox:GetText()
        exportPanel:loadRaw(designStage:exportLua(),"WoW Lua-Layout ("..designStage.name..")   ·   Strg+A / Strg+C")
    end)
    dy=dy+28
    button(dp,"JSON importieren",colW,0,dy,function()
        if not designStage then return end
        exportPanel:openImport("Design JSON einfügen & importieren",function(text)
            local ok,res=pcall(function() return designStage:importJSON(text) end)
            if ok then
                exportPanel:Hide()
                designUI.nameBox:SetText(designStage.name)
                designStatus="Import erfolgreich ("..res.." Bausteine)"
            else
                designStatus="Import fehlgeschlagen: "..tostring(res)
            end
            refreshDesign()
        end)
    end)
    dy=dy+30
    dp:SetHeight(dy)
    return dp
end

local function buildInspectSources(panel,colW,y)
    local listWrap=CreateFrame("Frame",nil,panel)
    at(listWrap,0,y)
    listWrap:SetSize(colW,26+pageSize*24+27)
    at(label(listWrap,"Suche","GameFontHighlightSmall"),0,4)
    search=edit(listWrap,colW-48,48,0)
    search:SetScript("OnTextChanged",function() page=1 list() end)
    for line=1,pageSize do
        entries[line]=button(listWrap,"",colW,0,26+(line-1)*24,function(owner)
            if owner.item then activate(owner.item) end
        end)
    end
    button(listWrap,"‹",30,0,26+pageSize*24,function() page=page-1 list() end)
    button(listWrap,"›",30,colW-30,26+pageSize*24,function() page=page+1 list() end)
    pageLabel=at(label(listWrap,"","GameFontHighlightSmall"),44,30+pageSize*24)
    y=y+26+pageSize*24+29
    at(label(panel,"Variante","GameFontHighlightSmall"),0,y)
    y=y+15
    variantButton=button(panel,"",colW,0,y,function(owner)
        if customSpec then return end
        local item,v=activeItemVariant()
        if not item then return end
        if item.catalog then
            exportPanel:loadRaw(item.native.."\n"..item.sources.frameXML,"FrameXML-Quelle · Strg+A / Strg+C")
            return
        end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for i,variant in ipairs(item.variants) do
                addMenuChoice(menu,variant.label,function() return state.variant==i end,function()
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
    originalButton=button(panel,"Original im Spiel",colW,0,y,function()
        if InCombatLockdown() then return end
        local item=activeItemVariant()
        if not item or not item.catalog then return end
        local ok,visible=pcall(S.openCatalogOriginal,item)
        if not ok then message:SetText(tostring(visible)) message:Show() return end
        returnPanel.caption:SetText(visible and item.label or ("Im Spiel öffnen: "..item.label))
        window:Hide()
        returnPanel:Show()
    end)
    y=y+28
    local activeTitle=at(label(panel,"Aktive Elemente","GameFontNormalSmall"),0,y+2)
    y=y+18
    local activeScroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
    at(activeScroll,0,y)
    activeScroll:SetSize(colW-26,78)
    local activeContent=CreateFrame("Frame",nil,activeScroll)
    activeContent:SetSize(colW-26,78)
    activeScroll:SetScrollChild(activeContent)
    local empty=at(label(activeContent,"Keine aktiven Elemente","GameFontHighlightSmall"),4,4)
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
                row.select=button(row,"",colW-56,0,0,function() activate(row.item) end)
                button(row,"×",26,colW-53,0,function() removeItem(row.item) end)
                rows[line]=row
            end
            row.item=i
            row.select:SetText((not customSpec and i==state.item and "› " or "")..S.items[i].label)
            row:Show()
        end
        for line=#order+1,#rows do rows[line]:Hide() end
        empty:SetShown(#order==0)
        activeTitle:SetText("Aktive Elemente ("..#order..")")
        local h=math.max(78,#order*26)
        activeContent:SetHeight(h)
        if activeScroll.UpdateScrollChildRect then activeScroll:UpdateScrollChildRect() end
        activeScroll:SetVerticalScroll(math.min(activeScroll:GetVerticalScroll(),h-78))
    end
    y=y+84
    at(label(panel,"Freier Frame (Name oder Picker)","GameFontHighlightSmall"),0,y)
    y=y+15
    customInput=edit(panel,colW-64,0,y)
    customInput:SetText(state.customFrame or "")
    customInput:SetScript("OnEnterPressed",function(o) o:ClearFocus() inspectFrame(o:GetText(),nil) end)
    button(panel,"Laden",58,colW-58,y-1,function() inspectFrame(customInput:GetText(),nil) end)
    y=y+28
    button(panel,"Vorlagen",118,0,y,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for _,frameName in ipairs(S.customPresets) do
                addMenuChoice(menu,frameName,function() return customSpec and customSpec.item.native==frameName end,
                    function() inspectFrame(frameName,nil) end)
            end
        end)
    end)
    button(panel,"Picken",118,124,y,pickFrameUnderCursor)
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
            caption:SetText(("%s · %d %%"):format(title,math.floor(v+.5)))
            apply(1-v/100)
        end
        set(nil,0)
        control:SetScript("OnValueChanged",set)
        y=y+40
        return control
    end
    menuOpacity=opacitySlider("Menütransparenz",function(a) controls:SetAlpha(a) end)
    opacitySlider("Hintergrundtransparenz",function(a) window.back:SetAlpha(a) end)
    resolutionLabel=at(label(panel,"Auflösung · Nativ","GameFontNormalSmall"),0,y)
    y=y+17
    for i,mode in ipairs(resolutions) do
        button(panel,mode.label,58,(i-1)*60,y,function()
            stopCanvasDrag()
            exportPanel:Hide()
            state.simulation=mode.width and mode or nil
            local size=mode.width and (" · %d × %d"):format(mode.width,mode.height) or ""
            resolutionLabel:SetText("Auflösung · "..mode.label..size)
            fit()
        end)
    end
    y=y+29

    return y
end

local function buildInspectPanel(parentScroll,colW)
    local panel=CreateFrame("Frame",nil,parentScroll)
    panel:SetWidth(colW)
    parentScroll:SetScrollChild(panel)
    local y=0
    local function section(heading)
        if y>0 then
            divider(panel,0,y,colW)
            y=y+8
        end
        at(label(panel,heading,"GameFontNormalSmall"),0,y)
        y=y+18
    end

    -- Section 1: Quelle & Element
    section("1 · Quelle & Element")
    y=buildInspectSources(panel,colW,y)

    -- Section 2: Ansicht & Hintergrund
    section("2 · Ansicht & Hintergrund")
    scaleLabel=at(label(panel,"Skalierung","GameFontHighlightSmall"),0,y)
    y=y+18
    local slider=CreateFrame("Slider",nil,panel,"UISliderTemplate")
    slider:SetSize(colW-12,16)
    slider:SetOrientation("HORIZONTAL")
    at(slider,6,y)
    slider:SetMinMaxValues(.5,2)
    slider:SetValueStep(.01)
    slider:SetObeyStepOnDrag(true)
    slider:SetValue(state.scale)
    scaleSlider=slider
    slider:SetScript("OnValueChanged",function(_,v)
        if syncingScale then return end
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
    at(label(panel,"Hintergrund · RGB","GameFontHighlightSmall"),0,y+4)
    hex=edit(panel,88,colW-88,y)
    hex:SetMaxLetters(9)
    hex:SetScript("OnEnterPressed",function(o) updateColor(o:GetText()) o:ClearFocus() end)
    y=y+28
    for i,value in ipairs({"000000","FFFFFF","808080","00FF00","FF00FF"}) do
        button(panel,({"Schw.","Weiß","Grau","Grün","Mag."})[i],46,(i-1)*49,y,function() updateColor(value) end)
    end
    updateColor(state.hex,true)
    y=y+30
    y=buildDisplayOptions(panel,colW,y)

    -- Section 3: Vermessung & Abgleich
    section("3 · Vermessung & Abgleich")
    measureButton=button(panel,"",118,0,y,function()
        state.measure=not state.measure
        measureButton:SetText((state.measure and "✓ " or "").."Pixelmessung")
        persistSettings()
        later()
    end)
    measureButton:SetText((state.measure and "✓ " or "").."Pixelmessung")
    compareButton=button(panel,"",118,124,y,function()
        state.compare=not state.compare
        compareButton:SetText((state.compare and "✓ " or "").."Soll/Ist")
        persistSettings()
        later()
    end)
    compareButton:SetText((state.compare and "✓ " or "").."Soll/Ist")
    y=y+28
    regionButton=button(panel,"Teilregion",colW,0,y,function(owner)
        if not scene then return end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            addMenuChoice(menu,"Gesamtes Element",function() return state.region==0 end,function() state.region=0 later() end)
            for i,part in ipairs(scene.parts) do
                addMenuChoice(menu,part.id,function() return state.region==i end,function() state.region=i later() end)
            end
        end)
    end)
    y=y+26
    anchorButton=button(panel,"Anker",colW,0,y,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for i,key in ipairs(G.order) do
                addMenuChoice(menu,key,function() return state.anchor==i end,function() state.anchor=i later() end)
            end
        end)
    end)
    y=y+26
    button(panel,"Neu vermessen",colW,0,y,function()
        if scene and not (scene.variant.id=="native" or scene.variant.id=="modular" or scene.variant.isNative) then later() else selectCard(true) end
    end)
    y=y+26

    -- Section 4: Aufnahme
    section("4 · Aufnahme")
    shot=button(panel,"Screenshot",118,0,y,captureScene)
    alphaShot=button(panel,"Alpha-Paar S/W",118,124,y,captureAlphaPair)
    y=y+26
    at(label(panel,"Manuell: Druck · Klick kehrt zurück","GameFontHighlightSmall"),0,y)
    y=y+18

    -- Section 5: Export & Speicher
    section("5 · Export & Speicher")
    button(panel,"JSON kopieren",118,0,y,function()
        if scene then refresh() end
        if profile then exportPanel:load(profile) end
    end)
    saveButton=button(panel,"In DB speichern",118,124,y,function()
        if scene then refresh() end
        if profile and S.storage then
            S.storage.saveProfile(profile)
            statusNotice="In SavedVariables gespeichert ("..S.storage.countProfiles()..")"
            updateSaveButton()
            refresh()
        end
    end)
    y=y+28
    button(panel,"Alle Varianten exportieren",colW,0,y,function()
        if not S.storage then return end
        local _,build,_,interface=GetBuildInfo()
        if WOW_PROJECT_ID~=18 or interface~=16001 or InCombatLockdown() then
            statusNotice="Sammel-Export nicht verfügbar"
            if scene then refresh() end
            return
        end
        local buildStatus=not verifiedBuilds[tostring(build)] and ("Unbestätigter Build ("..tostring(build)..")") or nil
        if scene then scene.root:Hide() end
        local res=S.storage.exportAll(canvas,state.scale,buildStatus,state.simulation)
        if scene then scene.root:Show() end
        statusNotice=("Export: %d gespeichert, %d übersprungen"):format(#res.saved,#res.skipped)
        updateSaveButton()
        if scene then refresh() end
        exportPanel:loadRaw(res.json,("Sammel-Export (%d Varianten)   ·   Strg+A / Strg+C"):format(#res.saved))
    end)
    y=y+30
    panel:SetHeight(y)
    if parentScroll.UpdateScrollChildRect then parentScroll:UpdateScrollChildRect() end
    updateSaveButton()
    return panel
end

function S.open(requestedMode)
    S.initializeCatalog()
    if S.storage then
        local loaded=S.storage.loadSettings(defaultState)
        for k,v in pairs(loaded) do state[k]=v end
        if not S.items[state.item] then state.item=1 end
        if not S.items[state.item].variants[state.variant] then state.variant=1 end
    end
    if requestedMode then state.mode=requestedMode end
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
    returnPanel:SetSize(356,30)
    color(returnPanel,.07,.08,.1)
    returnPanel.caption=at(label(returnPanel,"","GameFontHighlightSmall"),8,8)
    returnPanel.caption:SetWidth(201)
    button(returnPanel,"Zurück ins Studio",138,213,3,function() window:Show() end)
    returnPanel:Hide()
    canvas=CreateFrame("Frame",nil,window)
    canvas:SetPoint("TOPLEFT",window,"TOPLEFT",284,0)
    canvas:SetPoint("BOTTOMRIGHT",window,"BOTTOMRIGHT",0,76)
    canvas:SetClipsChildren(true)
    canvas:EnableMouse(true)
    canvas:SetScript("OnMouseDown",function(_,buttonName)
        if buttonName=="LeftButton" or state.capturing then handleCanvasClick() end
    end)
    canvas:SetScript("OnMouseUp",function(_,buttonName)
        if buttonName=="LeftButton" then stopCanvasDrag() end
    end)
    canvas:SetScript("OnEnter",function(c)
        c:SetScript("OnUpdate",function() updateHover() end)
        updateHover()
    end)
    canvas:SetScript("OnLeave",function(c)
        c:SetScript("OnUpdate",nil)
        stopCanvasDrag()
        hoverRegionIndex=nil
        if overlay then overlay:clearHover() end
    end)
    canvas.inspectHover=updateHover
    canvas.inspectClick=handleCanvasClick
    canvas.designStage=nil
    overlay=S.rulers(canvas)
    designStage=S.design and S.design.new(canvas) or nil
    canvas.designStage=designStage
    message=label(canvas,"")
    message:SetPoint("CENTER")
    message:SetWidth(360)
    message:SetJustifyH("CENTER")
    controls=CreateFrame("Frame",nil,window)
    controls:SetAllPoints()
    controls:SetFrameLevel(canvas:GetFrameLevel()+20)
    local hotkeys=label(controls,"","GameFontHighlightSmall")
    hotkeys:SetPoint("TOPRIGHT",controls,"TOPRIGHT",-14,-12)
    hotkeys:SetJustifyH("RIGHT")
    hotkeys:SetAlpha(.7)

    local sideWidth=284
    local side=CreateFrame("Frame",nil,controls)
    side:SetWidth(sideWidth)
    side:SetPoint("TOPLEFT")
    side:SetPoint("BOTTOMLEFT")
    color(side,.07,.08,.1)
    at(label(side,"Forever UI Studio","GameFontNormalLarge"),14,12)
    button(side,"×",26,sideWidth-36,8,toggle)
    divider(side,12,38,sideWidth-24)

    -- Persistent top mode switcher (Inspektor vs. Design-Modus).
    inspectModeBtn=button(side,"Inspektor",126,12,44,function() setMode("inspect") end)
    designModeBtn=button(side,"Design-Modus",126,144,44,function() setMode("design") end)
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
        state.mode=(mode=="design") and "design" or "inspect"
        stopCanvasDrag()
        local click=state.mode=="design" and "Klick · Baustein wählen\nZiehen · Baustein verschieben"
            or "Klick · Teilregion wählen\nAlt + Ziehen · Skalieren"
        hotkeys:SetText("Umschalt + Ziehen · Gesamtes Element verschieben\n"..click.."\nEsc · Studio schließen")
        exportPanel:Hide()
        inspectModeBtn:SetText((state.mode=="inspect" and "✓ " or "").."Inspektor")
        designModeBtn:SetText((state.mode=="design" and "✓ " or "").."Design-Modus")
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
            selectCard()
        end
    end

    local footer=CreateFrame("Frame",nil,controls)
    footer:SetPoint("TOPLEFT",canvas,"BOTTOMLEFT")
    footer:SetPoint("BOTTOMRIGHT")
    color(footer,.07,.08,.1)
    readout=at(label(footer,"","GameFontHighlight"),14,8)
    readout:SetPoint("RIGHT",footer,"RIGHT",-14,0)
    exportPanel=export(controls)

    fit=function()
        -- Keep sidebar readable via scroll container; only compact gently on very narrow windows.
        local k=math.min(1,window:GetWidth()/660)
        if k<=0 then return end
        side:SetScale(k)
        local _,_,factor=G.screen()
        local left,bottom=sideWidth*k,76
        if factor then
            local pixelsPerUnit=factor*window:GetEffectiveScale()
            left=math.floor(left*pixelsPerUnit+.5)/pixelsPerUnit
            bottom=math.floor(bottom*pixelsPerUnit+.5)/pixelsPerUnit
        end
        canvas:ClearAllPoints()
        local target=state.mode=="inspect" and state.simulation
        if target then
            local h=768/window:GetEffectiveScale()
            local w=h*target.width/target.height
            canvas:SetSize(w,h)
            canvas:SetScale(math.max(.01,math.min((window:GetWidth()-left)/w,(window:GetHeight()-bottom)/h)))
            canvas:SetPoint("CENTER",window,"CENTER",left/2,bottom/2)
        else
            canvas:SetScale(1)
            canvas:SetPoint("TOPLEFT",window,"TOPLEFT",left,0)
            canvas:SetPoint("BOTTOMRIGHT",window,"BOTTOMRIGHT",0,bottom)
        end
        for _,slot in pairs(active) do
            if slot.scene and slot.scene.root:IsVisible() then slot.scene:center() end
        end
        exportPanel:fitTo(window)
        if sideScroll.UpdateScrollChildRect then sideScroll:UpdateScrollChildRect() end
        later()
    end
    window:SetScript("OnSizeChanged",fit)
    canvas:SetScript("OnSizeChanged",later)
    window:SetScript("OnShow",function()
        returnPanel:Hide()
        if not InCombatLockdown() then S.refreshRuntimeCatalog() end
        if controls:GetAlpha()==0 then menuOpacity:SetValue(0) end
        fit()
        setMode(state.mode)
    end)
    window:SetScript("OnHide",function() state.capturing=false stopCanvasDrag() restore() end)
    window:SetScript("OnMouseDown",function()
        if state.capturing and not controls:IsShown() then state.capturing=false restore() end
    end)
    window:SetScript("OnEvent",function(_,event)
        if not window:IsShown() then return end
        if event=="SCREENSHOT_SUCCEEDED" then
            if state.capturing and not controls:IsShown() then
                if alphaState and alphaState.step=="black" then
                    alphaState.step="white"
                    setBackgroundRGB("FFFFFF")
                    triggerScreenshot(alphaState.token)
                elseif alphaState and alphaState.step=="white" then
                    if profile and S.storage then
                        S.storage.recordAlphaPair(profile)
                        statusNotice="Alpha-Paar (S/W) aufgenommen & gespeichert"
                    end
                    state.capturing=false
                    restore()
                else
                    state.capturing=false
                    restore()
                end
            end
        elseif event=="SCREENSHOT_FAILED" then
            if alphaState then
                state.capturing=false
                statusNotice="Alpha-Paar fehlgeschlagen"
                restore()
            end
            -- Single manual capture remains clean for the manual screenshot key.
        elseif event=="PLAYER_TARGET_CHANGED" then
            if state.mode=="inspect" then
                local current=S.items[state.item]
                if not customSpec and current and current.id=="target" and current.variants[state.variant].id=="native" then selectCard() end
            end
        elseif event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then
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
            fit()
        end
    end)
    for _,event in ipairs({"UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED","PLAYER_TARGET_CHANGED","SCREENSHOT_SUCCEEDED","SCREENSHOT_FAILED"}) do window:RegisterEvent(event) end
    table.insert(UISpecialFrames,"ForeverUIStudioWindow")
    window:Show()
end

S.inspect=inspectFrame
SLASH_FOREVERUISTUDIO1="/foreverui"
SlashCmdList.FOREVERUISTUDIO=toggle
