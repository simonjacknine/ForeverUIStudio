local _, S = ...
local G=S.geometry
local state={item=1,variant=1,region=0,anchor=1,scale=1,measure=true,hex="30343A"}
local window,canvas,controls,overlay,scene,profile,message,exportPanel
local entries,cache,availability={},{},{}
local variantButton,regionButton,anchorButton,measureButton,scaleLabel,readout,search,hex,shot
local refresh,selectCard,list
local failures={}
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
        scene:center()
        return S.profile(scene,canvas)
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
    if scene then scene.root:Hide() end
    scene,profile=nil,nil
    local item=S.items[state.item]
    local v=item.variants[state.variant]
    variantButton:SetText(v.label)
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
    local resample=v.id=="native"
    if not scene or resample then
        scene=scene or S.newScene(canvas,item,v)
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
    scene.attempts=0
    scene.root:SetScale(state.scale)
    scene.root:Show()
    message:Hide()
    later()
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
    at(label(f,"Skycoat JSON   ·   Strg+A / Strg+C"),12,12)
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
        box:SetText(S.json(profile,true))
        box:SetFocus()
        box:HighlightText()
    end)
    f:Hide()
    return f
end

list=function()
    local query=search:GetText():lower()
    local row=0
    for i,item in ipairs(S.items) do
        local b=entries[i]
        local match=item.label:lower():find(query,1,true)
        b:SetShown(match~=nil)
        if match then
            b:ClearAllPoints()
            at(b,12,78+row*23)
            b:SetText((i==state.item and "› " or "")..item.label.."  ·  "..(availability[i] or "Nicht verifiziert"))
            row=row+1
        end
    end
end

function S.open()
    window=CreateFrame("Frame","ForeverUIStudioWindow",UIParent)
    window:Hide()
    window:SetAllPoints()
    window:SetFrameStrata("FULLSCREEN_DIALOG")
    window:EnableMouse(true)
    window.back=color(window,.18,.2,.22)
    canvas=CreateFrame("Frame",nil,window)
    canvas:SetPoint("TOPLEFT",window,"TOPLEFT",260,0)
    canvas:SetPoint("BOTTOMRIGHT",window,"BOTTOMRIGHT",0,72)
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
    side:SetWidth(260)
    side:SetPoint("TOPLEFT")
    side:SetPoint("BOTTOMLEFT")
    color(side,.07,.08,.1)
    at(label(side,"Forever UI Studio","GameFontNormalLarge"),14,14)
    button(side,"×",26,224,8,toggle)
    at(label(side,"Suche", "GameFontHighlightSmall"),14,48)
    search=edit(side,178,65,41)
    search:SetScript("OnTextChanged",function() list() end)
    for i=1,#S.items do
        entries[i]=button(side,"",236,12,78,function()
            state.item,state.variant=i,1
            selectCard()
        end)
    end
    at(label(side,"Variante","GameFontNormalSmall"),14,225)
    variantButton=button(side,"",236,12,242,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for i,v in ipairs(S.items[state.item].variants) do
                menu:CreateButton(v.label,function() state.variant=i selectCard() end)
            end
        end)
    end)
    scaleLabel=at(label(side,"Skalierung","GameFontHighlightSmall"),14,283)
    local slider=CreateFrame("Slider",nil,side,"UISliderTemplate")
    slider:SetSize(221,16)
    slider:SetOrientation("HORIZONTAL")
    at(slider,20,309)
    slider:SetMinMaxValues(.5,2)
    slider:SetValueStep(.01)
    slider:SetObeyStepOnDrag(true)
    slider:SetValue(1)
    slider:SetScript("OnValueChanged",function(_,v)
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
    button(side,"Neu vermessen",236,12,528,function() if scene and scene.variant.id~="native" then later() else selectCard() end end)
    shot=button(side,"Screenshot",114,12,567,captureScene)
    button(side,"JSON kopieren",118,130,567,function()
        if scene then refresh() end
        if profile then exportPanel:Show() end
    end)
    at(label(side,"Manuell: Druck · Klick kehrt zurück","GameFontHighlightSmall"),14,599)
    local footer=CreateFrame("Frame",nil,controls)
    footer:SetPoint("TOPLEFT",canvas,"BOTTOMLEFT")
    footer:SetPoint("BOTTOMRIGHT")
    color(footer,.07,.08,.1)
    readout=at(label(footer,"","GameFontHighlight"),14,8)
    exportPanel=export(controls)
    local function fit()
        -- Compact the controls only. The canvas and preview retain the global UI scale.
        local k=math.min(1,window:GetHeight()/630,window:GetWidth()/630)
        if k<=0 then return end
        side:SetScale(k)
        local _,_,factor=G.screen()
        local left,bottom=260*k,72
        if factor then
            local pixelsPerUnit=factor*window:GetEffectiveScale()
            left=math.floor(left*pixelsPerUnit+.5)/pixelsPerUnit
            bottom=math.floor(bottom*pixelsPerUnit+.5)/pixelsPerUnit
        end
        canvas:SetPoint("TOPLEFT",window,"TOPLEFT",left,0)
        canvas:SetPoint("BOTTOMRIGHT",window,"BOTTOMRIGHT",0,bottom)
        later()
    end
    window:SetScript("OnSizeChanged",fit)
    canvas:SetScript("OnSizeChanged",later)
    window:SetScript("OnShow",function() fit() selectCard() end)
    window:SetScript("OnHide",function() state.capturing=false restore() end)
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
            selectCard()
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
SlashCmdList.FOREVERUISTUDIO=toggle
