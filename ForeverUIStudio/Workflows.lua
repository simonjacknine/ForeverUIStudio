local _,S=...
local L,G=S.L,S.geometry
local F={}
S.workflows=F

function F.panel(ui,parent,name,title,width,height)
    local f=CreateFrame("Frame","ForeverUIStudio"..name,parent)
    f:SetPoint("CENTER")
    f:SetSize(width,height)
    f:SetFrameLevel(parent:GetFrameLevel()+80)
    f:EnableMouse(true)
    ui.color(f,.036,.078,.11,.99)
    ui.at(ui.label(f,title,"GameFontNormal"),14,14)
    ui.button(f,"x",26,width-38,8,function() f:Hide() end)
    f:Hide()
    return f
end

-- Translate the visible bounds, including an isolated part, into the
-- designer's CENTER anchor. SetPoint offsets use the child's own scale.
function F.transfer(stage,sources,part)
    assert(#sources>0,L("No active elements"))
    local view=assert(G.rect(stage.canvas))
    local first,selected,selection=#stage.nodes,stage.selectedId,stage.selection
    stage:checkpoint()
    local ok,err=pcall(function()
        for _,s in ipairs(sources) do
            assert(not s.stale,L("Stale"))
            local r=part and G.rect(part.obj) or s:bounds()
            assert(not part or part.role~="mask" and part.role~="layout",L("Select a visible region."))
            local scale=s.root:GetScale()
            local k=2*stage.canvas:GetEffectiveScale()*scale
            local spec={scale=scale,modules=s.modules,subElement=part and part.id,
                anchor={dx=(r.left+r.right-view.left-view.right)/k,dy=(view.top+view.bottom-r.top-r.bottom)/k}}
            if s.item.id=="custom" then
                spec.frameName=s.item.native
            else
                spec.itemId,spec.variantId=s.item.id,s.variant.id
            end
            stage:addNode(spec)
        end
    end)
    if not ok then
        for i=#stage.nodes,first+1,-1 do
            local n=table.remove(stage.nodes)
            stage.byId[n.id]=nil
            stage:release(n)
        end
        stage.selectedId,stage.selection=selected,selection
        stage:applyLayout()
        error(err,0)
    end
    stage:checkpoint()
end

-- A chain of relative anchors translates by the same amount as its root
-- canvas anchor. Measure once, then project its edges at the target scale.
-- This never resizes the client or mutates a live design.
function F.checks(canvas,stage,sources,resolutions)
    local view=assert(G.rect(canvas))
    local entries,report={},{}
    local function add(id,label,rect,anchor,problem,reserved)
        entries[#entries+1]={id=id,label=label,r=rect,anchor=anchor,problem=problem,reserved=reserved}
    end
    if stage then
        for _,n in ipairs(stage.nodes) do
            if n.visible and n.alpha>0 then
                local root,problem=n,n.placeholder and "missing" or nil
                local visited={}
                while root.anchor.targetNode~="canvas" do
                    local a=root.anchor
                    local parent=stage.byId[a.targetNode]
                    if not parent or visited[parent] or parent.placeholder or
                        (a.targetPart and not parent.partMap[a.targetPart]) then problem="anchor" break end
                    visited[parent]=true
                    root=parent
                end
                local r
                for _,p in ipairs(n.visibleParts) do
                    local bounds=G.rect(p.obj)
                    if bounds then r=G.union(r,bounds) else problem="missing" end
                end
                add(n.id,n.label,r,root.anchor.relativePoint,problem or n.scene.partial and "partial",n.reserved)
            end
        end
    else
        for _,s in ipairs(sources) do
            local ok,bounds=pcall(s.bounds,s)
            add(s.activeSlot or s,s.item.label,ok and bounds or nil,"CENTER",
                s.stale and "stale" or s.partial and "partial")
        end
    end
    for _,mode in ipairs(resolutions) do
        if mode.width then
            local k=mode.height/768/canvas:GetScale()
            local issues,boxes,reserved={},{},{}
            local function issue(e,kind,other)
                issues[#issues+1]={id=e.id,label=e.label,kind=kind,other=other}
            end
            for _,e in ipairs(entries) do
                if e.problem or not e.r then issue(e,e.problem or "missing") end
                if e.r then
                    local a=e.anchor
                    local ax=a:find("LEFT") and 0 or a:find("RIGHT") and 1 or .5
                    local ay=a:find("TOP") and 0 or a:find("BOTTOM") and 1 or .5
                    local x=ax*(mode.width-(view.right-view.left)*k)
                    local y=ay*(mode.height-(view.bottom-view.top)*k)
                    local r=G.map(e.r,view,k,k)
                    r=G.cover({left=r.left+x,right=r.right+x,top=r.top+y,bottom=r.bottom+y})
                    if r.left<0 or r.top<0 or r.right>mode.width or r.bottom>mode.height then issue(e,"clip") end
                    for _,b in ipairs(e.reserved and boxes or reserved) do
                        if r.left<b.right and r.right>b.left
                            and r.top<b.bottom and r.bottom>b.top then issue(e,"overlap",b.entry.label) end
                    end
                    r.entry=e
                    boxes[#boxes+1]=r
                    if e.reserved then reserved[#reserved+1]=r end
                end
            end
            report[#report+1]={label=mode.label,width=mode.width,height=mode.height,issues=issues,count=#entries}
        end
    end
    return report
end

-- Store immutable documents keyed by name. Never serialize frame objects or
-- catalog row numbers, which change when a different module is loaded.
function F.projects(ui,parent,save,load)
    local f=F.panel(ui,parent,"Projects",L("Projects"),448,192)
    local db=S.storage.db()
    db.projects=type(db.projects)=="table" and db.projects or {}
    local projects=db.projects
    f.nameBox=ui.edit(f,414,17,45)
    f.nameBox:SetMaxLetters(58)
    local note=ui.at(ui.label(f,"","GameFontHighlightSmall"),14,146)
    note:SetWidth(416)
    local confirm
    local function confirmAction(key)
        if confirm==key then confirm=nil return true end
        confirm=key
        note:SetText(L("Click again to confirm."))
    end
    local function attempt(fn)
        if not ui.interactive() or ui.request then return end
        local ok,result=pcall(fn)
        if not ok then f:Show() note:SetText(L("Error · ")..tostring(result)) return end
        f:Hide()
        if result then ui.notice(result) end
    end
    function f:open()
        confirm=nil
        note:SetText(L("Enter a name to save, or load a saved project."))
        self:Show()
    end
    local function restore(json)
        assert(type(json)=="string",L("Invalid project"))
        local doc=S.design.decodeJSON(json)
        assert(doc.schemaVersion==1 and doc.type=="ForeverUIStudioProject",L("Invalid project"))
        local backup=save()
        local ok,result=pcall(load,doc)
        if not ok then
            load(S.design.decodeJSON(backup))
            error(result,0)
        end
        if db.autoRecovery~=false then db.beforeProject=backup end
        return result or L("Project loaded")
    end
    ui.button(f,L("Save project"),136,14,78,function()
        local name=f.nameBox:GetText():match("^%s*(.-)%s*$")
        if name=="" or name:find("[|%c]") then note:SetText(L("Invalid name")) return end
        if projects[name] and not confirmAction("save"..name) then return end
        attempt(function()
            projects[name]={json=save(),savedAt=S.storage.timestamp()}
            return L("Project saved").." · "..name
        end)
    end)
    local function choose(owner,remove)
        local names={}
        for name in pairs(projects) do names[#names+1]=name end
        table.sort(names)
        if #names==0 then note:SetText(L("No saved projects")) return end
        MenuUtil.CreateContextMenu(owner,function(_,menu)
            if menu.SetScrollMode then menu:SetScrollMode(320) end
            for _,key in ipairs(names) do
                local name=key
                menu:CreateButton(name,function()
                    if not ui.interactive() then return end
                    f.nameBox:SetText(name)
                    if remove then
                        if confirmAction("delete"..name) then
                            projects[name]=nil
                            note:SetText(L("Project deleted").." · "..name)
                        else note:SetText(L("Select the same project again to delete it.")) end
                    else attempt(function() return restore(projects[name].json) end) end
                end)
            end
        end)
    end
    ui.button(f,L("Load project"),136,156,78,function(b) choose(b,false) end)
    ui.button(f,L("Delete project"),136,298,78,function(b) choose(b,true) end)
    ui.button(f,L("Restore previous workspace"),420,14,108,function()
        if db.beforeProject then attempt(function() return restore(db.beforeProject) end)
        else note:SetText(L("No previous workspace")) end
    end)
    return f
end

function F.slot(i,s)
    local item=S.items[i]
    return {id=item.id,variant=item.variants[s.variant].id,x=s.x,y=s.y,scale=s.scale,
        hidden=s.hidden,locked=s.locked,modules=s.modules}
end
function F.resolve(spec,index)
    local i=index[spec.id]
    if i then
        local item=S.items[i]
        local variantId=item.bbfUnit and S.bbf.styleId(spec.variant) or spec.variant
        for j,v in ipairs(item.variants) do
            if v.id==variantId then return i,j end
        end
    end
end

function F.restoreOptions(cfg,options)
    for k,v in pairs(S.workspace.options(options)) do
        if type(v)=="table" then
            for old in pairs(cfg[k]) do cfg[k][old]=nil end
            for key,entry in pairs(v) do cfg[k][key]=entry end
        else cfg[k]=v end
    end
end
function F.review(ui,parent,collect,focus)
    local f=F.panel(ui,parent,"Checks",L("Check resolutions"),510,340)
    local reasons={clip=L("Clipped"),anchor=L("Missing anchor"),missing=L("Source unavailable"),
        overlap=L("Reserved area"),stale=L("Stale"),partial=L("Incomplete")}
    local rows,items,page={},nil,1
    local function draw()
        for i,b in ipairs(rows) do
            local item=items[8*(page-1)+i]
            b:SetShown(item~=nil)
            b.item=item
            if item then b:SetText(item.text) b:SetEnabled(item.id~=nil) end
        end
        f.page:SetText(page.." / "..math.ceil(#items/8))
    end
    for i=1,8 do
        rows[i]=ui.button(f,"",482,14,42+(i-1)*28,function(b)
            if b.item.id then f:Hide() focus(b.item.id) end
        end)
    end
    ui.button(f,"<",45,14,284,function() page=math.max(1,page-1) draw() end)
    f.page=ui.at(ui.label(f,""),76,290)
    ui.button(f,">",45,140,284,function() page=math.min(math.ceil(#items/8),page+1) draw() end)
    ui.button(f,L("Check again"),140,356,284,function() f:run() end)
    function f:run()
        self.report=collect()
        page,items=1,{}
        for _,r in ipairs(self.report) do
            local status=r.count==0 and L("No active elements") or #r.issues==0 and "OK" or tostring(#r.issues)
            items[#items+1]={text=r.label.."   "..r.width.." x "..r.height.."   ·   "..status}
        end
        for _,r in ipairs(self.report) do
            for _,v in ipairs(r.issues) do
                items[#items+1]={id=v.id,text=r.label.."   "..reasons[v.kind].."   ·   "..v.label..(v.other and (" / "..v.other) or "")}
            end
        end
        draw()
        self:Show()
    end
    return f
end
