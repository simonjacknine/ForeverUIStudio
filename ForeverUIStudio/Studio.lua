local _, S = ...
local G=S.geometry
local state={item=1,variant=1,region=0,anchor=1,scale=1,measure=true,hex="30343A"}
local window,canvas,controls,overlay,scene,profile,message,exportPanel
local entries,cache,availability={},{},{}
local variantButton,regionButton,anchorButton,measureButton,scaleLabel,readout,search,hex,shot
local page,pageLabel,originalButton=1
local pageSize=6
local spareScenes={}
local refresh,selectCard,list
local failures={}
local active={[1]={variant=1,scale=1,x=0,y=0}}
local slider,variantLabel,updateActiveList
local resolutions={
    {label="Nativ"},
    {label="1080p",width=1920,height=1080},
    {label="1440p",width=2560,height=1440},
    {label="4K",width=3840,height=2160},
}
local drag
local pending,capture=false,0

local function color(parent,r,g,b,layer)
    local tex=parent:CreateTexture(nil,layer or "BACKGROUND")
    tex:SetAllPoints()
    tex:SetColorTexture(r,g,b,1)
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

local function updateColor(value)
    value=value:match("^#?(%x%x%x%x%x%x)$")
    if not value then hex:SetText(state.hex) return end
    state.hex=value:upper()
    local r,g,b=value:match("^(..)(..)(..)$")
    window.back:SetColorTexture(tonumber(r,16)/255,tonumber(g,16)/255,tonumber(b,16)/255,1)
    hex:SetText(state.hex)
end

local function later()
    if pending or not window or not window:IsShown() then return end
    pending=true
    C_Timer.After(0,function()
        pending=false
        if window:IsShown() and scene then refresh() end
    end)
end

local function unavailable(err)
    if scene then scene.root:Hide() end
    if active[state.item] then active[state.item].scene=nil end
    availability[state.item]="Nicht verfügbar"
    list()
    scene,profile=nil,nil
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
            if obj.IsObjectLoaded and not obj:IsObjectLoaded() then
                return part.id
            end
        end
        scene.offsetX,scene.offsetY=active[state.item].x,active[state.item].y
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
    if scene.partial then notes=notes.."   ·   Fehlende Regionen: "..#scene.sample.omissions end
    readout:SetText(notes.."\nFrame-/Textur-Bounds · Alpha-Kontur offen")
    scaleLabel:SetText(("Vorschau %d %%   ·   UI-Skala %.3f"):format(math.floor(state.scale*100+.5),profile.globalUIScale))
    overlay:SetShown(state.measure and controls:IsShown() and b.left~=nil)
    readout:SetShown(state.measure)
    overlay:SetFrameLevel(math.max(canvas:GetFrameLevel()+16,scene.frontLevel or 0))
    if overlay:IsShown() then overlay:draw(profile,area,key) end
end

selectCard=function()
    capture=capture+1
    state.capturing=false
    shot:SetText("Screenshot")
    exportPanel:Hide()
    drag=nil
    scene,profile=nil,nil
    list()
    updateActiveList()
    variantLabel:SetText(state.item and S.items[state.item].id=="actions" and "Zusammenstellung" or "Variante")
    local slot=active[state.item]
    originalButton:SetShown(state.item~=nil and S.items[state.item].catalog==true)
    if not slot then
        overlay:Hide()
        message:SetText("Element links auswählen und hinzufügen")
        message:Show()
        variantButton:SetText("Variante")
        regionButton:SetText("Teilregion")
        readout:SetText("")
        return
    end
    if slot.scene then slot.scene.root:Hide() end
    slot.scene=nil
    state.variant,state.scale=slot.variant,slot.scale
    slider:SetValue(slot.scale)
    local item=S.items[state.item]
    local v=item.variants[state.variant]
    variantButton:SetText(item.catalog and "Frame und Quelldatei" or v.label)
    state.region,state.anchor=0,1
    availability[state.item]=nil
    list()
    local _,build,_,interface=GetBuildInfo()
    if WOW_PROJECT_ID~=18 or interface~=16001 or (build~="71139" and build~="71346") then
        unavailable("Quellenstand für diesen Client nicht belegt ("..tostring(build)..")")
        return
    end
    if InCombatLockdown() then unavailable("Im Kampf pausiert") return end
    local key=item.id.."."..v.id
    if failures[key] then unavailable(failures[key]) return end
    for _,template in ipairs(item.templates) do
        if not C_XMLUtil.GetTemplateInfo(template) then
            unavailable("Vorlage fehlt: "..template)
            return
        end
    end
    scene=cache[key]
    local resample=v.id=="native" or item.id=="actions"
    if not scene or resample then
        if not scene and item.catalog then
            scene=table.remove(spareScenes)
            if scene then scene.item,scene.variant=item,v end
        end
        scene=scene or S.newScene(canvas,item,v)
        if resample then cache[key]=scene end
        if item.id=="actions" then
            slot.modules=slot.modules or S.defaultActionModules()
            scene.modules=slot.modules
        end
        scene.root:Show()
        local ok,err=pcall(v.capture or item.build,scene,v)
        if not ok then
            if not resample then failures[key]=err end
            unavailable(err)
            return
        end
        cache[key]=scene
    end
    if item.id=="actions" and #scene.parts==0 then
        local first=scene.sample.omissions and scene.sample.omissions[1]
        local text=first and first.reason or "Aktiviere ein ActionBar-Modul."
        scene.root:Hide()
        scene=nil
        overlay:Hide()
        message:SetText(text)
        message:Show()
        regionButton:SetText("Teilregion")
        readout:SetText("")
        return
    end
    slot.scene=scene
    scene.attempts=0
    scene.root:SetScale(state.scale)
    scene.root:Show()
    message:Hide()
    later()
end

local function activate(i)
    active[i]=active[i] or {variant=1,scale=1,x=0,y=0}
    state.item=i
    selectCard()
end

local function removeItem(i)
    local slot=active[i]
    if not slot then return end
    if slot.scene then slot.scene.root:Hide() end
    local item=S.items[i]
    if item.catalog then
        local key=item.id..".native"
        if cache[key] then
            cache[key].root:Hide()
            spareScenes[#spareScenes+1]=cache[key]
            cache[key]=nil
        end
    end
    active[i]=nil
    if state.item==i then
        state.item=next(active)
        selectCard()
    else
        list()
        updateActiveList()
    end
end

local function createActiveList(parent)
    local panel=CreateFrame("Frame",nil,parent)
    at(panel,12,616)
    panel:SetSize(236,118)
    panel:EnableMouse(true)
    panel:SetIgnoreParentAlpha(true)
    color(panel,.07,.08,.1)
    local title=at(label(panel,"Aktive Elemente","GameFontNormal"),10,8)
    local scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
    at(scroll,8,31)
    scroll:SetSize(196,78)
    local content=CreateFrame("Frame",nil,scroll)
    content:SetSize(196,78)
    scroll:SetScrollChild(content)
    local empty=at(label(content,"Keine aktiven Elemente","GameFontHighlightSmall"),4,4)
    local rows={}
    updateActiveList=function()
        local order={}
        for i in pairs(active) do order[#order+1]=i end
        table.sort(order)
        local count=#order
        for line,i in ipairs(order) do
            local row=rows[line]
            if not row then
                row=CreateFrame("Frame",nil,content)
                rows[line]=row
                row:SetSize(196,26)
                at(row,0,(line-1)*26)
                row.select=button(row,"",164,0,0,function() activate(row.item) end)
                button(row,"×",26,168,0,function() removeItem(row.item) end)
            end
            row.item=i
            row.select:SetText((i==state.item and "› " or "")..S.items[i].label)
            row:Show()
        end
        for line=count+1,#rows do rows[line]:Hide() end
        empty:SetShown(count==0)
        title:SetText("Aktive Elemente ("..count..")")
        local height=math.max(scroll:GetHeight(),count*26)
        content:SetHeight(height)
        scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(),height-scroll:GetHeight()))
    end
end

local function restore()
    capture=capture+1
    controls:Show()
    shot:SetText("Screenshot")
    if scene then later() end
end

local function captureScene()
    if not profile then return end
    if state.capturing then state.capturing=false restore() return end
    capture=capture+1
    local token=capture
    state.capturing=true
    exportPanel:Hide()
    local function tick(n)
        if token~=capture or not window:IsShown() then return end
        if n>0 then
            shot:SetText("Aufnahme in "..n)
            C_Timer.After(1,function() tick(n-1) end)
        else
            controls:Hide()
            overlay:Hide()
            C_Timer.After(.25,function()
                if token~=capture then return end
                if Screenshot then
                    local success=pcall(Screenshot)
                    if success then return end
                end
                -- Manual capture remains clean until /foreverui or a click.
            end)
        end
    end
    tick(3)
end

local function toggle()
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
    local title=at(label(f,""),12,12)
    button(f,"Schließen",90,456,6,function() f:Hide() end)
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
    scroll:SetScrollChild(box)
    f:SetScript("OnShow",function()
        title:SetText((f.sourceText and "FrameXML-Quelle" or "Skycoat JSON").."   ·   Strg+A / Strg+C")
        box:SetText(f.sourceText or S.json(profile,true))
        box:SetFocus()
        box:HighlightText()
    end)
    f:SetScript("OnHide",function() f.sourceText=nil end)
    f:Hide()
    return f
end

list=function()
    if not pageLabel then return end
    local query=search:GetText():lower()
    local matches={}
    for i,item in ipairs(S.items) do
        if query=="" or (item.search or item.label:lower()):find(query,1,true) then
            matches[#matches+1]=i
        end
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
            local status=item.catalog and "" or ("  ·  "..(availability[i] or "Nicht verifiziert"))
            b:SetText((i==state.item and "› " or (active[i] and "✓ " or ""))..item.label..status)
        end
    end
end

function S.open()
    S.initializeCatalog()
    window=CreateFrame("Frame","ForeverUIStudioWindow",UIParent)
    window:Hide()
    window:SetAllPoints()
    window:SetFrameStrata("FULLSCREEN_DIALOG")
    window:EnableMouse(true)
    canvas=CreateFrame("Frame",nil,window)
    canvas:SetAllPoints(window)
    window.back=color(canvas,.18,.2,.22)
    canvas:SetClipsChildren(true)
    overlay=S.rulers(canvas)
    message=label(canvas,"")
    message:SetPoint("CENTER")
    message:SetWidth(350)
    message:SetJustifyH("CENTER")
    controls=CreateFrame("Frame",nil,window)
    controls:SetAllPoints()
    controls:SetFrameLevel(canvas:GetFrameLevel()+20)
    local side=CreateFrame("Frame",nil,controls)
    side:EnableMouse(true)
    side:SetWidth(260)
    side:SetPoint("TOPLEFT",controls,"TOPLEFT",20,0)
    side:SetPoint("BOTTOMLEFT",controls,"BOTTOMLEFT",20,0)
    color(side,.07,.08,.1)
    at(label(side,"Forever UI Studio","GameFontNormalLarge"),14,14)
    button(side,"×",26,224,8,toggle)
    at(label(side,"Suche", "GameFontHighlightSmall"),14,48)
    search=edit(side,178,65,41)
    search:SetScript("OnTextChanged",function() page=1 list() end)
    for line=1,pageSize do
        local b=button(side,"",236,12,68+(line-1)*21,function(owner)
            if owner.item then activate(owner.item) end
        end)
        b:SetHeight(21)
        entries[line]=b
    end
    button(side,"‹",30,12,196,function() page=page-1 list() end)
    button(side,"›",30,218,196,function() page=page+1 list() end)
    pageLabel=at(label(side,"","GameFontHighlightSmall"),51,202)
    variantLabel=at(label(side,"Variante","GameFontNormalSmall"),14,225)
    variantButton=button(side,"",236,12,242,function(owner)
        if not state.item then return end
        local item=S.items[state.item]
        if item.catalog then
            exportPanel.sourceText=item.native.."\n"..item.sources.frameXML
            exportPanel:Show()
            return
        end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if S.items[state.item].id=="actions" then
                local slot=active[state.item]
                slot.modules=slot.modules or S.defaultActionModules()
                for _,module in ipairs(S.actionModules) do
                    local key=module.id
                    local check=menu:CreateCheckbox(module.label,function() return slot.modules[key] end,function()
                        slot.modules[key]=not slot.modules[key]
                        selectCard()
                    end)
                    check:SetResponse(MenuResponse.Refresh)
                end
                return
            end
            for i,v in ipairs(S.items[state.item].variants) do
                menu:CreateButton(v.label,function() active[state.item].variant=i selectCard() end)
            end
        end)
    end)
    scaleLabel=at(label(side,"Skalierung","GameFontHighlightSmall"),14,283)
    slider=CreateFrame("Slider",nil,side,"UISliderTemplate")
    slider:SetSize(221,16)
    slider:SetOrientation("HORIZONTAL")
    at(slider,20,309)
    slider:SetMinMaxValues(.5,2)
    slider:SetValueStep(.01)
    slider:SetObeyStepOnDrag(true)
    slider:SetValue(1)
    slider:SetScript("OnValueChanged",function(_,v)
        if not state.item then return end
        active[state.item].scale=v
        state.scale=v
        if scene then scene.root:SetScale(v) end
        later()
    end)
    for i,pct in ipairs({50,75,100,125,150,200}) do
        button(side,tostring(pct),39,12+(i-1)*39,332,function() slider:SetValue(pct/100) end)
    end
    at(label(side,"Hintergrund · RGB","GameFontNormalSmall"),14,375)
    hex=edit(side,84,157,367)
    hex:SetMaxLetters(7)
    hex:SetScript("OnEnterPressed",function(o) updateColor(o:GetText()) o:ClearFocus() end)
    for i,value in ipairs({"000000","FFFFFF","808080","00FF00","FF00FF"}) do
        button(side,({"Schw.","Weiß","Grau","Grün","Mag."})[i],47,12+(i-1)*47,397,function() updateColor(value) end)
    end
    updateColor(state.hex)
    measureButton=button(side,"",236,12,437,function()
        state.measure=not state.measure
        measureButton:SetText((state.measure and "✓ " or "").."Pixelmessung anzeigen")
        later()
    end)
    measureButton:SetText("✓ Pixelmessung anzeigen")
    regionButton=button(side,"Teilregion",236,12,468,function(owner)
        if not scene then return end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            menu:CreateButton("Gesamtes Element",function() state.region=0 later() end)
            for i,part in ipairs(scene.parts) do
                menu:CreateButton(part.id,function() state.region=i later() end)
            end
        end)
    end)
    anchorButton=button(side,"Anker",236,12,495,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for i,key in ipairs(G.order) do
                menu:CreateButton(key,function() state.anchor=i later() end)
            end
        end)
    end)
    button(side,"Neu vermessen",236,12,528,function() if scene and scene.variant.id~="native" and scene.item.id~="actions" then later() else selectCard() end end)
    shot=button(side,"Screenshot",114,12,567,captureScene)
    button(side,"JSON kopieren",118,130,567,function()
        if scene then refresh() end
        if profile then exportPanel:Show() end
    end)
    at(label(side,"Manuell: Druck · Klick kehrt zurück","GameFontHighlightSmall"),14,599)
    -- A separate return button leaves the Blizzard UI fully interactive, including 3D scenes.
    local returnPanel=CreateFrame("Frame",nil,UIParent)
    returnPanel:SetFrameStrata("FULLSCREEN_DIALOG")
    returnPanel:SetPoint("TOP",UIParent,"TOP",0,-8)
    returnPanel:SetSize(356,30)
    color(returnPanel,.07,.08,.1)
    local liveLabel=at(label(returnPanel,"","GameFontHighlightSmall"),8,8)
    liveLabel:SetWidth(201)
    button(returnPanel,"Zurück ins Studio",138,213,3,function() window:Show() end)
    returnPanel:Hide()
    originalButton=button(side,"Original im Spiel",236,12,736,function()
        if InCombatLockdown() then return end
        local item=S.items[state.item]
        if not item or not item.catalog then return end
        local ok,visible=pcall(S.openCatalogOriginal,item)
        if not ok then message:SetText(tostring(visible)) message:Show() return end
        liveLabel:SetText(visible and item.label or ("Im Spiel öffnen: "..item.label))
        window:Hide()
        returnPanel:Show()
    end)
    createActiveList(side)
    local function opacitySlider(title,y,initial,apply)
        local caption=at(label(side,title,"GameFontHighlightSmall"),14,y)
        local control=CreateFrame("Slider",nil,side,"UISliderTemplate")
        control:SetSize(220,16)
        control:SetOrientation("HORIZONTAL")
        at(control,20,y+18)
        control:SetMinMaxValues(0,100)
        control:SetValueStep(1)
        control:SetObeyStepOnDrag(true)
        control:SetValue(initial)
        local function set(_,v)
            caption:SetText(("%s · %d %%"):format(title,math.floor(v+.5)))
            apply(1-v/100)
        end
        set(nil,initial)
        control:SetScript("OnValueChanged",set)
        return control
    end
    local menuSlider=opacitySlider("Menütransparenz",765,30,function(a) controls:SetAlpha(a) end)
    opacitySlider("Hintergrundtransparenz",807,0,function(a) window.back:SetAlpha(a) end)
    at(label(side,"Ziehen: bewegen · Umschalt+Ziehen: skalieren","GameFontHighlightSmall"),12,850)
    canvas:EnableMouse(true)
    local function hitItem(x,y)
        local best,level
        for i,slot in pairs(active) do
            local current=slot.scene
            if current and current.root:IsVisible() then
                local z=current.frontLevel or current.root:GetFrameLevel()
                for _,part in ipairs(current.parts) do
                    local box=part.role~="mask" and part.role~="layout" and G.rect(part.obj)
                    if box and x>=box.left and x<box.right and -y>=box.top and -y<box.bottom then
                        if not level or z>level or (z==level and (i==state.item or (best~=state.item and i>best))) then
                            best,level=i,z
                        end
                        break
                    end
                end
            end
        end
        return best
    end
    canvas:SetScript("OnMouseDown",function(_,buttonName)
        if state.capturing then state.capturing=false restore() return end
        if buttonName~="LeftButton" then return end
        local x,y=GetCursorPosition()
        local i=hitItem(x,y)
        if not i then return end
        if i~=state.item then activate(i) end
        if not scene then return end
        local slot=active[i]
        drag={x=x,y=y,startX=slot.x,startY=slot.y,slot=slot,
            scaling=IsShiftKeyDown(),startScale=slot.scale}
    end)
    canvas:SetScript("OnMouseUp",function() drag=nil end)
    canvas:SetScript("OnUpdate",function()
        if not drag then return end
        if not IsMouseButtonDown("LeftButton") then drag=nil return end
        local x,y=GetCursorPosition()
        local scale=canvas:GetEffectiveScale()
        if drag.scaling then
            local value=drag.startScale+(x-drag.x)/(160*scale)
            slider:SetValue(math.max(.5,math.min(2,math.floor(value*100+.5)/100)))
        else
            drag.slot.x=drag.startX+(x-drag.x)/scale
            drag.slot.y=drag.startY+(y-drag.y)/scale
            later()
        end
    end)
    local footer=CreateFrame("Frame",nil,controls)
    footer:SetHeight(72)
    footer:SetPoint("BOTTOMLEFT",side,"BOTTOMRIGHT")
    footer:SetPoint("BOTTOMRIGHT")
    color(footer,.07,.08,.1)
    readout=at(label(footer,"","GameFontHighlight"),14,8)
    exportPanel=export(controls)
    local resolutionLabel=at(label(side,"Auflösung · Nativ","GameFontNormalSmall"),14,876)
    local function fit()
        local k=math.min(1,window:GetHeight()/928,window:GetWidth()/630)
        if k<=0 then return end
        side:SetScale(k)
        local target=state.simulation
        canvas:ClearAllPoints()
        if target then
            -- Forever uses a 768-unit reference height at every display resolution.
            local h=768/window:GetEffectiveScale()
            local w=h*target.width/target.height
            canvas:SetSize(w,h)
            canvas:SetScale(math.min(window:GetWidth()/w,window:GetHeight()/h))
            canvas:SetPoint("CENTER",window,"CENTER",0,0)
        else
            canvas:SetScale(1)
            canvas:SetAllPoints(window)
        end
        later()
    end
    for i,mode in ipairs(resolutions) do
        button(side,mode.label,58,12+(i-1)*59,893,function()
            drag=nil
            exportPanel:Hide()
            state.simulation=mode.width and mode or nil
            local size=mode.width and (" · %d × %d"):format(mode.width,mode.height) or ""
            resolutionLabel:SetText("Auflösung · "..mode.label..size)
            fit()
        end)
    end
    local function rebuildActive()
        local selected=state.item
        for i,slot in pairs(active) do
            if slot.scene then slot.scene.root:Hide() end
            if i~=selected and not InCombatLockdown() then
                activate(i)
                if scene then refresh() end
            end
        end
        state.item=selected
        selectCard()
    end
    window:SetScript("OnSizeChanged",fit)
    canvas:SetScript("OnSizeChanged",later)
    window:SetScript("OnShow",function() returnPanel:Hide() S.refreshRuntimeCatalog() fit() if controls:GetAlpha()==0 then menuSlider:SetValue(30) end rebuildActive() end)
    window:SetScript("OnHide",function() drag=nil state.capturing=false restore() end)
    window:SetScript("OnMouseDown",function()
        if state.capturing and not controls:IsShown() then state.capturing=false restore() end
    end)
    window:SetScript("OnEvent",function(_,event)
        if not window:IsShown() then return end
        if event=="SCREENSHOT_SUCCEEDED" then
            if state.capturing and not controls:IsShown() then state.capturing=false restore() end
        elseif event=="SCREENSHOT_FAILED" then
            -- Remain in clean mode for the manual screenshot key.
        elseif event=="PLAYER_TARGET_CHANGED" then
            if state.item==2 and S.items[2].variants[state.variant].id=="native" then selectCard() end
        elseif event=="PLAYER_REGEN_DISABLED" or event=="PLAYER_REGEN_ENABLED" then
            state.capturing=false
            restore()
            rebuildActive()
        else
            fit()
        end
    end)
    for _,event in ipairs({"UI_SCALE_CHANGED","DISPLAY_SIZE_CHANGED","PLAYER_REGEN_DISABLED",
        "PLAYER_REGEN_ENABLED","PLAYER_TARGET_CHANGED","SCREENSHOT_SUCCEEDED","SCREENSHOT_FAILED"}) do window:RegisterEvent(event) end
    table.insert(UISpecialFrames,"ForeverUIStudioWindow")
    window:Show()
end

SLASH_FOREVERUISTUDIO1="/foreverui"
SlashCmdList.FOREVERUISTUDIO=function(args)
    if (args or ""):match("^%s*hier%s*$") then
        if InCombatLockdown() then return end
        S.initializeCatalog()
        local ok,i=pcall(S.frameUnderMouse)
        if not ok or not i then
            print("Forever UI Studio: Kein lesbares Blizzard-Fenster unter dem Mauszeiger.")
            return
        end
        if not window then S.open() else window:Show() end
        activate(i)
    else
        toggle()
    end
end
