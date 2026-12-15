local _,S=...
local L,G=S.L,S.geometry
local W={}
S.workspace=W
local function clamp(n,lo,hi) return math.max(lo,math.min(hi,n)) end
local function number(n,default,lo,hi) return G.number(n) and clamp(n,lo,hi) or default end

local shortcuts={
    {"toggle",L("Toggle UI"),"F8"}, {"undo",L("Undo"),"CTRL-Z"},
    {"redo",L("Redo"),"CTRL-Y"}, {"reset",L("Reset view"),"CTRL-0"},
    {"search",L("Search"),"CTRL-F"}, {"profiles",L("Compare saved profiles"),"CTRL-D"},
    {"zoomIn",L("Zoom in"),"CTRL-="}, {"zoomOut",L("Zoom out"),"CTRL--"},
    {"vertical",L("Vertical guide"),"ALT-V"}, {"horizontal",L("Horizontal guide"),"ALT-H"},
}
function W.options(fromProject)
    local db=S.storage.db()
    local raw=fromProject or type(db.workspace)=="table" and db.workspace or {}
    local cfg={left=number(raw.left,284,224,398),right=number(raw.right,226,210,520),
        tolerance=math.floor(number(raw.tolerance,0,0,9999)),compact=raw.compact==true,
        live=raw.live~=false,fixed=raw.fixed==true,folded={},guides={},bindings={}}
    if type(raw.guides)=="table" then
        for _,g in ipairs(raw.guides) do
            if type(g)=="table" and (g.axis=="x" or g.axis=="y") and G.number(g.pos) then
                cfg.guides[#cfg.guides+1]={axis=g.axis,pos=g.pos}
            end
        end
    end
    if type(raw.folded)=="table" then
        for k,v in pairs(raw.folded) do if v==true then cfg.folded[k]=true end end
    end
    local used={}
    for _,a in ipairs(shortcuts) do
        local key=type(raw.bindings)=="table" and raw.bindings[a[1]]
        if type(key)~="string" or key=="" or key:find("ESCAPE",1,true) or used[key] then key=a[3] end
        if used[key] then cfg.bindings={} break end
        cfg.bindings[a[1]]=key
        used[key]=true
    end
    if not cfg.bindings.toggle then
        for _,a in ipairs(shortcuts) do cfg.bindings[a[1]]=a[3] end
    end
    if not fromProject then db.workspace=cfg end
    return cfg
end

function W.chord(key)
    return (IsControlKeyDown() and "CTRL-" or "")..(IsAltKeyDown and IsAltKeyDown() and "ALT-" or "")
        ..(IsShiftKeyDown() and "SHIFT-" or "")..key
end

function W.keys(ui,parent,refresh)
    local cfg=ui.options
    local prompt=CreateFrame("Frame",nil,parent)
    prompt:SetSize(430,72)
    prompt:SetPoint("CENTER")
    prompt:Hide()
    ui.color(prompt,.04,.09,.13)
    local line=ui.at(ui.label(prompt,"","GameFontNormal"),14,14)
    ui.at(ui.label(prompt,L("Press a key combination · Esc cancels"),"GameFontHighlightSmall"),14,42)
    local pending
    function ui.cancelBinding()
        pending=nil
        prompt:Hide()
    end
    function ui.bindMenu(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,a in ipairs(shortcuts) do
                local action=a
                menu:CreateButton(action[2].."   ·   "..cfg.bindings[action[1]],function()
                    if InCombatLockdown() then return end
                    local focus=GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus()
                    if ui.inputs[focus] then focus:ClearFocus() end
                    pending=action
                    line:SetText(action[2].."   ·   "..cfg.bindings[action[1]])
                    prompt:SetFrameLevel(parent:GetFrameLevel()+50)
                    prompt:Show()
                end)
            end
            menu:CreateButton(L("Reset shortcuts"),function()
                if InCombatLockdown() then return end
                for _,a in ipairs(shortcuts) do cfg.bindings[a[1]]=a[3] end
                ui.cancelBinding()
                refresh()
            end)
        end)
    end
    function ui.bindKey(key)
        if not pending then return end
        if key=="ESCAPE" then ui.cancelBinding() return true end
        if GetCurrentKeyBoardFocus and GetCurrentKeyBoardFocus() then return end
        if key:match("SHIFT$") or key:match("CTRL$") or key:match("ALT$") then return true end
        local chord=W.chord(key)
        for _,a in ipairs(shortcuts) do
            if a~=pending and cfg.bindings[a[1]]==chord then
                line:SetText(L("Already assigned to ")..a[2])
                return true
            end
        end
        cfg.bindings[pending[1]]=chord
        ui.cancelBinding()
        refresh()
        return true
    end
end

-- Headers and content are separate. Folding a group removes its entire
-- height and focusable controls from the scroll area in either workspace.
function W.groups(ui,scroll,root,width,name)
    local groups={}
    local folded=ui.options.folded
    local function layout()
        local y=0
        for _,g in ipairs(groups) do
            local closed=folded[g.id]
            g.header:ClearAllPoints()
            ui.at(g.header,0,y,root)
            g.header:SetText((closed and "+   " or "−   ")..g.title)
            g.body:SetShown(not closed)
            y=y+29+(closed and 0 or g.height)
        end
        root:SetHeight(math.max(1,y))
        if scroll.UpdateScrollChildRect then scroll:UpdateScrollChildRect() end
        if scroll.GetVerticalScrollRange then
            scroll:SetVerticalScroll(math.min(scroll:GetVerticalScroll(),scroll:GetVerticalScrollRange()))
        end
    end
    local function group(title,height)
        local prev=groups[#groups]
        if prev then
            prev.height=math.max(1,height)
            prev.body:SetHeight(prev.height)
        end
        if not title then root.layout=layout layout() return end
        local g={id=name..(#groups+1),title=title}
        groups[#groups+1]=g
        g.header=ui.button(root,"",width,0,0,function()
            folded[g.id]=not folded[g.id] or nil
            ui.preview:cancel()
            layout()
        end)
        g.header:SetNormalFontObject("GameFontNormalSmall")
        g.body=CreateFrame("Frame",nil,root)
        g.body:SetWidth(width)
        g.body:SetPoint("TOPLEFT",g.header,"BOTTOMLEFT",0,-4)
        return g.body,0
    end
    function root:revealFirst()
        folded[name.."1"]=nil
        layout()
        scroll:SetVerticalScroll(0)
    end
    return group
end

function W.grip(ui,panel,side,window)
    local left=side=="left"
    local g=CreateFrame("Frame",nil,panel)
    g:SetPoint(left and "TOPRIGHT" or "TOPLEFT")
    g:SetPoint(left and "BOTTOMRIGHT" or "BOTTOMLEFT")
    g:SetWidth(7)
    g:SetFrameLevel(panel:GetFrameLevel()+8)
    g:EnableMouse(true)
    local mark=g:CreateTexture(nil,"OVERLAY")
    mark:SetSize(3,62)
    mark:SetPoint("CENTER")
    mark:SetColorTexture(.29,.64,.69,.8)
    g:SetScript("OnEnter",function() mark:SetColorTexture(.28,.99,.84,1) end)
    g:SetScript("OnLeave",function() mark:SetColorTexture(.29,.64,.69,.8) end)
    g:SetScript("OnMouseDown",function(_,key)
        if not ui.interactive() then return end
        if key=="RightButton" then ui.options[side]=left and 284 or 226 ui.fit() return end
        if key~="LeftButton" then return end
        local start=GetCursorPosition()
        local width=panel:GetWidth()*panel:GetScale()
        local k=window:GetEffectiveScale()
        local compact=ui.options.compact and .84 or 1
        ui.motion=function()
            local value=(width+(GetCursorPosition()-start)*(left and 1 or -1)/k)/compact
            ui.options[side]=clamp(value,left and 224 or 210,left and 398 or 520)
            ui.fit()
        end
    end)
    g:SetScript("OnMouseUp",function() ui.motion=nil end)
    return g
end

-- The canvas retains its logical size at every magnification. Its outer
-- viewport is the clip and input surface, including when zoomed out.
function W.navigation(ui,canvas,viewport,controls)
    local camera={zoom=1,x=0,y=0}
    local cfg=ui.options
    ui.camera=camera
    local layer=CreateFrame("Frame",nil,controls)
    layer:SetAllPoints(viewport)
    layer:SetClipsChildren(true)
    local pool={}
    local function cursor()
        local x,y=GetCursorPosition()
        local r=G.rect(viewport)
        if not r then return 0,0 end
        local k=viewport:GetEffectiveScale()
        return (x-(r.left+r.right)/2)/k,(-y-(r.top+r.bottom)/2)/k
    end
    local function project(g)
        local k=canvas:GetScale()
        if g.axis=="x" then return camera.x+g.pos*k end
        return camera.y+g.pos*k
    end
    local function guides()
        for i,g in ipairs(cfg.guides) do
            local pair=pool[i]
            if not pair then
                pair={line=layer:CreateTexture(nil,"OVERLAY"),
                    caption=layer:CreateFontString(nil,"OVERLAY","GameFontHighlightSmall")}
                pair.caption:SetTextColor(.12,.85,1)
                pair.caption:SetShadowColor(.03,.07,.10,1)
                pair.caption:SetShadowOffset(1,-1)
                pool[i]=pair
            end
            local t=pair.line
            local pos=project(g)
            t:ClearAllPoints()
            t:SetColorTexture(.12,.85,1,.95)
            pair.caption:ClearAllPoints()
            pair.caption:SetText(("%s %+.1f UI"):format(g.axis:upper(),g.pos))
            if g.axis=="x" then
                t:SetPoint("CENTER",layer,"CENTER",pos,0)
                t:SetSize(1,layer:GetHeight())
                pair.caption:SetPoint("TOPLEFT",t,"TOPRIGHT",4,-19)
            else
                t:SetPoint("CENTER",layer,"CENTER",0,-pos)
                t:SetSize(layer:GetWidth(),1)
                pair.caption:SetPoint("BOTTOMLEFT",t,"TOPLEFT",16,3)
            end
            pair.caption:Show()
            t:Show()
        end
        for i=#cfg.guides+1,#pool do pool[i].line:Hide() pool[i].caption:Hide() end
    end
    function ui.placeCanvas(width,height,fit)
        local scale=fit*camera.zoom
        canvas.cameraZoom=camera.zoom
        canvas.cameraMoved=camera.x~=0 or camera.y~=0
        canvas:ClearAllPoints()
        canvas:SetSize(width,height)
        canvas:SetScale(scale)
        canvas:SetPoint("CENTER",viewport,"CENTER",camera.x/scale,-camera.y/scale)
        if ui.zoomButton then ui.zoomButton:SetText(("%d%%"):format(math.floor(camera.zoom*100+.5))) end
        guides()
    end
    function ui.resetView()
        camera.zoom,camera.x,camera.y=1,0,0
        ui.fit()
    end
    function ui.zoom(delta,mouse)
        if not ui.interactive() then return end
        local x,y=0,0
        if mouse then x,y=cursor() end
        local zoom=clamp(camera.zoom*1.25^delta,.25,4)
        if math.abs(zoom-1)<1e-8 then zoom=1 end
        local ratio=zoom/camera.zoom
        camera.x,camera.y=x+(camera.x-x)*ratio,y+(camera.y-y)*ratio
        if math.abs(camera.x)<1e-8 then camera.x=0 end
        if math.abs(camera.y)<1e-8 then camera.y=0 end
        camera.zoom=zoom
        ui.fit()
    end
    function ui.addGuide(axis)
        local center=axis=="x" and camera.x or camera.y
        local value=0
        for _,g in ipairs(cfg.guides) do
            if g.axis==axis and math.abs(project(g)-value)<6 then value=value+20 end
        end
        table.insert(cfg.guides,{axis=axis,pos=(value-center)/canvas:GetScale()})
        guides()
    end
    function ui.clearGuides()
        for i=#cfg.guides,1,-1 do cfg.guides[i]=nil end
        guides()
    end
    function ui.startNavigation(key)
        if not ui.interactive() then return end
        local x,y=cursor()
        if key~="MiddleButton" and not IsShiftKeyDown() then
            for i=#cfg.guides,1,-1 do
                local g=cfg.guides[i]
                local location=g.axis=="x" and x or y
                if math.abs(project(g)-location)<=4 then
                    if key=="RightButton" then table.remove(cfg.guides,i) guides() return true end
                    if key=="LeftButton" then
                        ui.motion=function()
                            local a,b=cursor()
                            g.pos=(g.axis=="x" and a-camera.x or b-camera.y)/canvas:GetScale()
                            guides()
                        end
                        return true
                    end
                end
            end
        end
        if key=="MiddleButton" or key=="RightButton" then
            local ox,oy=camera.x,camera.y
            ui.motion=function()
                local px,py=cursor()
                camera.x,camera.y=ox+px-x,oy+py-y
                ui.fit()
            end
            return true
        end
    end
    for _,surface in ipairs({canvas,viewport}) do
        surface:EnableMouse(true)
        surface:EnableMouseWheel(true)
        surface:SetScript("OnMouseWheel",function(_,delta) ui.zoom(delta,true) end)
    end
    viewport:SetScript("OnMouseDown",function(_,key) ui.startNavigation(key) end)
    viewport:SetScript("OnMouseUp",function() ui.motion=nil end)
end
