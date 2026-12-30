local _,S=...
local L,G=S.L,S.geometry
local P={}
S.privacy=P

-- Build a new, non-importable document. Only finite numbers, known anchor
-- points and generated IDs are allowed through. Never copy a source table.
local function number(n)
    if G.number(n) then return n end
end
local function rect(r)
    if type(r)~="table" then return end
    if G.number(r.left) and G.number(r.right) and G.number(r.top) and G.number(r.bottom) then
        return {left=r.left,right=r.right,top=r.top,bottom=r.bottom}
    end
end
local function point(key)
    if G.points[key] then return key end
end
function P.support(data)
    local design=data.type=="ForeverUIStudioDesign"
    local entries=design and data.nodes or data.regions
    local build=data.client and data.client.build
    local bounds=design and data.compositeBoundsUI or {}
    local result={type="ForeverUIStudioSupport",schemaVersion=1,kind=design and "design" or "measurement",
        build=type(build)=="string" and build:match("^%d+$") or number(build),
        interface=number(data.client and data.client.interface),
        widthUI=number(bounds.width or data.widthUI),heightUI=number(bounds.height or data.heightUI),
        elements=S.array()}
    local ids={}
    for i,entry in ipairs(entries) do ids[entry.id]="e"..i end
    for i,entry in ipairs(entries) do
        local geometry=design and entry.geometry or entry
        local element={id=ids[entry.id],localUI=rect(geometry.localUI)}
        if design then
            local a=entry.anchor
            element.anchor={target=a.targetNode=="canvas" and "canvas" or ids[a.targetNode],
                point=point(a.point),relativePoint=point(a.relativePoint),
                dx=number(a.dx),dy=number(a.dy)}
        else
            local anchors=S.array()
            for _,a in ipairs(entry.frameAnchors or {}) do
                anchors[#anchors+1]={target=a.relative=="native" and "root" or ids[a.relative],
                    point=point(a.point),relativePoint=point(a.relativePoint),
                    dx=number(a.dxUI),dy=number(a.dyUI)}
            end
            if #anchors>0 then element.anchors=anchors end
        end
        result.elements[i]=element
    end
    return result
end

-- Only touch Studio's own copies. A name can be any FontString, including
-- children of anonymous frames. Never try to identify it by reading its text.
function P.mask(canvas,background,scenes)
    local alpha=background:GetAlpha()
    local hidden={}
    local function hide(obj)
        if obj:IsShown() then
            obj:Hide()
            hidden[#hidden+1]=obj
        end
    end
    local function visit(parent)
        for _,region in ipairs({parent:GetRegions()}) do
            if region:GetObjectType()=="FontString" then hide(region) end
        end
        for _,child in ipairs({parent:GetChildren()}) do
            if child:IsShown() then
                if child:GetObjectType()=="Minimap" then hide(child) else visit(child) end
            end
        end
    end
    local function restore()
        background:SetAlpha(alpha)
        for _,obj in ipairs(hidden) do obj:Show() end
    end
    local ok=pcall(function()
        background:SetAlpha(1)
        visit(canvas)
        for _,scene in ipairs(scenes) do
            for _,part in ipairs(scene.parts) do
                local asset=scene.resources[part.resource]
                if (asset and asset.type=="unitPortrait") or
                    (part.obj:GetObjectType()=="Texture" and part.id:lower():find("portrait",1,true)) then
                    hide(part.obj)
                end
            end
        end
    end)
    if ok then return restore end
    restore() -- A failed traversal must never fall back to an unmasked shot.
end

-- Saved objects have independent lifetimes. In particular removing a measurement
-- must not remove its snapshot, B/W copy or a user's newer draft.
local categories={
    {key="profiles",label=L("Measurements")},
    {key="snapshots",label=L("Snapshots"),field="profiles"},
    {key="alphaPairs",label=L("B/W pairs")},
    {key="references",label=L("Skycode series")},
    {key="designs",label=L("Layouts")},
    {key="components",label=L("Components")},
    {key="projects",label=L("Projects")},
    {key="draft",label=L("Last draft"),single=true},
    {key="beforeProject",label=L("Previous workspace"),single=true},
    {key="favorites",label=L("Favorites")},
    {key="recent",label=L("Recent")},
}
local byKey={}
for _,category in ipairs(categories) do byKey[category.key]=category end

function P.entries(group)
    local category=assert(byKey[group])
    local db=S.storage.db()
    local list={}
    local field=category.field or group
    if category.single then
        if db[field]~=nil then list[1]=field end
    elseif type(db[field])=="table" then
        for key,entry in pairs(db[field]) do
            if group=="recent" then
                list[#list+1]=entry
            elseif field~="profiles" or (group=="snapshots")==(type(entry)=="table" and entry.snapshot==true) then
                list[#list+1]=key
            end
        end
        if group~="recent" then table.sort(list) end
    end
    return list
end

function P.remove(group,key)
    local category=assert(byKey[group])
    local db=S.storage.db()
    if category.single then
        if key~=group then return false end
        db[group]=nil
    elseif group=="recent" then
        for i,id in ipairs(db.recent) do
            if id==key then table.remove(db.recent,i) return true end
        end
        return false
    elseif group=="designs" then
        return S.storage.deleteDesign(key)
    else
        local field=category.field or group
        local data=db[field]
        if not data or data[key]==nil then return false end
        if field=="profiles" then
            local snapshot=type(data[key])=="table" and data[key].snapshot==true
            if snapshot~=(group=="snapshots") then return false end
            if db.lastSaved==key then db.lastSaved,db.lastSavedAt=nil,nil end
        elseif group=="references" and db.lastReference==key then
            db.lastReference=nil
        end
        data[key]=nil
    end
    return true
end

function P.panel(ui,parent,previewShot,preview,changed)
    local db=S.storage.db()
    local shade=CreateFrame("Frame",nil,parent)
    shade:SetAllPoints(parent)
    shade:EnableMouse(true)
    shade:EnableMouseWheel(true)
    ui.color(shade,.01,.025,.04,.68)
    shade:Hide()
    local f=S.workflows.panel(ui,shade,"Privacy",L("Privacy and data"),512,438)
    local raw=S.workflows.panel(ui,shade,"RawCapture",L("Unmasked measurement"),480,162)
    local pending
    local function close()
        pending=nil
        shade:Hide()
    end
    raw:SetScript("OnHide",close)
    f:SetScript("OnHide",close)
    function f:dismiss()
        self:Hide()
        raw:Hide()
    end
    function f:active() return shade:IsShown() end
    function f:fit()
        shade:SetFrameLevel(parent:GetFrameLevel()+60)
        f:SetFrameLevel(shade:GetFrameLevel()+1)
        raw:SetFrameLevel(shade:GetFrameLevel()+1)
        local scale=math.min(1,(parent:GetWidth()-22)/512,(parent:GetHeight()-22)/438)
        f:SetScale(math.max(.1,scale))
        raw:SetScale(f:GetScale())
    end
    local function description(owner,text,y,width)
        local note=ui.at(ui.label(owner,text,"GameFontHighlightSmall"),16,y)
        note:SetWidth(width or 480)
        return note
    end
    description(raw,L("This measurement needs the original pixels. Names, text and portraits may be visible in the full images. Check every file before sharing."),49,448)
    ui.button(raw,L("Cancel"),160,16,118,function() raw:Hide() end)
    ui.button(raw,L("Allow this capture"),278,186,118,function()
        local action=pending
        raw:Hide()
        if action and ui.interactive() then action() end
    end)
    function f:measurement(action)
        if db.privateScreenshots==false then return action() end
        self:dismiss()
        pending=action
        self:fit()
        shade:Show()
        raw:Show()
    end

    local category,selected=categories[1]
    local update,confirm
    local function toggle(text,key,x,y,width,default)
        local function enabled()
            if type(db[key])=="boolean" then return db[key] end
            return default
        end
        local b=ui.button(f,"",width,x,y,function()
            db[key]=not enabled()
            if key=="rememberInputs" and not db[key] then db.settings.customFrame=nil end
            update()
        end)
        return function()
            b:SetText((enabled() and "[x] " or "[ ] ")..text)
        end
    end
    local capture=toggle(L("Protect screenshots"),"privateScreenshots",16,45,230,true)
    ui.button(f,L("Preview support JSON"),240,256,45,function()
        f:Hide()
        preview()
    end)
    description(f,L("Protected Studio screenshots hide canvas text and the map on an opaque background. Check textures and other overlays. Support JSON contains only build, geometry and anonymous anchors."),78)
    local inputs=toggle(L("Remember searches and frame input"),"rememberInputs",16,135,480,false)
    local recovery=toggle(L("Save draft and previous workspace automatically"),"autoRecovery",16,165,480,true)
    description(f,L("New projects still store loaded sources. Turning off recovery leaves existing copies intact. Nothing is sent automatically."),199)
    ui.at(ui.label(f,L("Account storage"),"GameFontNormal"),16,246)
    local function title(key)
        if not key then return L("Empty") end
        if category.single then return category.label end
        return (tostring(key):gsub("|","||"):gsub("%c"," "))
    end
    local groups=ui.button(f,"",204,16,271,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            for _,group in ipairs(categories) do
                menu:CreateButton(group.label,function()
                    category,selected=group,nil
                    update()
                end)
            end
        end)
    end)
    local items=ui.button(f,"",266,230,271,function(owner)
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,id in ipairs(P.entries(category.key)) do
                menu:CreateButton(title(id),function() selected=id update() end)
            end
        end)
    end)
    local note=description(f,"",344)
    local function remove(all)
        if not selected then return end
        local group=category.key
        local targets=all and P.entries(group) or {selected}
        if not confirm or confirm.all~=all then
            confirm={all=all,keys=targets}
            note:SetText(L("Click again to delete %d saved entries. This cannot be undone."):format(#targets))
            return
        end
        for _,id in ipairs(confirm.keys) do P.remove(group,id) end
        selected=nil
        changed(group)
        update()
        note:SetText(L("Deleted locally. Other copies, images and exported files remain."))
    end
    local delete=ui.button(f,L("Delete entry"),204,16,306,function() remove(false) end)
    local clear=ui.button(f,L("Clear category"),266,230,306,function() remove(true) end)
    update=function()
        confirm=nil
        capture()
        inputs()
        recovery()
        local list=P.entries(category.key)
        selected=selected or list[1]
        groups:SetText(category.label.." ("..#list..")")
        items:SetText(title(selected))
        items:SetEnabled(#list>1)
        delete:SetEnabled(selected~=nil)
        clear:SetEnabled(#list>1)
        note:SetText(L("Each category is separate. Deleting a layout or project leaves the draft and previous workspace intact."))
    end
    ui.button(f,L("Preview protected screenshot · Esc to return"),342,16,399,function()
        f:Hide()
        previewShot()
    end)
    ui.button(f,L("Close"),128,368,399,function() f:Hide() end)
    function f:open()
        self:dismiss()
        selected=nil
        update()
        self:fit()
        shade:Show()
        self:Show()
    end
    return f
end
